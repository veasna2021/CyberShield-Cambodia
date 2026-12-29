import hashlib
import ipaddress
import re
from datetime import timedelta

from sqlalchemy import func, or_, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from ..models import ThreatIndicator, ThreatSource, indicator_sources
from ..models.mixins import utcnow
from ..services.knowledge import security_data
from ..services.url_analysis import InvalidUrl, ParsedUrl, parse_url

TTL_DAYS = {"url": 30, "domain": 90, "ip": 30, "sha256": 730, "md5": 730}


def canonical(kind: str, value: str) -> str:
    """One spelling per indicator, so the same threat from two feeds becomes one row."""
    value = value.strip()
    if kind in ("url", "domain"):
        p = parse_url(value)
        if kind == "domain":
            return p.host
        query = f"?{p.query}" if p.query else ""
        port = f":{p.port}" if p.port and p.port not in (80, 443) else ""
        return f"{p.host}{port}{p.path.rstrip('/')}{query}"
    if kind == "ip":
        return str(ipaddress.ip_address(value))
    if kind == "sha256" and not re.fullmatch(r"[0-9a-fA-F]{64}", value):
        raise ValueError("bad sha256")
    if kind == "md5" and not re.fullmatch(r"[0-9a-fA-F]{32}", value):
        raise ValueError("bad md5")
    if kind == "cve" and not re.fullmatch(r"(?i)CVE-\d{4}-\d{4,}", value):
        raise ValueError("bad cve")
    if not value or len(value) > 2048:
        raise ValueError("bad value")
    return value.upper() if kind == "cve" else value.lower()


def value_hash(kind: str, canon: str) -> str:
    return hashlib.sha256(f"{kind}:{canon}".encode()).hexdigest()


def _protected(kind: str, canon: str) -> bool:
    """A feed error must never make us flag a whole official or major website."""
    if kind == "domain" or (kind == "url" and "/" not in canon and "?" not in canon):
        host = canon.split(":")[0]
        official = [d for b in security_data()["brands"] for d in b["domains"]]
        return host.endswith(".gov.kh") or any(host == d or host == f"www.{d}" for d in official)
    return False


def upsert_many(db: Session, source: ThreatSource, rows: list[dict]) -> int:
    now = utcnow()
    batch: dict[tuple, dict] = {}
    for r in rows:
        try:
            canon = canonical(r["type"], r["value"])
        except (InvalidUrl, ValueError):
            continue
        if _protected(r["type"], canon):
            continue
        ttl = TTL_DAYS.get(r["type"])
        batch[(r["type"], canon)] = {
            "type": r["type"], "value": canon, "value_hash": value_hash(r["type"], canon),
            "confidence": max(0, min(100, int(r.get("confidence", 60)))), "severity": r.get("severity", "medium"),
            "malware": (r.get("malware") or None) and r["malware"][:120],
            "description": (r.get("description") or "")[:2000], "tags": [str(t)[:40] for t in (r.get("tags") or [])][:10],
            "first_seen": r.get("first_seen") or now, "last_seen": now,
            "expires_at": now + timedelta(days=ttl) if ttl else None, "is_public": source.public_display,
            "_ref": (r.get("reference") or None) and r["reference"][:500],
        }
    items = list(batch.values())
    for i in range(0, len(items), 500):
        chunk = items[i:i + 500]
        stmt = insert(ThreatIndicator).values([{k: v for k, v in c.items() if k != "_ref"} for c in chunk])
        # An analyst's "revoked" decision survives later feed syncs.
        stmt = stmt.on_conflict_do_update(
            index_elements=["type", "value_hash"],
            set_={"last_seen": now, "expires_at": stmt.excluded.expires_at,
                  "confidence": func.greatest(ThreatIndicator.confidence, stmt.excluded.confidence),
                  "malware": func.coalesce(ThreatIndicator.malware, stmt.excluded.malware),
                  "is_public": or_(ThreatIndicator.is_public, stmt.excluded.is_public)},
        ).returning(ThreatIndicator.id, ThreatIndicator.value_hash)
        ids = {h: i for i, h in db.execute(stmt)}
        link = insert(indicator_sources).values([
            {"indicator_id": ids[c["value_hash"]], "source_id": source.id, "confidence": c["confidence"],
             "reference": c["_ref"], "last_seen": now} for c in chunk])
        db.execute(link.on_conflict_do_update(index_elements=["indicator_id", "source_id"], set_={"last_seen": now}))
    return len(items)


def _active():
    return (ThreatIndicator.revoked.is_(False),
            or_(ThreatIndicator.expires_at.is_(None), ThreatIndicator.expires_at > utcnow()))


def match_url(db: Session, p: ParsedUrl) -> ThreatIndicator | None:
    hashes = []
    base = f"{p.host}{':' + str(p.port) if p.port and p.port not in (80, 443) else ''}"
    path = p.path.rstrip("/")
    for v in {base, f"{base}{path}", f"{base}{path}?{p.query}" if p.query else base}:
        hashes.append(value_hash("url", v))
    if p.is_ip:
        hashes.append(value_hash("ip", p.host))
    else:
        labels, floor = p.host.split("."), len(p.registrable.split("."))
        for i in range(len(labels) - floor + 1):
            hashes.append(value_hash("domain", ".".join(labels[i:])))
    return db.scalars(select(ThreatIndicator).where(ThreatIndicator.value_hash.in_(hashes), *_active())
                      .order_by(ThreatIndicator.confidence.desc()).limit(1)).first()


def match_hash(db: Session, sha256: str) -> ThreatIndicator | None:
    return db.scalars(select(ThreatIndicator).where(
        ThreatIndicator.value_hash == value_hash("sha256", sha256.lower()), *_active()).limit(1)).first()
