"""Passive URL inspection. Nothing here opens the submitted address."""
import ipaddress
import re
from dataclasses import dataclass, field
from urllib.parse import unquote, urlsplit

import idna
import tldextract

from ..security.redact import defang
from .knowledge import finding, security_data

# Bundled public-suffix snapshot; no network lookups.
_extract = tldextract.TLDExtract(suffix_list_urls=(), include_psl_private_domains=True, cache_dir=None)

_CANDIDATE = re.compile(
    r"(?i)\b(?:h(?:tt|xx)ps?(?::|\[:\])//[^\s<>\"'`]+|"
    r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.|\[\.\]|\(\.\)))+[a-z]{2,24}(?::\d{2,5})?(?:/[^\s<>\"'`]*)?)")
_FILE_TLDS = {"apk", "pdf", "docx", "xlsx", "exe", "jpg", "png", "txt", "php", "html", "js", "py"}


class InvalidUrl(ValueError):
    pass


@dataclass
class ParsedUrl:
    url: str
    scheme: str
    host: str
    port: int | None
    path: str
    query: str
    registrable: str
    suffix: str
    is_ip: bool
    userinfo: bool
    unicode_host: str
    findings: list[dict] = field(default_factory=list)
    official_brand: str | None = None

    @property
    def lookup_url(self) -> str:
        """What we share with reputation services: no credentials, query string or fragment."""
        port = f":{self.port}" if self.port else ""
        host = f"[{self.host}]" if ":" in self.host else self.host
        return f"{self.scheme}://{host}{port}{self.path or '/'}"


def refang(value: str) -> str:
    v = value.strip().strip("<>\"'")
    v = re.sub(r"(?i)^h(?:xx|tt)p(s?)\[?:\]?//", r"http\1://", v)
    return v.replace("[.]", ".").replace("(.)", ".").replace("[dot]", ".").replace("[:]", ":")


def parse_url(value: str) -> ParsedUrl:
    raw = refang(value)
    if not raw or len(raw) > 4096 or re.search(r"[\s\x00-\x1f]", raw):
        raise InvalidUrl("not a valid address")
    if "://" not in raw:
        raw = "http://" + raw
        assumed = True
    else:
        assumed = False
    try:
        parts = urlsplit(raw)
        port = parts.port
    except ValueError as e:
        raise InvalidUrl("not a valid address") from e
    scheme = parts.scheme.lower()
    if scheme not in ("http", "https"):
        raise InvalidUrl("only web addresses can be checked")
    host = (parts.hostname or "").rstrip(".").lower()
    is_ip = False
    try:
        if re.fullmatch(r"0x[0-9a-f]+|\d+", host):  # http://3232235777/ style
            host = str(ipaddress.IPv4Address(int(host, 0)))
        host = str(ipaddress.ip_address(host))
        is_ip = True
    except ValueError:
        try:
            host = idna.encode(unquote(host), uts46=True).decode()
        except (idna.IDNAError, UnicodeError) as e:
            raise InvalidUrl("not a valid domain name") from e
        if "." not in host:
            raise InvalidUrl("not a valid domain name") from None
    try:
        unicode_host = host if is_ip else idna.decode(host)
    except idna.IDNAError:
        unicode_host = host
    ext = _extract(host)
    registrable = host if is_ip else (ext.top_domain_under_public_suffix or host)
    if not is_ip and not ext.suffix:
        raise InvalidUrl("not a valid domain name")
    parsed = ParsedUrl(raw, scheme, host, port, parts.path, parts.query, registrable, ext.suffix, is_ip,
                       "@" in parts.netloc, unicode_host)
    _inspect(parsed, assumed)
    return parsed


def _is_domain(host: str, domain: str) -> bool:
    return host == domain or host.endswith("." + domain)


# Letters often used to imitate Latin ones (Cyrillic, Greek, digits).
_CONFUSABLE = str.maketrans("аеорсухіјѕԁɡοαν013457", "aeopcyxijsdgoavoleast")


def _brand(p: ParsedUrl) -> tuple[str | None, str | None]:
    """Returns (official brand, imitated brand)."""
    brands = security_data()["brands"]
    for b in brands:
        if any(_is_domain(p.host, d) for d in b["domains"]):
            return b["name"], None
    names = {p.unicode_host, p.unicode_host.translate(_CONFUSABLE)}
    for b in brands:
        for name in names:
            if any(k in name for k in b["keywords"]) or \
                    any(t in re.split(r"[.\-_]", name) for t in b["tokens"]):
                return None, b["name"]
    return None, None


def _inspect(p: ParsedUrl, assumed_scheme: bool) -> None:
    d = security_data()
    add = lambda code, ev=None: p.findings.append(finding(code, ev))  # noqa: E731
    p.official_brand, imitated = _brand(p)
    if p.userinfo:
        add("url_userinfo")
    if p.is_ip:
        add("url_ip_host", p.host)
    if p.official_brand and not p.userinfo:
        if p.path.lower().endswith(".apk"):
            add("url_apk_download")
        return
    if imitated:
        add("url_brand_impersonation", imitated)
    if "xn--" in p.host:
        add("url_punycode", p.host)
    if any(_is_domain(p.host, s) for s in d["shorteners"]):
        add("url_shortener", p.host)
    if p.host.rsplit(".", 1)[-1] in d["suspicious_tlds"]:
        add("url_suspicious_tld", "." + p.host.rsplit(".", 1)[-1])
    if p.scheme == "http" and not assumed_scheme:
        add("url_http")
    text = f"{p.host}{p.path}".lower()
    word = next((w for w in d["credential_words"] if w in text), None)
    if word:
        add("url_credential_words", word)
    labels = p.host.split(".")
    if not p.is_ip and (len(labels) - len(p.registrable.split(".")) >= 3 or len(p.host) > 60 or p.host.count("-") >= 4):
        add("url_deep_subdomain")
    if len(re.findall(r"%[0-9a-fA-F]{2}", f"{p.path}{p.query}")) > 12 or "%25" in p.path:
        add("url_heavy_encoding")
    if p.path.lower().endswith((".apk", ".xapk")):
        add("url_apk_download")
    if p.port and p.port not in (80, 443, 8080, 8443):
        add("url_odd_port", str(p.port))


def extract_urls(text: str, limit: int = 5) -> list[ParsedUrl]:
    found: dict[str, ParsedUrl] = {}
    for m in _CANDIDATE.finditer(text):
        if m.start() and text[m.start() - 1] == "@":
            continue  # email address
        value = m.group(0).rstrip(".,;:!?)]}។»”'")
        if "://" not in value and "/" not in value and value.rsplit(".", 1)[-1].lower() in _FILE_TLDS:
            continue
        try:
            p = parse_url(value)
        except InvalidUrl:
            continue
        found.setdefault(p.lookup_url, p)
        if len(found) >= limit:
            break
    return list(found.values())


def describe(p: ParsedUrl) -> dict:
    return {"defanged_url": defang(p.lookup_url), "host": defang("http://" + p.host).split("://")[1],
            "registrable_domain": p.registrable.replace(".", "[.]"), "uses_https": p.scheme == "https",
            "unicode_host": p.unicode_host.replace(".", "[.]") if p.unicode_host != p.host else None,
            "official_brand": p.official_brand}
