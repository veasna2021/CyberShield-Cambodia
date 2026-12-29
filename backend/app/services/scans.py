"""Combines rules, threat intelligence, reputation and AI into one result shape."""
import re

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..integrations import reputation
from ..integrations.ai.base import AIError
from ..integrations.ai.registry import active_provider
from ..models import DetectionRule, QrAnalysis, ScamAnalysis, ScanRequest, ScanResult, UrlAnalysis, User
from ..repositories import indicators
from ..security.crypto import keyed_hash, new_token
from ..security.redact import defang, redact
from . import qr_parser, scam_rules, url_analysis
from .knowledge import combine, finding, outcome, security_data

_URL_IN_TEXT = re.compile(r"(?i)https?://\S+")


def db_rules(db: Session) -> list[dict]:
    rows = db.scalars(select(DetectionRule).where(DetectionRule.enabled)).all()
    return [{"code": r.code, "category": r.category, "weight": r.weight, "groups": r.groups, "negation": r.negation,
             "title": r.title, "detail": r.detail} for r in rows]


def assess_url(db: Session, p: url_analysis.ParsedUrl) -> dict:
    """Score one parsed URL. Unknown addresses stay 'unknown'; they are never reported as safe."""
    findings = list(p.findings)
    sources = []
    match = indicators.match_url(db, p)
    if match:
        findings.append(finding("url_malicious_match", ", ".join(s.name for s in match.sources) or match.type,
                                weight=max(60, min(95, match.confidence))))
    sources.append({"name": "CyberShield threat list", "status": "malicious" if match else "not_listed", "detail": ""})
    cleared = False
    registration = None
    if not p.official_brand or p.userinfo:
        for v in reputation.check_url(p.lookup_url, p.host, p.registrable, p.is_ip):
            sources.append(v.public())
            if v.status == "malicious":
                findings.append(finding("url_provider_flagged", f"{v.provider} {v.detail}".strip()))
            cleared = cleared or v.status == "clean"
            if v.provider == "RDAP" and v.data:
                registration = v.data
                if v.data["age_days"] < 30:
                    findings.append(finding("url_new_domain", v.data["registered_on"]))
    if findings:
        score = combine([f["weight"] for f in findings])
        strong = match or any(f["code"] == "url_provider_flagged" for f in findings)
        confidence = "high" if strong else "medium" if score >= 50 else "low"
    elif p.official_brand:
        score, confidence = 0, "high"
    elif cleared:
        score, confidence = 5, "medium"
    else:
        score, confidence = None, "low"
    data = url_analysis.describe(p) | {"registration": registration}
    category = "phishing" if score is not None and score >= 25 else "none"
    return outcome("url", score, confidence, category, findings, data, sources)


def analyze_message(db: Session, text: str, allow_external_ai: bool) -> dict:
    hits = scam_rules.match_rules(text, db_rules(db))
    urls = [assess_url(db, p) for p in url_analysis.extract_urls(scam_rules.normalize(text))]
    findings = [{k: v for k, v in h.items() if k != "category"} for h in hits]
    worst = max(urls, key=lambda u: u["risk_score"] or 0, default=None)
    if worst:
        findings += [{**f, "evidence": f["evidence"] or worst["data"]["defanged_url"]} for f in worst["findings"]]
    weights = [h["weight"] for h in hits] + ([worst["risk_score"]] if worst and worst["risk_score"] else [])
    base = combine(weights) if weights else None
    ai_info = {"used": False, "provider": None, "model": None, "explanation": None}
    ai_score = None
    sources = [{"name": "Scam rules", "status": "match" if hits else "no_match", "detail": ""}]
    provider = active_provider(db)
    category = scam_rules.main_category(hits)
    confidence = "high" if len(hits) >= 2 or (base or 0) >= 75 else "medium" if hits or base else "low"
    if provider and provider.external and not allow_external_ai:
        sources.append({"name": "AI", "status": "skipped", "detail": "consent not given"})
    elif provider:
        try:
            verdict = provider.assess(redact(text)[:8000])
            ai_score = max(0, min(100, verdict.risk_score))
            clean = lambda t: _URL_IN_TEXT.sub(lambda m: defang(m.group(0)), t)[:1200]  # noqa: E731
            ai_info = {"used": True, "provider": provider.slug, "model": provider.model,
                       "explanation": {"en": clean(verdict.explanation_en), "km": clean(verdict.explanation_km)}}
            # AI can raise a score but never lower one, so a message cannot talk its way to "safe".
            if ai_score > (base or 0):
                base = round((base or 0) + 0.7 * (ai_score - (base or 0)))
            elif base is None:
                base = ai_score
            if category == "none" and ai_score >= 25:
                category = verdict.category
            sources.append({"name": "AI", "status": "ok", "detail": provider.slug})
        except AIError as e:
            sources.append({"name": "AI", "status": "error", "detail": str(e)})
    if base is None and len(text.strip()) >= 20 and not urls:
        base = 5  # readable text with no warning signs
    if category == "none" and worst and (worst["risk_score"] or 0) >= 25:
        category = "phishing"
    data = {"urls": [{"defanged_url": u["data"]["defanged_url"], "risk_level": u["risk_level"],
                      "risk_score": u["risk_score"]} for u in urls]}
    result = outcome("message", base, confidence, category, findings, data, sources, ai_info)
    result["_scam"] = {"rule_codes": [h["code"] for h in hits], "rule_score": scam_rules.rule_score(hits),
                       "url_count": len(urls), "ai_provider": ai_info["provider"], "ai_score": ai_score}
    return result


def analyze_qr(db: Session, payload: str) -> dict:
    d = security_data()
    text = payload.strip()
    lower = text.lower()
    if qr_parser.looks_like_emv(text):
        info = qr_parser.parse_payment(text)
        findings = []
        if not info["checksum_valid"]:
            findings.append(finding("qr_crc_invalid"))
        if not info["format_valid"]:
            findings.append(finding("qr_format_invalid", ", ".join(info["errors"])))
        if info.get("expired"):
            findings.append(finding("qr_expired"))
        if not findings:
            findings.append(finding("qr_payment_unverified", info.get("merchant_name")))
        return outcome("qr", combine([f["weight"] for f in findings]), "medium", "none", findings,
                       {"payload_type": "payment", "payment": info})
    if any(lower.startswith(p) for p in d["login_qr_prefixes"]):
        return outcome("qr", 85, "high", "social_engineering", [finding("qr_login_token")], {"payload_type": "login"})
    scheme = lower.split(":", 1)[0] if ":" in lower else ""
    if scheme in ("javascript", "data", "vbscript", "file"):
        return outcome("qr", 70, "high", "phishing", [finding("url_dangerous_scheme", scheme)],
                       {"payload_type": "script"})
    if scheme in d["app_link_schemes"]:
        return outcome("qr", 45, "medium", "malicious_app", [finding("qr_app_link", scheme)],
                       {"payload_type": "app_link"})
    try:
        p = url_analysis.parse_url(text)
        result = assess_url(db, p)
        return result | {"kind": "qr", "data": result["data"] | {"payload_type": "url"}}
    except url_analysis.InvalidUrl:
        pass
    kind = "wifi" if lower.startswith("wifi:") else "contact" if lower.startswith(("begin:vcard", "mecard:")) else "text"
    if kind == "text" and len(text) >= 20:
        result = analyze_message(db, text, False)
        result.pop("_scam")
        return result | {"kind": "qr", "data": result["data"] | {"payload_type": "text"}}
    return outcome("qr", None, "low", "none", [], {"payload_type": kind})


def build_file_result(db: Session, filename: str, size: int, sha256: str, static: dict | None) -> dict:
    """static is None for a fingerprint-only check, where the file itself was never uploaded."""
    findings, sources = [], []
    match = indicators.match_hash(db, sha256)
    if match:
        findings.append(finding("file_known_bad_hash", match.malware))
    sources.append({"name": "CyberShield threat list", "status": "malicious" if match else "not_listed", "detail": ""})
    cleared = False
    for v in reputation.check_hash(sha256):
        sources.append(v.public())
        cleared = cleared or v.status == "clean"
        if v.status == "malicious":
            findings.append(finding("file_known_bad_hash", f"{v.provider} {v.detail}".strip()))
    data = {"filename": filename, "size": size, "sha256": sha256, "uploaded": static is not None}
    if static:
        av = static["antivirus"]
        sources.append({"name": "ClamAV", "status": av["status"], "detail": av.get("signature") or ""})
        if av["status"] == "infected":
            findings.append(finding("file_malware_av", av["signature"]))
        for m in static["yara"]:
            findings.append(finding("file_yara", m["rule"], weight=m["weight"]))
        findings += [finding(code, ev) for code, ev in static["codes"]]
        cleared = cleared or av["status"] == "clean"
        data |= {"detected_type": static["detected_type"], "metadata": static["metadata"], "antivirus": av,
                 "yara": [m["rule"] for m in static["yara"]]}
    if findings:
        score = combine([f["weight"] for f in findings])
        confidence = "high" if any(f["code"] in ("file_malware_av", "file_known_bad_hash") for f in findings) else "medium"
    elif cleared:
        score, confidence = 5, "medium"
    else:
        score, confidence = None, "low"
    return outcome("file", score, confidence, "malicious_app" if (score or 0) >= 50 else "none", findings, data, sources)


def new_request(db: Session, kind: str, user: User | None, content: str, source: str = "other") -> tuple[ScanRequest, str | None]:
    token = None if user else new_token(24)
    req = ScanRequest(kind=kind, user_id=user.id if user else None, source=source, input_hash=keyed_hash(content),
                      guest_token_hash=keyed_hash(token) if token else None)
    db.add(req)
    db.flush()
    return req, token


def save_result(db: Session, req: ScanRequest, result: dict) -> ScanResult:
    scam = result.pop("_scam", None)
    row = ScanResult(risk_level=result["risk_level"], risk_score=result["risk_score"],
                     confidence=result["confidence"], category=result["category"], payload=result)
    req.result = row
    req.status = "completed"
    db.flush()
    data = result["data"]
    if scam:
        db.add(ScamAnalysis(result_id=row.id, **scam))
    if result["kind"] == "url" or data.get("payload_type") == "url":
        db.add(UrlAnalysis(result_id=row.id, host=data["host"][:255], registrable_domain=data["registrable_domain"][:255],
                           finding_codes=[f["code"] for f in result["findings"]], providers=result["sources"]))
    if result["kind"] == "qr":
        pay = data.get("payment") or {}
        db.add(QrAnalysis(result_id=row.id, payload_type=data["payload_type"], format_valid=pay.get("format_valid"),
                          checksum_valid=pay.get("checksum_valid"), currency=(pay.get("currency") or None) and pay["currency"][:3]))
    return row


def view(req: ScanRequest, token: str | None = None) -> dict:
    base = {"id": str(req.id), "status": req.status, "kind": req.kind, "analyzed_at": req.created_at.isoformat(),
            "result_token": token, "error_code": req.error_code, "offline": False}
    return base | (req.result.payload if req.result else {})


