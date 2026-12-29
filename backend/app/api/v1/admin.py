import csv
import io
import json
import uuid
from datetime import timedelta
from typing import Annotated
from urllib.parse import quote

from fastapi import APIRouter, Request, Response
from sqlalchemy import func, or_, select, text
from sqlalchemy.orm import Session

from ...core.cache import get_redis
from ...core.config import get_settings
from ...core.errors import ApiError, not_found
from ...integrations import feeds, moodle, push, storage
from ...integrations.ai import registry as ai
from ...models import (
    AIProvider,
    AuditLog,
    Certificate,
    Course,
    DetectionRule,
    EmergencyContact,
    FraudReport,
    Lesson,
    Organization,
    OrganizationMember,
    OrgReferral,
    Quiz,
    QuizQuestion,
    ReportEvidence,
    ReportStatusHistory,
    Role,
    ScanRequest,
    ScanResult,
    SecurityAdvisory,
    SystemSetting,
    ThreatIndicator,
    ThreatSource,
    User,
)
from ...models.mixins import utcnow
from ...repositories import audit, indicators
from ...schemas import (
    ActiveIn,
    AdvisoryIn,
    ContactIn,
    CourseIn,
    IndicatorIn,
    IndicatorPatch,
    LessonIn,
    MemberIn,
    OrganizationIn,
    ProviderPatch,
    QuestionIn,
    ReferralIn,
    ReportStatusIn,
    RetentionIn,
    RolesIn,
    RulePatch,
    RuleTestIn,
    SourcePatch,
)
from ...security.permissions import ROLES
from ...services import auth, scam_rules
from ...services.url_analysis import InvalidUrl
from ..deps import Db, Paging, ok, require

RETENTION_DEFAULTS = {"scan_days": 90, "guest_scan_days": 7, "audit_days": 730, "indicator_expired_days": 180}

router = APIRouter(prefix="/admin", tags=["admin"])
MIN_GROUP = 5  # smaller geographic groups are hidden so a person cannot be singled out


def P(code: str):
    return Annotated[User, require(code)]


def fetch(db: Session, model, id_, name: str):
    row = db.get(model, id_)
    if row is None:
        raise not_found(name)
    return row


# --- Overview ----------------------------------------------------------------------------------
@router.get("/stats")
def stats(db: Db, _: P("stats.read")):
    since = utcnow() - timedelta(days=30)
    day = func.date_trunc("day", func.timezone("Asia/Phnom_Penh", ScanRequest.created_at))
    daily = db.execute(select(day, ScanRequest.kind, func.count()).where(ScanRequest.created_at > since)
                       .group_by(day, ScanRequest.kind).order_by(day)).all()
    series: dict[str, dict] = {}
    for d, kind, n in daily:
        series.setdefault(d.date().isoformat(), {})[kind] = n
    count = lambda model, *w: db.scalar(select(func.count()).select_from(model).where(*w))  # noqa: E731
    provinces = db.execute(select(FraudReport.province, func.count()).where(FraudReport.province.is_not(None))
                           .group_by(FraudReport.province)).all()
    learners = db.scalar(select(func.count(func.distinct(text("user_id")))).select_from(text("user_progress")))
    return ok({
        "totals": {"scans_30d": count(ScanRequest, ScanRequest.created_at > since),
                   "monthly_active_users": auth.active_user_count(db), "users": count(User),
                   "reports_open": count(FraudReport, FraudReport.status.in_(("submitted", "under_review", "investigating"))),
                   "active_indicators": count(ThreatIndicator, ThreatIndicator.revoked.is_(False)),
                   "certificates": count(Certificate), "learners": learners},
        "daily_scans": [{"date": d, **v} for d, v in series.items()],
        "scam_categories": [{"category": c, "count": n} for c, n in db.execute(
            select(ScanResult.category, func.count()).where(ScanResult.created_at > since, ScanResult.category != "none")
            .group_by(ScanResult.category).order_by(func.count().desc()))],
        "risk_levels": [{"level": c, "count": n} for c, n in db.execute(
            select(ScanResult.risk_level, func.count()).where(ScanResult.created_at > since).group_by(ScanResult.risk_level))],
        "report_status": [{"status": s, "count": n} for s, n in db.execute(
            select(FraudReport.status, func.count()).group_by(FraudReport.status))],
        "provinces": [{"province": p, "count": n} for p, n in provinces if n >= MIN_GROUP],
        "provinces_suppressed": sum(1 for _, n in provinces if n < MIN_GROUP), "minimum_group": MIN_GROUP,
    })


@router.get("/health")
def health(db: Db, _: P("system.read")):
    checks = {}

    def probe(name, fn):
        try:
            fn()
            checks[name] = "ok"
        except Exception as e:
            checks[name] = f"error: {type(e).__name__}"
    s = get_settings()
    probe("database", lambda: db.execute(text("select 1")))
    probe("redis", lambda: get_redis().ping())
    probe("storage", lambda: storage.client().bucket_exists(s.bucket_evidence))

    def workers():
        from ...workers.celery_app import celery
        names = " ".join(r for w in celery.control.ping(timeout=1.5) for r in w)
        if "default@" not in names or "isolated@" not in names:
            raise RuntimeError("missing worker")
    probe("workers", workers)

    def clam():
        import socket
        with socket.create_connection((s.clamav_host, s.clamav_port), timeout=3) as c:
            c.sendall(b"zPING\0")
            assert c.recv(16).startswith(b"PONG")
    probe("clamav", clam)
    return ok({"checks": checks, "version": s.app_version, "environment": s.environment,
               "integrations": {"push": push.configured(), "email": bool(s.smtp_host), "moodle": moodle.configured(),
                                "virustotal": bool(s.virustotal_api_key), "safe_browsing": bool(s.safe_browsing_api_key),
                                "abusech": bool(s.abusech_auth_key), "google_sign_in": bool(s.google_client_ids),
                                "apple_sign_in": bool(s.apple_client_ids)}})


@router.get("/usage")
def usage(_: P("system.read")):
    """Third-party API calls made today, per provider."""
    today = utcnow().strftime("%Y%m%d")
    r = get_redis()
    keys = list(r.scan_iter(f"quota:*:{today}", count=100))
    return ok([{"provider": k.split(":")[1], "calls_today": int(r.get(k) or 0),
                "daily_quota": get_settings().reputation_daily_quota} for k in keys])


@router.get("/audit")
def audit_logs(db: Db, page: Paging, _: P("audit.read"), action: str | None = None, target_id: str | None = None):
    stmt = select(AuditLog).order_by(AuditLog.created_at.desc())
    if action:
        stmt = stmt.where(AuditLog.action.startswith(action))
    if target_id:
        stmt = stmt.where(AuditLog.target_id == target_id)
    names = dict(db.execute(select(User.id, User.email)).all()) if page else {}
    return page.run(db, stmt, lambda a: {"id": str(a.id), "at": a.created_at.isoformat(), "action": a.action,
                                         "actor": names.get(a.actor_id) or (str(a.actor_id) if a.actor_id else None),
                                         "target_type": a.target_type, "target_id": a.target_id, "detail": a.detail})


# --- Users -------------------------------------------------------------------------------------
def user_view(u: User) -> dict:
    return {"id": str(u.id), "email": u.email, "display_name": u.display_name, "is_active": u.is_active,
            "roles": [r.name for r in u.roles], "mfa_enabled": u.mfa_enabled, "verified": u.email_verified_at is not None,
            "last_active_at": u.last_active_at.isoformat() if u.last_active_at else None,
            "created_at": u.created_at.isoformat()}


@router.get("/roles")
def roles(_: P("users.read")):
    return ok([{"name": n, "description": d, "permissions": p} for n, (d, p) in ROLES.items()])


@router.get("/users")
def users(db: Db, page: Paging, _: P("users.read"), q: str | None = None, staff: bool = False):
    stmt = select(User).order_by(User.created_at.desc())
    if q:
        stmt = stmt.where(or_(User.email.icontains(q[:80], autoescape=True), User.display_name.icontains(q[:80], autoescape=True)))
    if staff:
        stmt = stmt.where(User.roles.any())
    return page.run(db, stmt, user_view)


def _guard_privilege(actor: User, target: User, new_roles: list[str] | None = None) -> None:
    """Nobody can edit themselves, someone more powerful, or grant more than they hold."""
    if actor.id == target.id:
        raise ApiError(409, "self_change", "You cannot change your own access")
    if not target.permission_codes <= actor.permission_codes:
        raise ApiError(403, "forbidden", "This person has more access than you")
    for name in new_roles or []:
        if not set(ROLES[name][1]) <= actor.permission_codes:
            raise ApiError(403, "forbidden", f"You cannot grant the role {name}")


@router.put("/users/{user_id}/roles")
def set_roles(user_id: uuid.UUID, body: RolesIn, request: Request, db: Db, actor: P("users.manage")):
    target = fetch(db, User, user_id, "User")
    if set(body.roles) - set(ROLES):
        raise ApiError(422, "validation_error", "Unknown role")
    _guard_privilege(actor, target, body.roles)
    before = [r.name for r in target.roles]
    target.roles = list(db.scalars(select(Role).where(Role.name.in_(body.roles))))
    auth.revoke_all(db, target.id)
    audit.record(db, "user.roles_changed", actor.id, target, request, before=before, after=sorted(body.roles))
    db.commit()
    return ok(user_view(target))


@router.put("/users/{user_id}/active")
def set_active(user_id: uuid.UUID, body: ActiveIn, request: Request, db: Db, actor: P("users.manage")):
    target = fetch(db, User, user_id, "User")
    _guard_privilege(actor, target)
    target.is_active = body.is_active
    if not body.is_active:
        auth.revoke_all(db, target.id)
    audit.record(db, "user.active_changed", actor.id, target, request, active=body.is_active)
    db.commit()
    return ok(user_view(target))


# --- Reports -----------------------------------------------------------------------------------
def report_row(r: FraudReport) -> dict:
    return {"id": str(r.id), "tracking_id": r.tracking_id, "category": r.category, "status": r.status,
            "platform": r.platform, "province": r.province, "loss_amount": str(r.loss_amount) if r.loss_amount is not None else None,
            "loss_currency": r.loss_currency, "evidence_count": len(r.evidence), "share_consent": r.share_consent,
            "created_at": r.created_at.isoformat(), "updated_at": r.updated_at.isoformat()}


@router.get("/reports")
def reports(db: Db, page: Paging, _: P("reports.read"), status: str | None = None, category: str | None = None):
    stmt = select(FraudReport).order_by(FraudReport.created_at.desc())
    if status:
        stmt = stmt.where(FraudReport.status == status)
    if category:
        stmt = stmt.where(FraudReport.category == category)
    return page.run(db, stmt, report_row)


@router.get("/reports/{report_id}")
def report(report_id: uuid.UUID, request: Request, db: Db, actor: P("reports.read")):
    r = fetch(db, FraudReport, report_id, "Report")
    audit.record(db, "report.viewed", actor.id, r, request)
    db.commit()
    return ok(report_row(r) | {
        "description": r.description, "incident_date": r.incident_date.isoformat() if r.incident_date else None,
        "suspicious_url": r.suspicious_url, "suspect_account": r.suspect_account, "contact": r.contact,
        "anonymous": r.user_id is None,
        "evidence": [{"id": str(e.id), "filename": e.filename, "size": e.size, "mime": e.mime, "sha256": e.sha256,
                      "av_status": e.av_status} for e in r.evidence],
        "history": [{"status": h.status, "public_note": h.public_note, "internal_note": h.internal_note,
                     "at": h.created_at.isoformat()} for h in r.history]})


@router.post("/reports/{report_id}/status")
def report_status(report_id: uuid.UUID, body: ReportStatusIn, request: Request, db: Db, actor: P("reports.manage")):
    r = fetch(db, FraudReport, report_id, "Report")
    before, r.status = r.status, body.status
    r.updated_at = utcnow()
    db.add(ReportStatusHistory(report_id=r.id, status=body.status, public_note=body.public_note,
                               internal_note=body.internal_note, actor_id=actor.id))
    audit.record(db, "report.status_changed", actor.id, r, request, before=before, after=body.status)
    db.commit()
    return ok({"status": r.status})


@router.get("/reports/{report_id}/evidence/{evidence_id}")
def evidence(report_id: uuid.UUID, evidence_id: uuid.UUID, request: Request, db: Db, actor: P("evidence.read")):
    e = fetch(db, ReportEvidence, evidence_id, "Evidence")
    if e.report_id != report_id:
        raise not_found("Evidence")
    data = storage.get_evidence(e.object_key, str(report_id))
    audit.record(db, "evidence.downloaded", actor.id, e, request, report=str(report_id))
    db.commit()
    return Response(data, media_type="application/octet-stream", headers={
        "Content-Disposition": f"attachment; filename*=UTF-8''{quote(e.filename)}",
        "X-Content-Type-Options": "nosniff", "Cache-Control": "no-store"})


@router.post("/reports/{report_id}/referrals", status_code=201)
def refer(report_id: uuid.UUID, body: ReferralIn, request: Request, db: Db, actor: P("referrals.manage")):
    """Shares a written summary, never the raw report. Needs the reporter's consent and a signed agreement."""
    r = fetch(db, FraudReport, report_id, "Report")
    org = fetch(db, Organization, body.organization_id, "Organization")
    if not r.share_consent:
        raise ApiError(409, "consent_missing", "The reporter did not agree to share this report")
    if not org.is_active or not org.agreement_reference:
        raise ApiError(409, "agreement_missing", "This organization has no data-sharing agreement on record")
    if db.scalar(select(OrgReferral.id).where(OrgReferral.organization_id == org.id, OrgReferral.report_id == r.id)):
        raise ApiError(409, "already_referred", "This report was already referred to the organization")
    row = OrgReferral(organization_id=org.id, report_id=r.id, summary=body.summary, referred_by=actor.id)
    db.add(row)
    db.flush()
    audit.record(db, "report.referred", actor.id, r, request, organization=str(org.id))
    db.commit()
    return ok({"id": str(row.id)})


# --- Threat intelligence -----------------------------------------------------------------------
def indicator_view(t: ThreatIndicator) -> dict:
    return {"id": str(t.id), "type": t.type, "value": t.value, "severity": t.severity, "confidence": t.confidence,
            "malware": t.malware, "description": t.description, "tags": t.tags, "is_public": t.is_public, "revoked": t.revoked,
            "sources": [s.name for s in t.sources], "first_seen": t.first_seen.isoformat(),
            "last_seen": t.last_seen.isoformat(), "expires_at": t.expires_at.isoformat() if t.expires_at else None}


def _indicator_query(type, severity, q, revoked=None):
    stmt = select(ThreatIndicator).order_by(ThreatIndicator.last_seen.desc(), ThreatIndicator.id)
    if type:
        stmt = stmt.where(ThreatIndicator.type == type)
    if severity:
        stmt = stmt.where(ThreatIndicator.severity == severity)
    if q:
        stmt = stmt.where(or_(ThreatIndicator.value.icontains(q[:200], autoescape=True),
                              ThreatIndicator.malware.icontains(q[:200], autoescape=True)))
    if revoked is not None:
        stmt = stmt.where(ThreatIndicator.revoked.is_(revoked))
    return stmt


@router.get("/indicators")
def list_indicators(db: Db, page: Paging, _: P("threats.read"), type: str | None = None, severity: str | None = None,
                    q: str | None = None):
    return page.run(db, _indicator_query(type, severity, q), indicator_view)


@router.post("/indicators", status_code=201)
def add_indicator(body: IndicatorIn, request: Request, db: Db, actor: P("threats.manage")):
    source = db.scalars(select(ThreatSource).where(ThreatSource.slug == "analyst")).one()
    try:
        canon = indicators.canonical(body.type, body.value)
    except (InvalidUrl, ValueError) as e:
        raise ApiError(422, "invalid_indicator", "The value does not match the selected type") from e
    if not indicators.upsert_many(db, source, [body.model_dump()]):
        raise ApiError(409, "protected_indicator", "This is an official website on the protected list")
    row = db.scalars(select(ThreatIndicator).where(ThreatIndicator.value_hash == indicators.value_hash(body.type, canon))
                     .execution_options(populate_existing=True)).one()
    row.is_public, row.severity, row.revoked = body.is_public, body.severity, False
    audit.record(db, "indicator.created", actor.id, row, request, type=body.type)
    db.commit()
    return ok(indicator_view(row))


@router.patch("/indicators/{indicator_id}")
def edit_indicator(indicator_id: uuid.UUID, body: IndicatorPatch, request: Request, db: Db, actor: P("threats.manage")):
    row = fetch(db, ThreatIndicator, indicator_id, "Indicator")
    changes = body.model_dump(exclude_none=True)
    for k, v in changes.items():
        setattr(row, k, v)
    audit.record(db, "indicator.changed", actor.id, row, request, fields=sorted(changes))
    db.commit()
    return ok(indicator_view(row))


def to_stix(t: ThreatIndicator) -> dict | None:
    esc = t.value.replace("\\", "\\\\").replace("'", "\\'")
    pattern = {"domain": f"[domain-name:value = '{esc}']", "url": f"[url:value = 'http://{esc}' OR url:value = 'https://{esc}']",
               "ip": f"[ipv{6 if ':' in t.value else 4}-addr:value = '{esc}']",
               "sha256": f"[file:hashes.'SHA-256' = '{esc}']", "md5": f"[file:hashes.MD5 = '{esc}']"}.get(t.type)
    stamp = lambda d: d.strftime("%Y-%m-%dT%H:%M:%S.000Z")  # noqa: E731
    common = {"spec_version": "2.1", "created": stamp(t.created_at), "modified": stamp(max(t.updated_at, t.created_at))}
    refs = {"external_references": [{"source_name": s.name} for s in t.sources]} if t.sources else {}
    if t.type == "cve":
        return common | {"type": "vulnerability", "id": f"vulnerability--{t.id}", "name": t.value,
                         "external_references": [{"source_name": "cve", "external_id": t.value}]}
    if pattern is None:
        return None
    out = common | refs | {"type": "indicator", "id": f"indicator--{t.id}", "name": f"{t.type}: {t.value}"[:200],
                           "pattern": pattern, "pattern_type": "stix", "valid_from": stamp(t.first_seen),
                           "confidence": t.confidence, "indicator_types": ["malicious-activity"]}
    if t.expires_at and t.expires_at > t.first_seen:
        out["valid_until"] = stamp(t.expires_at)
    return out


@router.get("/indicators/export")
def export(request: Request, db: Db, actor: P("threats.manage"), format: str = "stix", type: str | None = None,
           limit: int = 5000):
    rows = db.scalars(_indicator_query(type, None, None, False).limit(max(1, min(limit, 20000)))).unique().all()
    audit.record(db, "indicator.exported", actor.id, None, request, format=format, count=len(rows))
    db.commit()
    if format == "csv":
        out = io.StringIO()
        w = csv.writer(out)
        w.writerow(["type", "value", "severity", "confidence", "malware", "last_seen"])
        for t in rows:
            cells = [t.type, t.value, t.severity, t.confidence, t.malware or "", t.last_seen.isoformat()]
            w.writerow([f"'{c}" if isinstance(c, str) and c[:1] in "=+-@\t" else c for c in cells])
        return Response(out.getvalue(), media_type="text/csv",
                        headers={"Content-Disposition": "attachment; filename=indicators.csv"})
    bundle = {"type": "bundle", "id": f"bundle--{uuid.uuid4()}", "objects": [s for t in rows if (s := to_stix(t))]}
    return Response(json.dumps(bundle), media_type="application/stix+json;version=2.1",
                    headers={"Content-Disposition": "attachment; filename=indicators.stix.json"})


def source_view(s: ThreatSource) -> dict:
    return {"id": str(s.id), "slug": s.slug, "name": s.name, "homepage": s.homepage, "license_note": s.license_note,
            "enabled": s.enabled, "public_display": s.public_display, "interval_minutes": s.interval_minutes,
            "last_sync_at": s.last_sync_at.isoformat() if s.last_sync_at else None, "last_status": s.last_status,
            "last_error": s.last_error, "last_count": s.last_count, "automatic": s.slug in feeds.FEEDS}


@router.get("/feeds")
def list_feeds(db: Db, _: P("threats.read")):
    return ok([source_view(s) for s in db.scalars(select(ThreatSource).order_by(ThreatSource.name))])


@router.patch("/feeds/{source_id}")
def edit_feed(source_id: uuid.UUID, body: SourcePatch, request: Request, db: Db, actor: P("feeds.manage")):
    row = fetch(db, ThreatSource, source_id, "Feed")
    changes = body.model_dump(exclude_none=True)
    for k, v in changes.items():
        setattr(row, k, v)
    audit.record(db, "feed.changed", actor.id, row, request, **changes)
    db.commit()
    return ok(source_view(row))


@router.post("/feeds/{source_id}/sync", status_code=202)
def sync_feed(source_id: uuid.UUID, request: Request, db: Db, actor: P("feeds.manage")):
    row = fetch(db, ThreatSource, source_id, "Feed")
    if row.slug not in feeds.FEEDS:
        raise ApiError(409, "manual_source", "This source is not synchronized")
    try:
        from ...workers import tasks
        tasks.sync_feed.delay(row.slug)
        status_out = "queued"
    except ImportError:
        row.last_count = indicators.upsert_many(db, row, feeds.FEEDS[row.slug]())
        row.last_status, row.last_error, row.last_sync_at = "ok", None, utcnow()
        status_out = "synced"
    audit.record(db, "feed.sync_requested", actor.id, row, request)
    db.commit()
    return ok({"status": status_out})


# --- Detection rules ---------------------------------------------------------------------------
def rule_view(r: DetectionRule) -> dict:
    return {"id": str(r.id), "code": r.code, "category": r.category, "weight": r.weight, "enabled": r.enabled,
            "groups": r.groups, "negation": r.negation, "title": r.title}


@router.get("/rules")
def rules(db: Db, _: P("rules.manage")):
    return ok([rule_view(r) for r in db.scalars(select(DetectionRule).order_by(DetectionRule.code))])


@router.patch("/rules/{rule_id}")
def edit_rule(rule_id: uuid.UUID, body: RulePatch, request: Request, db: Db, actor: P("rules.manage")):
    row = fetch(db, DetectionRule, rule_id, "Rule")
    changes = body.model_dump(exclude_none=True)
    if "groups" in changes or "negation" in changes:
        problem = scam_rules.validate_patterns(changes.get("groups", row.groups), changes.get("negation", row.negation) or None)
        if problem:
            raise ApiError(422, "invalid_rule", problem)
    for k, v in changes.items():
        setattr(row, k, v or None if k == "negation" else v)
    audit.record(db, "rule.changed", actor.id, row, request, fields=sorted(changes))
    db.commit()
    return ok(rule_view(row))


@router.post("/rules/test")
def test_rules(body: RuleTestIn, db: Db, _: P("rules.manage")):
    from ...services.scans import db_rules
    hits = scam_rules.match_rules(body.text, db_rules(db))
    return ok({"score": scam_rules.rule_score(hits), "hits": [{"code": h["code"], "weight": h["weight"],
                                                              "evidence": h["evidence"]} for h in hits]})


# --- Advisories --------------------------------------------------------------------------------
def advisory_view(a: SecurityAdvisory) -> dict:
    return {"id": str(a.id), "category": a.category, "severity": a.severity, "status": a.status,
            "verification": a.verification, "title_en": a.title_en, "title_km": a.title_km, "summary_en": a.summary_en,
            "summary_km": a.summary_km, "source_name": a.source_name, "source_url": a.source_url,
            "created_at": a.created_at.isoformat(), "published_at": a.published_at.isoformat() if a.published_at else None}


@router.get("/alerts")
def list_alerts(db: Db, page: Paging, _: P("alerts.write"), status: str | None = None):
    stmt = select(SecurityAdvisory).where(SecurityAdvisory.organization_id.is_(None)).order_by(SecurityAdvisory.created_at.desc())
    return page.run(db, stmt.where(SecurityAdvisory.status == status) if status else stmt, advisory_view)


def _advisory_values(body: AdvisoryIn) -> dict:
    values = body.model_dump()
    values["source_url"] = str(body.source_url) if body.source_url else None
    if body.verification == "verified" and not values["source_url"]:
        raise ApiError(422, "source_required", "A verified alert needs a link to its official source")
    return values


@router.post("/alerts", status_code=201)
def create_alert(body: AdvisoryIn, request: Request, db: Db, actor: P("alerts.write")):
    row = SecurityAdvisory(**_advisory_values(body), author_id=actor.id)
    db.add(row)
    db.flush()
    audit.record(db, "alert.created", actor.id, row, request)
    db.commit()
    return ok(advisory_view(row))


@router.put("/alerts/{alert_id}")
def edit_alert(alert_id: uuid.UUID, body: AdvisoryIn, request: Request, db: Db, actor: P("alerts.write")):
    row = fetch(db, SecurityAdvisory, alert_id, "Alert")
    if row.status != "draft" or row.organization_id:
        raise ApiError(409, "not_editable", "Only drafts can be edited")
    for k, v in _advisory_values(body).items():
        setattr(row, k, v)
    audit.record(db, "alert.changed", actor.id, row, request)
    db.commit()
    return ok(advisory_view(row))


@router.post("/alerts/{alert_id}/{action}")
def alert_action(alert_id: uuid.UUID, action: str, request: Request, db: Db, actor: P("alerts.publish")):
    row = fetch(db, SecurityAdvisory, alert_id, "Alert")
    allowed = {"publish": ("draft", "published"), "archive": ("published", "archived")}
    if action not in allowed or row.organization_id:
        raise not_found("Action")
    if row.status != allowed[action][0]:
        raise ApiError(409, "wrong_status", f"This alert is {row.status}")
    row.status = allowed[action][1]
    if action == "publish":
        row.approved_by, row.published_at = actor.id, utcnow()
    audit.record(db, f"alert.{action}", actor.id, row, request)
    db.commit()
    if action == "publish":
        try:
            from ...workers import tasks
            tasks.broadcast_advisory.delay(str(row.id))
        except ImportError:
            pass
    return ok(advisory_view(row))


# --- Emergency contacts ------------------------------------------------------------------------
def contact_view(c: EmergencyContact) -> dict:
    return {"id": str(c.id), "kind": c.kind, "name_en": c.name_en, "name_km": c.name_km, "phones": c.phones,
            "email": c.email, "website": c.website, "source_url": c.source_url, "position": c.position,
            "verified_at": c.verified_at.isoformat() if c.verified_at else None}


def _contact_values(body: ContactIn) -> dict:
    return body.model_dump() | {"website": str(body.website) if body.website else None,
                                "source_url": str(body.source_url) if body.source_url else None}


@router.get("/contacts")
def list_contacts(db: Db, _: P("contacts.manage")):
    return ok([contact_view(c) for c in db.scalars(select(EmergencyContact).order_by(EmergencyContact.position))])


@router.post("/contacts", status_code=201)
def add_contact(body: ContactIn, request: Request, db: Db, actor: P("contacts.manage")):
    if db.scalar(select(EmergencyContact.id).where(EmergencyContact.name_en == body.name_en)):
        raise ApiError(409, "duplicate", "This contact already exists")
    row = EmergencyContact(**_contact_values(body))
    db.add(row)
    db.flush()
    audit.record(db, "contact.created", actor.id, row, request)
    db.commit()
    return ok(contact_view(row))


@router.put("/contacts/{contact_id}")
def edit_contact(contact_id: uuid.UUID, body: ContactIn, request: Request, db: Db, actor: P("contacts.manage")):
    row = fetch(db, EmergencyContact, contact_id, "Contact")
    for k, v in _contact_values(body).items():
        setattr(row, k, v)
    row.verified_at = row.verified_by = None  # any edit must be verified again
    audit.record(db, "contact.changed", actor.id, row, request)
    db.commit()
    return ok(contact_view(row))


@router.post("/contacts/{contact_id}/verify")
def verify_contact(contact_id: uuid.UUID, request: Request, db: Db, actor: P("contacts.manage")):
    row = fetch(db, EmergencyContact, contact_id, "Contact")
    if not row.source_url:
        raise ApiError(409, "source_required", "Add the official page where you confirmed these details")
    row.verified_at, row.verified_by = utcnow(), actor.id
    audit.record(db, "contact.verified", actor.id, row, request)
    db.commit()
    return ok(contact_view(row))


@router.delete("/contacts/{contact_id}")
def remove_contact(contact_id: uuid.UUID, request: Request, db: Db, actor: P("contacts.manage")):
    row = fetch(db, EmergencyContact, contact_id, "Contact")
    audit.record(db, "contact.deleted", actor.id, row, request, name=row.name_en)
    db.delete(row)
    db.commit()
    return ok({"status": "deleted"})


# --- Academy -----------------------------------------------------------------------------------
def course_view(c: Course) -> dict:
    return {"id": str(c.id), "slug": c.slug, "title_en": c.title_en, "title_km": c.title_km, "summary_en": c.summary_en,
            "summary_km": c.summary_km, "published": c.published, "position": c.position,
            "moodle_course_id": c.moodle_course_id,
            "lessons": [{"id": str(x.id), "title_en": x.title_en, "title_km": x.title_km, "body_en": x.body_en,
                         "body_km": x.body_km, "video_url": x.video_url, "position": x.position} for x in c.lessons],
            "quiz_id": str(c.quiz.id) if c.quiz else None,
            "questions": [{"id": str(q.id), "kind": q.kind, "prompt_en": q.prompt_en, "prompt_km": q.prompt_km,
                           "choices": q.choices, "correct_index": q.correct_index, "explanation_en": q.explanation_en,
                           "explanation_km": q.explanation_km, "position": q.position}
                          for q in (c.quiz.questions if c.quiz else [])]}


@router.get("/courses")
def list_courses(db: Db, _: P("courses.manage")):
    return ok([course_view(c) for c in db.scalars(select(Course).order_by(Course.position))])


@router.post("/courses", status_code=201)
def add_course(body: CourseIn, request: Request, db: Db, actor: P("courses.manage")):
    row = Course(slug=f"course-{uuid.uuid4().hex[:10]}", **body.model_dump(), quiz=Quiz())
    db.add(row)
    db.flush()
    audit.record(db, "course.created", actor.id, row, request)
    db.commit()
    return ok(course_view(row))


@router.put("/courses/{course_id}")
def edit_course(course_id: uuid.UUID, body: CourseIn, request: Request, db: Db, actor: P("courses.manage")):
    row = fetch(db, Course, course_id, "Course")
    for k, v in body.model_dump().items():
        setattr(row, k, v)
    audit.record(db, "course.changed", actor.id, row, request)
    db.commit()
    return ok(course_view(row))


def _lesson_values(body: LessonIn) -> dict:
    return body.model_dump() | {"video_url": str(body.video_url) if body.video_url else None}


@router.post("/courses/{course_id}/lessons", status_code=201)
def add_lesson(course_id: uuid.UUID, body: LessonIn, request: Request, db: Db, actor: P("courses.manage")):
    c = fetch(db, Course, course_id, "Course")
    row = Lesson(course_id=c.id, **_lesson_values(body))
    db.add(row)
    db.flush()
    audit.record(db, "lesson.created", actor.id, row, request)
    db.commit()
    return ok({"id": str(row.id)})


@router.put("/lessons/{lesson_id}")
def edit_lesson(lesson_id: uuid.UUID, body: LessonIn, request: Request, db: Db, actor: P("courses.manage")):
    row = fetch(db, Lesson, lesson_id, "Lesson")
    for k, v in _lesson_values(body).items():
        setattr(row, k, v)
    audit.record(db, "lesson.changed", actor.id, row, request)
    db.commit()
    return ok({"id": str(row.id)})


def _question_values(body: QuestionIn) -> dict:
    if body.correct_index >= len(body.choices):
        raise ApiError(422, "validation_error", "The correct answer must be one of the choices")
    return body.model_dump()


@router.post("/courses/{course_id}/questions", status_code=201)
def add_question(course_id: uuid.UUID, body: QuestionIn, request: Request, db: Db, actor: P("courses.manage")):
    c = fetch(db, Course, course_id, "Course")
    if c.quiz is None:
        c.quiz = Quiz()
        db.flush()
    row = QuizQuestion(quiz_id=c.quiz.id, **_question_values(body))
    db.add(row)
    db.flush()
    audit.record(db, "question.created", actor.id, row, request)
    db.commit()
    return ok({"id": str(row.id)})


@router.put("/questions/{question_id}")
def edit_question(question_id: uuid.UUID, body: QuestionIn, request: Request, db: Db, actor: P("courses.manage")):
    row = fetch(db, QuizQuestion, question_id, "Question")
    for k, v in _question_values(body).items():
        setattr(row, k, v)
    audit.record(db, "question.changed", actor.id, row, request)
    db.commit()
    return ok({"id": str(row.id)})


@router.delete("/{kind}/{item_id}")
def delete_content(kind: str, item_id: uuid.UUID, request: Request, db: Db, actor: P("courses.manage")):
    model = {"lessons": Lesson, "questions": QuizQuestion}.get(kind)
    if model is None:
        raise not_found()
    row = fetch(db, model, item_id, "Item")
    audit.record(db, f"{kind[:-1]}.deleted", actor.id, row, request)
    db.delete(row)
    db.commit()
    return ok({"status": "deleted"})


@router.get("/moodle/courses")
def moodle_courses(_: P("courses.manage")):
    if not moodle.configured():
        raise ApiError(409, "not_configured", "Set MOODLE_URL and MOODLE_TOKEN to connect Moodle")
    try:
        return ok(moodle.list_courses())
    except Exception as e:
        raise ApiError(502, "moodle_unavailable", "Moodle did not answer correctly") from e


# --- Settings ----------------------------------------------------------------------------------
@router.get("/ai-providers")
def ai_providers(db: Db, _: P("ai.manage")):
    active = ai.active_provider(db)
    return ok([{"id": str(p.id), "slug": p.slug, "enabled": p.enabled, "priority": p.priority, "model": p.model,
                "key_configured": ai.configured(p.slug), "active": bool(active and active.slug == p.slug)}
               for p in db.scalars(select(AIProvider).order_by(AIProvider.priority))])


@router.patch("/ai-providers/{provider_id}")
def edit_provider(provider_id: uuid.UUID, body: ProviderPatch, request: Request, db: Db, actor: P("ai.manage")):
    row = fetch(db, AIProvider, provider_id, "Provider")
    changes = body.model_dump(exclude_none=True)
    if changes.get("enabled") and not ai.configured(row.slug):
        raise ApiError(409, "not_configured", "Add this provider's key to the server environment first")
    for k, v in changes.items():
        setattr(row, k, v)
    audit.record(db, "ai_provider.changed", actor.id, row, request, **changes)
    db.commit()
    return ok({"status": "saved"})


@router.get("/settings/retention")
def get_retention(db: Db, _: P("settings.manage")):
    row = db.get(SystemSetting, "retention")
    return ok(RETENTION_DEFAULTS | (row.value if row else {}))


@router.put("/settings/retention")
def set_retention(body: RetentionIn, request: Request, db: Db, actor: P("settings.manage")):
    db.merge(SystemSetting(key="retention", value=body.model_dump(), description="Data retention in days"))
    audit.record(db, "settings.retention_changed", actor.id, None, request, **body.model_dump())
    db.commit()
    return ok(body.model_dump())


# --- Organizations -----------------------------------------------------------------------------
@router.get("/organizations")
def organizations(db: Db, _: P("orgs.manage")):
    members = dict(db.execute(select(OrganizationMember.organization_id, func.count())
                              .group_by(OrganizationMember.organization_id)).all())
    return ok([{"id": str(o.id), "name": o.name, "kind": o.kind, "is_active": o.is_active,
                "agreement_reference": o.agreement_reference, "members": members.get(o.id, 0)}
               for o in db.scalars(select(Organization).order_by(Organization.name))])


@router.post("/organizations", status_code=201)
def add_organization(body: OrganizationIn, request: Request, db: Db, actor: P("orgs.manage")):
    if db.scalar(select(Organization.id).where(Organization.name == body.name)):
        raise ApiError(409, "duplicate", "This organization already exists")
    row = Organization(**body.model_dump())
    db.add(row)
    db.flush()
    audit.record(db, "organization.created", actor.id, row, request)
    db.commit()
    return ok({"id": str(row.id)})


@router.post("/organizations/{organization_id}/members", status_code=201)
def add_member(organization_id: uuid.UUID, body: MemberIn, request: Request, db: Db, actor: P("orgs.manage")):
    org = fetch(db, Organization, organization_id, "Organization")
    target = auth.find_user(db, body.email)
    if target is None or target.email_verified_at is None:
        raise not_found("Verified user")
    if db.scalar(select(OrganizationMember.id).where(OrganizationMember.organization_id == org.id,
                                                     OrganizationMember.user_id == target.id)):
        raise ApiError(409, "duplicate", "Already a member")
    db.add(OrganizationMember(organization_id=org.id, user_id=target.id, role=body.role))
    audit.record(db, "organization.member_added", actor.id, org, request, user=str(target.id), role=body.role)
    db.commit()
    return ok({"status": "added"})
