"""Threat feed adapters. Each yields plain rows; normalization and deduplication happen in the repository."""
import json
from datetime import UTC, datetime, timedelta

import httpx

from ..core.config import get_settings
from ..security.netguard import safe_client

MAX_BYTES = 60 * 1024 * 1024


class FeedError(Exception):
    pass


def _fetch(method: str, url: str, client: httpx.Client | None = None, **kw) -> bytes:
    with client or safe_client(60) as c, c.stream(method, url, **kw) as r:
        if r.status_code != 200:
            raise FeedError(f"HTTP {r.status_code}")
        out = bytearray()
        for chunk in r.iter_bytes():
            out += chunk
            if len(out) > MAX_BYTES:
                raise FeedError("feed too large")
        return bytes(out)


def _when(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        d = datetime.fromisoformat(value.replace(" UTC", "").replace("Z", "+00:00"))
        return d if d.tzinfo else d.replace(tzinfo=UTC)
    except ValueError:
        return None


def parse_kev(raw: bytes) -> list[dict]:
    return [{"type": "cve", "value": v["cveID"], "confidence": 95, "severity": "high",
             "description": f"{v['vulnerabilityName']}. {v['shortDescription']}", "tags": [v["vendorProject"], v["product"]],
             "reference": f"https://nvd.nist.gov/vuln/detail/{v['cveID']}", "first_seen": _when(v.get("dateAdded"))}
            for v in json.loads(raw)["vulnerabilities"]]


def cisa_kev():
    return parse_kev(_fetch("GET", "https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json"))


def parse_nvd(raw: bytes) -> list[dict]:
    rows = []
    for item in json.loads(raw)["vulnerabilities"]:
        cve = item["cve"]
        text = next((d["value"] for d in cve["descriptions"] if d["lang"] == "en"), "")
        rows.append({"type": "cve", "value": cve["id"], "confidence": 80, "severity": "critical", "description": text,
                     "reference": f"https://nvd.nist.gov/vuln/detail/{cve['id']}", "first_seen": _when(cve.get("published"))})
    return rows


def nvd():
    now = datetime.now(UTC)
    s = get_settings()
    params = {"resultsPerPage": 500, "cvssV3Severity": "CRITICAL", "noRejected": "",
              "pubStartDate": (now - timedelta(days=7)).strftime("%Y-%m-%dT%H:%M:%S.000Z"),
              "pubEndDate": now.strftime("%Y-%m-%dT%H:%M:%S.000Z")}
    return parse_nvd(_fetch("GET", "https://services.nvd.nist.gov/rest/json/cves/2.0", params=params,
                            headers={"apiKey": s.nvd_api_key} if s.nvd_api_key else {}))


def parse_openphish(raw: bytes) -> list[dict]:
    return [{"type": "url", "value": line.strip(), "confidence": 85, "severity": "high", "tags": ["phishing"],
             "reference": "https://openphish.com/"} for line in raw.decode("utf-8", "replace").splitlines() if line.strip()]


def openphish():
    return parse_openphish(_fetch("GET", "https://raw.githubusercontent.com/openphish/public_feed/refs/heads/main/feed.txt"))


def parse_urlhaus(raw: bytes) -> list[dict]:
    return [{"type": "url", "value": u["url"], "confidence": 90 if u.get("url_status") == "online" else 70,
             "severity": "high", "malware": u.get("threat"), "tags": u.get("tags") or [],
             "reference": u.get("urlhaus_reference"), "first_seen": _when(u.get("date_added") or u.get("dateadded"))}
            for u in json.loads(raw).get("urls", [])]


def _abusech_key() -> dict:
    key = get_settings().abusech_auth_key
    if not key:
        raise FeedError("ABUSECH_AUTH_KEY is not configured")
    return {"Auth-Key": key}


def urlhaus():
    return parse_urlhaus(_fetch("GET", "https://urlhaus-api.abuse.ch/v1/urls/recent/", headers=_abusech_key()))


def parse_threatfox(raw: bytes) -> list[dict]:
    types = {"url": "url", "domain": "domain", "ip:port": "ip", "sha256_hash": "sha256", "md5_hash": "md5"}
    rows = []
    data = json.loads(raw).get("data")
    for i in data if isinstance(data, list) else []:
        kind = types.get(i.get("ioc_type"))
        if kind:
            value = i["ioc"].rsplit(":", 1)[0] if kind == "ip" else i["ioc"]
            rows.append({"type": kind, "value": value, "confidence": i.get("confidence_level", 50), "severity": "high",
                         "malware": i.get("malware_printable"), "tags": i.get("tags") or [],
                         "reference": i.get("reference"), "first_seen": _when(i.get("first_seen"))})
    return rows


def threatfox():
    return parse_threatfox(_fetch("POST", "https://threatfox-api.abuse.ch/api/v1/", headers=_abusech_key(),
                                  json={"query": "get_iocs", "days": 1}))


def abuseipdb():
    key = get_settings().abuseipdb_api_key
    if not key:
        raise FeedError("ABUSEIPDB_API_KEY is not configured")
    raw = _fetch("GET", "https://api.abuseipdb.com/api/v2/blacklist", params={"confidenceMinimum": 100, "limit": 10000},
                 headers={"Key": key, "Accept": "application/json"})
    return [{"type": "ip", "value": d["ipAddress"], "confidence": d["abuseConfidenceScore"], "severity": "medium"}
            for d in json.loads(raw)["data"]]


def otx():
    key = get_settings().otx_api_key
    if not key:
        raise FeedError("OTX_API_KEY is not configured")
    raw = _fetch("GET", "https://otx.alienvault.com/api/v1/pulses/subscribed", params={"limit": 20},
                 headers={"X-OTX-API-KEY": key})
    types = {"domain": "domain", "hostname": "domain", "URL": "url", "IPv4": "ip", "FileHash-SHA256": "sha256",
             "FileHash-MD5": "md5", "CVE": "cve"}
    return [{"type": types[i["type"]], "value": i["indicator"], "confidence": 50, "severity": "medium",
             "description": p.get("name", ""), "tags": p.get("tags") or [],
             "reference": f"https://otx.alienvault.com/pulse/{p['id']}"}
            for p in json.loads(raw).get("results", []) for i in p.get("indicators", []) if i["type"] in types]


def misp():
    s = get_settings()
    if not (s.misp_url and s.misp_api_key):
        raise FeedError("MISP_URL and MISP_API_KEY are not configured")
    # The operator configures this address, so a private MISP server is allowed.
    raw = _fetch("POST", s.misp_url.rstrip("/") + "/attributes/restSearch", client=httpx.Client(timeout=60, trust_env=False),
                 headers={"Authorization": s.misp_api_key, "Accept": "application/json"},
                 json={"returnFormat": "json", "to_ids": True, "last": "7d", "limit": 5000})
    types = {"domain": "domain", "hostname": "domain", "url": "url", "ip-dst": "ip", "ip-src": "ip",
             "sha256": "sha256", "md5": "md5", "vulnerability": "cve"}
    return [{"type": types[a["type"]], "value": a["value"], "confidence": 70, "severity": "medium",
             "description": a.get("comment", "")}
            for a in json.loads(raw)["response"]["Attribute"] if a["type"] in types]


FEEDS = {"cisa_kev": cisa_kev, "nvd": nvd, "openphish": openphish, "urlhaus": urlhaus, "threatfox": threatfox,
         "abuseipdb": abuseipdb, "otx": otx, "misp": misp}
