import logging
import uuid
from datetime import timedelta

from sqlalchemy import delete, select

from ..core.config import get_settings
from ..core.database import SessionLocal
from ..integrations import feeds, push, storage
from ..models import (
    AuditLog,
    Device,
    FileAnalysis,
    Notification,
    NotificationPreference,
    OneTimeCode,
    ScanRequest,
    SecurityAdvisory,
    SystemSetting,
    ThreatIndicator,
    ThreatSource,
    User,
    UserSession,
)
from ..models.mixins import utcnow
from ..repositories.indicators import upsert_many
from ..services import scans
from .celery_app import celery

log = logging.getLogger("cybershield")
SEVERITY = {"info": 0, "low": 1, "medium": 2, "high": 3, "critical": 4}
RETENTION_DEFAULTS = {"scan_days": 90, "guest_scan_days": 7, "audit_days": 730, "indicator_expired_days": 180}


def _drop_object(row: FileAnalysis | None) -> None:
    if row and row.object_key:
        try:
            storage.delete(get_settings().bucket_quarantine, row.object_key)
            row.object_key, row.object_deleted_at = None, utcnow()
        except Exception as e:  # retried by expire_stuck_files
            log.error("quarantine delete failed: %s", type(e).__name__)


@celery.task(name="tasks.finish_file_scan")
def finish_file_scan(static: dict, request_id: str, filename: str) -> None:
    with SessionLocal() as db:
        req = db.get(ScanRequest, uuid.UUID(request_id))
        row = db.scalars(select(FileAnalysis).where(FileAnalysis.request_id == uuid.UUID(request_id))).first()
        if req is None or row is None:
            return
        if req.status == "pending":
            scans.save_result(db, req, scans.build_file_result(db, filename, row.size, row.sha256, static))
            row.detected_type = static["detected_type"]
            row.antivirus_status = static["antivirus"]["status"]
            row.antivirus_signature = static["antivirus"]["signature"]
            row.yara_matches = [m["rule"] for m in static["yara"]]
        _drop_object(row)
        db.commit()


def _fail(db, req: ScanRequest) -> None:
    req.status, req.error_code = "failed", "analysis_failed"
    _drop_object(db.scalars(select(FileAnalysis).where(FileAnalysis.request_id == req.id)).first())


@celery.task(name="tasks.fail_file_scan")
def fail_file_scan(*args, request_id: str) -> None:
    with SessionLocal() as db:
        req = db.get(ScanRequest, uuid.UUID(request_id))
        if req and req.status == "pending":
            _fail(db, req)
            db.commit()


@celery.task(name="tasks.expire_stuck_files")
def expire_stuck_files() -> int:
    """Uploaded files never outlive 30 minutes, whatever happened to their scan."""
    with SessionLocal() as db:
        cutoff = utcnow() - timedelta(minutes=30)
        rows = db.execute(select(ScanRequest, FileAnalysis).join(FileAnalysis, FileAnalysis.request_id == ScanRequest.id)
                          .where(FileAnalysis.object_key.is_not(None), ScanRequest.created_at < cutoff)).unique().all()
        for req, row in rows:
            _fail(db, req) if req.status == "pending" else _drop_object(row)
        db.commit()
        return len(rows)


@celery.task(name="tasks.sync_feed")
def sync_feed(slug: str) -> dict:
    with SessionLocal() as db:
        source = db.scalars(select(ThreatSource).where(ThreatSource.slug == slug).with_for_update(skip_locked=True)).first()
        if source is None or slug not in feeds.FEEDS:
            return {"status": "skipped"}
        try:
            source.last_count = upsert_many(db, source, feeds.FEEDS[slug]())
            source.last_status, source.last_error = "ok", None
        except Exception as e:
            db.rollback()
            source = db.scalars(select(ThreatSource).where(ThreatSource.slug == slug)).one()
            source.last_status = "error"
            source.last_error = str(e)[:255] if isinstance(e, feeds.FeedError) else type(e).__name__
            log.warning("feed %s failed: %s", slug, source.last_error)
        source.last_sync_at = utcnow()
        db.commit()
        return {"status": source.last_status, "count": source.last_count, "error": source.last_error}


@celery.task(name="tasks.sync_due_feeds")
def sync_due_feeds() -> list[str]:
    with SessionLocal() as db:
        due = [s.slug for s in db.scalars(select(ThreatSource).where(ThreatSource.enabled))
               if s.slug in feeds.FEEDS and (s.last_sync_at is None
                                             or s.last_sync_at < utcnow() - timedelta(minutes=s.interval_minutes))]
    for slug in due:
        sync_feed.delay(slug)
    return due


def wants(pref: NotificationPreference | None, advisory: SecurityAdvisory) -> bool:
    if pref is None:
        return SEVERITY.get(advisory.severity, 2) >= SEVERITY["medium"]
    return (advisory.category not in (pref.muted_categories or [])
            and SEVERITY.get(advisory.severity, 2) >= SEVERITY.get(pref.min_severity, 2))


@celery.task(name="tasks.broadcast_advisory")
def broadcast_advisory(advisory_id: str) -> dict:
    with SessionLocal() as db:
        adv = db.get(SecurityAdvisory, uuid.UUID(advisory_id))
        if adv is None or adv.status != "published" or adv.organization_id is not None:
            return {"notified": 0}
        prefs = {p.user_id: p for p in db.scalars(select(NotificationPreference))}
        done = set(db.scalars(select(Notification.user_id).where(Notification.advisory_id == adv.id)))
        targets = [u for u in db.scalars(select(User.id).where(User.is_active)) if u not in done and wants(prefs.get(u), adv)]
        db.add_all(Notification(user_id=u, advisory_id=adv.id, kind="advisory", title_en=adv.title_en,
                                title_km=adv.title_km) for u in targets)
        allowed = {u for u in targets if prefs.get(u) is None or prefs[u].push_enabled}
        messages = []
        for d in db.scalars(select(Device)):
            if (d.user_id is None and wants(None, adv)) or d.user_id in allowed:
                # Lock-screen text carries only the public advisory title.
                title = "ការព្រមានសុវត្ថិភាព" if d.locale == "km" else "Security alert"
                messages.append((d.push_token, title, adv.title_km if d.locale == "km" else adv.title_en,
                                 {"type": "advisory", "id": str(adv.id)}))
        db.commit()
        dead = push.send_many(messages)
        if dead:
            db.execute(delete(Device).where(Device.push_token.in_(dead)))
            db.commit()
        return {"notified": len(targets), "push": len(messages) if push.configured() else 0}


def retention_settings(db) -> dict:
    row = db.get(SystemSetting, "retention")
    return RETENTION_DEFAULTS | (row.value if row else {})


@celery.task(name="tasks.enforce_retention")
def enforce_retention() -> dict:
    with SessionLocal() as db:
        cfg, now = retention_settings(db), utcnow()
        counts = {}
        for name, stmt in {
            "scans": delete(ScanRequest).where(ScanRequest.created_at < now - timedelta(days=cfg["scan_days"])),
            "guest_scans": delete(ScanRequest).where(ScanRequest.user_id.is_(None),
                                                     ScanRequest.created_at < now - timedelta(days=cfg["guest_scan_days"])),
            "sessions": delete(UserSession).where(UserSession.expires_at < now),
            "codes": delete(OneTimeCode).where(OneTimeCode.expires_at < now - timedelta(days=1)),
            "unverified_users": delete(User).where(User.email_verified_at.is_(None),
                                                   User.created_at < now - timedelta(days=7)),
            "audit": delete(AuditLog).where(AuditLog.created_at < now - timedelta(days=cfg["audit_days"])),
            "indicators": delete(ThreatIndicator).where(
                ThreatIndicator.expires_at < now - timedelta(days=cfg["indicator_expired_days"])),
        }.items():
            counts[name] = db.execute(stmt).rowcount
        db.commit()
        log.info("retention %s", counts)
        return counts
