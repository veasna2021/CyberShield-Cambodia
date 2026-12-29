"""Independent reputation adapters. Each returns a verdict or raises; one failing never stops the others."""
import base64
import logging
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from datetime import UTC, datetime

import httpx
import redis

from ..core.cache import get_redis
from ..core.config import get_settings
from ..security.crypto import keyed_hash
from ..security.netguard import is_public_ip, safe_client

log = logging.getLogger("cybershield")


@dataclass
class Verdict:
    provider: str
    status: str  # malicious | clean | not_listed | info | error | quota
    detail: str = ""
    data: dict | None = None

    def public(self) -> dict:
        return {"name": self.provider, "status": self.status, "detail": self.detail}


def _json(r: httpx.Response) -> dict:
    r.raise_for_status()
    return r.json()


def _vt(c: httpx.Client, path: str) -> Verdict:
    """Lookup only: a URL or file unknown to VirusTotal is not submitted."""
    r = c.get(f"https://www.virustotal.com/api/v3/{path}", headers={"x-apikey": get_settings().virustotal_api_key})
    if r.status_code == 404:
        return Verdict("VirusTotal", "not_listed")
    stats = _json(r)["data"]["attributes"]["last_analysis_stats"]
    bad = stats.get("malicious", 0)
    detail = f"{bad} of {sum(stats.values())} engines"
    return Verdict("VirusTotal", "malicious" if bad >= 3 else "info" if bad else "clean", detail)


def vt_url(c, url, host, is_ip):
    return _vt(c, "urls/" + base64.urlsafe_b64encode(url.encode()).decode().rstrip("="))


def safe_browsing(c, url, host, is_ip):
    s = get_settings()
    body = {"client": {"clientId": "cybershield-kh", "clientVersion": s.app_version},
            "threatInfo": {"threatTypes": ["MALWARE", "SOCIAL_ENGINEERING", "UNWANTED_SOFTWARE"],
                           "platformTypes": ["ANY_PLATFORM"], "threatEntryTypes": ["URL"],
                           "threatEntries": [{"url": url}]}}
    data = _json(c.post("https://safebrowsing.googleapis.com/v4/threatMatches:find", json=body,
                        headers={"x-goog-api-key": s.safe_browsing_api_key}))
    hits = data.get("matches", [])
    return Verdict("Google Safe Browsing", "malicious" if hits else "not_listed",
                   hits[0]["threatType"].lower() if hits else "")


def urlhaus(c, url, host, is_ip):
    data = _json(c.post("https://urlhaus-api.abuse.ch/v1/url/", data={"url": url},
                        headers={"Auth-Key": get_settings().abusech_auth_key}))
    listed = data.get("query_status") == "ok"
    return Verdict("URLhaus", "malicious" if listed else "not_listed", data.get("threat") or "" if listed else "")


def threatfox(c, url, host, is_ip):
    data = _json(c.post("https://threatfox-api.abuse.ch/api/v1/", json={"query": "search_ioc", "search_term": host},
                        headers={"Auth-Key": get_settings().abusech_auth_key}))
    rows = data.get("data") if data.get("query_status") == "ok" else None
    return Verdict("ThreatFox", "malicious" if rows else "not_listed",
                   (rows[0].get("malware_printable") or "") if rows else "")


def phishtank(c, url, host, is_ip):
    form = {"url": url, "format": "json"}
    if get_settings().phishtank_app_key:
        form["app_key"] = get_settings().phishtank_app_key
    res = _json(c.post("https://checkurl.phishtank.com/checkurl/", data=form)).get("results", {})
    return Verdict("PhishTank", "malicious" if res.get("in_database") and res.get("valid") else "not_listed")


def abuseipdb(c, url, host, is_ip):
    if not is_ip or not is_public_ip(host):
        return None
    d = _json(c.get("https://api.abuseipdb.com/api/v2/check", params={"ipAddress": host, "maxAgeInDays": 90},
                    headers={"Key": get_settings().abuseipdb_api_key, "Accept": "application/json"}))["data"]
    score = d["abuseConfidenceScore"]
    return Verdict("AbuseIPDB", "malicious" if score >= 75 else "info", f"{score}%")


def rdap_domain(c, registrable: str) -> Verdict:
    r = c.get(f"https://rdap.org/domain/{registrable}", headers={"Accept": "application/rdap+json"})
    if r.status_code == 404:
        return Verdict("RDAP", "not_listed", "No public registration data")
    data = _json(r)
    created = next((e.get("eventDate") for e in data.get("events", []) if e.get("eventAction") == "registration"), None)
    if not created:
        return Verdict("RDAP", "info", "Registration date not published")
    when = datetime.fromisoformat(created.replace("Z", "+00:00"))
    when = when if when.tzinfo else when.replace(tzinfo=UTC)
    age = (datetime.now(UTC) - when).days
    return Verdict("RDAP", "info", f"Registered {when.date()}", {"registered_on": str(when.date()), "age_days": age})


def _quota_ok(name: str) -> bool:
    key = f"quota:{name}:{time.strftime('%Y%m%d')}"
    try:
        r = get_redis()
        used = r.incr(key)
        r.expire(key, 172800)
        return used <= get_settings().reputation_daily_quota
    except redis.RedisError:
        return False  # protects third-party quotas when we cannot count


def _run(name: str, fn, args: tuple) -> Verdict | None:
    cache_key = f"rep:{name}:{keyed_hash(repr(args))}"
    try:
        cached = get_redis().hgetall(cache_key)
        if cached:
            data = {"registered_on": cached["on"], "age_days": int(cached["age"])} if cached.get("on") else None
            return Verdict(cached["provider"], cached["status"], cached["detail"], data)
    except redis.RedisError:
        pass
    if not _quota_ok(name):
        return Verdict(name, "quota")
    try:
        with safe_client(6.0) as client:
            v = fn(client, *args)
    except Exception as e:  # provider outage, bad payload, DNS failure
        log.warning("reputation provider %s failed: %s", name, type(e).__name__)
        return Verdict(name, "error")
    if v is not None:
        try:
            row = {"provider": v.provider, "status": v.status, "detail": v.detail}
            if v.data:
                row |= {"on": v.data["registered_on"], "age": v.data["age_days"]}
            get_redis().hset(cache_key, mapping=row)
            get_redis().expire(cache_key, 6 * 3600)
        except redis.RedisError:
            pass
    return v


def _parallel(jobs: list[tuple]) -> list[Verdict]:
    if not jobs:
        return []
    with ThreadPoolExecutor(max_workers=len(jobs)) as pool:
        return [v for v in pool.map(lambda j: _run(*j), jobs) if v is not None]


def url_providers() -> list[tuple[str, object]]:
    s = get_settings()
    table = [("VirusTotal", vt_url, s.virustotal_api_key), ("Google Safe Browsing", safe_browsing, s.safe_browsing_api_key),
             ("URLhaus", urlhaus, s.abusech_auth_key), ("ThreatFox", threatfox, s.abusech_auth_key),
             ("PhishTank", phishtank, s.phishtank_enabled), ("AbuseIPDB", abuseipdb, s.abuseipdb_api_key)]
    return [(n, f) for n, f, on in table if on]


def check_url(url: str, host: str, registrable: str, is_ip: bool) -> list[Verdict]:
    if is_ip and not is_public_ip(host):
        return []
    jobs = [(n, f, (url, host, is_ip)) for n, f in url_providers()]
    if get_settings().rdap_enabled and not is_ip:
        jobs.append(("RDAP", rdap_domain, (registrable,)))
    return _parallel(jobs)


def _vt_hash(c, sha256):
    return _vt(c, f"files/{sha256}")


def _urlhaus_hash(c, sha256):
    data = _json(c.post("https://urlhaus-api.abuse.ch/v1/payload/", data={"sha256_hash": sha256},
                        headers={"Auth-Key": get_settings().abusech_auth_key}))
    listed = data.get("query_status") == "ok"
    return Verdict("URLhaus", "malicious" if listed else "not_listed", data.get("signature") or "" if listed else "")


def check_hash(sha256: str) -> list[Verdict]:
    s = get_settings()
    jobs = []
    if s.virustotal_api_key:
        jobs.append(("VirusTotal files", _vt_hash, (sha256,)))
    if s.abusech_auth_key:
        jobs.append(("URLhaus files", _urlhaus_hash, (sha256,)))
    return _parallel(jobs)
