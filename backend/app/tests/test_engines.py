"""Pure analysis logic. All examples are synthetic."""
import io
import struct
import zipfile

import pytest

from app.security import netguard
from app.security.redact import defang, redact
from app.services import qr_parser, scam_rules, url_analysis
from app.services.file_inspect import inspect
from app.services.knowledge import combine, level_for


def codes(text):
    return {h["code"] for h in scam_rules.match_rules(text)}


@pytest.mark.parametrize("text,expected", [
    ("Please send me the 6-digit code you just received", "otp_request"),
    ("សូមផ្ញើលេខកូដ OTP មកខ្ញុំ", "otp_request"),
    ("សូម​ផ្ញើ​លេខ​កូដ​មក​ខ្ញុំ", "otp_request"),  # with zero-width spaces
    ("Confirm your password to continue", "credential_request"),
    ("ABA: your account has been suspended", "bank_impersonation"),
    ("គណនីធនាគាររបស់អ្នកត្រូវបានផ្អាក", "bank_impersonation"),
    ("Transfer $500 immediately", "urgent_payment"),
    ("អបអរសាទរ! អ្នកបានឈ្នះទូរសព្ទថ្មី", "fake_prize"),
    ("Hiring! Work from home, $80 per day, no experience", "fake_job"),
    ("ការងារនៅផ្ទះ ចំណូល $50 ក្នុងមួយថ្ងៃ", "fake_job"),
    ("Police notice: pay the fine or face arrest", "fake_government"),
    ("Crypto investment, guaranteed 20% daily profit", "investment_scam"),
    ("វិនិយោគជាមួយយើង ធានាចំណេញ", "investment_scam"),
    ("សូមដំឡើងកម្មវិធីនេះ delivery.apk", "install_app"),
    ("កុំប្រាប់អ្នកណាអំពីរឿងនេះ", "secrecy"),
])
def test_scam_rules_detect(text, expected):
    assert expected in codes(text)


@pytest.mark.parametrize("text", [
    "Your OTP is 123456. Never share this code with anyone.",
    "កុំចែករំលែកលេខកូដ OTP ទៅអ្នកណាឡើយ",
    "Hi, are we still meeting for lunch tomorrow at 12?",
    "ជំរាបសួរ តើថ្ងៃស្អែកអ្នកទំនេរទេ?",
    "ABA Bank opens at 8am on Monday",
])
def test_scam_rules_ignore_normal_messages(text):
    assert codes(text) == set()


def test_score_bands():
    assert [level_for(s) for s in (0, 24, 25, 49, 50, 74, 75, 100, None)] == [
        "low", "low", "suspicious", "suspicious", "high", "high", "critical", "critical", "unknown"]
    assert combine([50, 50]) == 75 and combine([]) == 0


def test_slow_patterns_are_rejected():
    assert scam_rules.validate_patterns([["(a+)+$"]], None)
    assert scam_rules.validate_patterns([["("]], None)
    assert scam_rules.validate_patterns([[".*"]], None)
    assert scam_rules.validate_patterns([["free money"]], None) is None


def url_codes(u):
    return {f["code"] for f in url_analysis.parse_url(u).findings}


@pytest.mark.parametrize("url,code", [
    ("https://ababank-verify.example.top/login", "url_brand_impersonation"),
    ("https://www.ababank.com.secure-login.xyz/", "url_brand_impersonation"),
    ("https://аcleda.com/", "url_brand_impersonation"),  # Cyrillic а
    ("https://www.ababank.com@evil.example.com/", "url_userinfo"),
    ("http://203.0.113.9/", "url_ip_host"),
    ("http://3405803785/", "url_ip_host"),
    ("https://bit.ly/abc", "url_shortener"),
    ("https://files.example.com/app.apk", "url_apk_download"),
    ("hxxps://prize[.]example[.]top/", "url_suspicious_tld"),
])
def test_url_findings(url, code):
    assert code in url_codes(url)


@pytest.mark.parametrize("url", ["https://www.ababank.com/", "https://t.me/somechannel", "https://bakong.nbc.gov.kh/"])
def test_official_sites_are_not_flagged(url):
    p = url_analysis.parse_url(url)
    assert p.official_brand and not p.findings


@pytest.mark.parametrize("bad", ["", "javascript:alert(1)", "file:///etc/passwd", "http://", "http://localhost/", "a b",
                                 "http://[bad", "ftp://example.com"])
def test_invalid_urls(bad):
    with pytest.raises(url_analysis.InvalidUrl):
        url_analysis.parse_url(bad)


def test_extract_urls_skips_email_and_files():
    found = url_analysis.extract_urls("mail me@example.com or see hxxps://bad[.]example[.]top/x, open report.pdf និងចូល evil-site.example.xyz/a។")
    assert [p.host for p in found] == ["bad.example.top", "evil-site.example.xyz"]


def test_lookup_url_drops_secrets():
    p = url_analysis.parse_url("https://user:pw@shop.example.com/a?token=SECRET#x")
    assert p.lookup_url == "https://shop.example.com/a"
    assert defang(p.lookup_url) == "hxxps://shop[.]example[.]com/a"


def tlv(tag, value):
    return f"{tag}{len(value):02d}{value}"


def khqr(name="SOK SHOP", amount="10.00", currency="840", account="sok_shop@bank"):
    body = (tlv("00", "01") + tlv("01", "12") + tlv("29", tlv("00", account)) + tlv("52", "5999") + tlv("53", currency)
            + (tlv("54", amount) if amount else "") + tlv("58", "KH") + tlv("59", name) + tlv("60", "Phnom Penh") + "6304")
    return body + qr_parser.crc16(body)


def test_crc_reference_vector():
    assert qr_parser.crc16("123456789") == "29B1"


def test_khqr_valid():
    r = qr_parser.parse_payment(khqr())
    assert r["format_valid"] and r["checksum_valid"] and r["is_khqr"]
    assert (r["merchant_name"], r["currency"], r["amount"], r["merchant_verified"]) == ("SOK SHOP", "USD", "10.00", False)
    assert qr_parser.parse_payment(khqr(currency="116"))["currency"] == "KHR"


def test_khqr_khmer_name_counts_characters():
    r = qr_parser.parse_payment(khqr(name="ហាងសុខ"))
    assert r["checksum_valid"] and r["merchant_name"] == "ហាងសុខ"


def test_khqr_tampering():
    assert not qr_parser.parse_payment(khqr().replace("10.00", "90.00"))["checksum_valid"]
    assert not qr_parser.parse_payment("000201999")["format_valid"]


@pytest.mark.parametrize("addr,public", [("127.0.0.1", False), ("10.1.2.3", False), ("169.254.169.254", False),
                                         ("::1", False), ("::ffff:10.0.0.1", False), ("100.64.0.1", False), ("0.0.0.0", False),  # noqa: S104
                                         ("fd00::1", False), ("8.8.8.8", True), ("2606:4700::1111", True)])
def test_private_addresses(addr, public):
    assert netguard.is_public_ip(addr) is public


def test_dns_rebinding_blocked(monkeypatch):
    """A public name that resolves to an internal address, or to a mix, is refused at connect time."""
    for ips in (["10.0.0.5"], ["8.8.8.8", "127.0.0.1"]):
        monkeypatch.setattr(netguard.socket, "getaddrinfo", lambda h, p, type=0, ips=ips: [(2, 1, 6, "", (i, p)) for i in ips])
        with netguard.safe_client() as c, pytest.raises(netguard.BlockedAddress):
            c.get("https://rebind.example.com/")


def test_plain_http_blocked():
    with netguard.safe_client() as c, pytest.raises(netguard.BlockedAddress):
        c.get("http://example.com/")


def test_redaction():
    out = redact("I am dara@example.com, 012 345 678, card 4111 1111 1111 1111, OTP: 482913, see https://x.example.top/a?t=99 now")
    for secret in ("dara@", "345 678", "4111", "482913", "t=99"):
        assert secret not in out
    assert "https://x.example.top/a" in out
    assert "៤៨២៩១៣" not in redact("លេខកូដ គឺ ៤៨២៩១៣") and "482913" not in redact("លេខកូដ គឺ ៤៨២៩១៣")


def make_zip(files):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for n, d in files.items():
            z.writestr(n, d)
    return buf.getvalue()


def file_codes(name, data):
    return {c for c, _ in inspect(name, data)["codes"]}


def test_file_inspection():
    apk = make_zip({"AndroidManifest.xml": "android.permission.READ_SMS".encode("utf-16-le"), "classes.dex": b"dex\n035"})
    assert file_codes("invite.apk", apk) >= {"file_apk", "file_apk_permissions"}
    assert "file_type_mismatch" in file_codes("photo.jpg", apk)
    assert "file_double_extension" in file_codes("invoice.pdf.exe", b"MZ" + b"\0" * 64)
    assert "file_pdf_active" in file_codes("a.pdf", b"%PDF-1.7\n/JavaScript (x)")
    assert "file_archive_danger" in file_codes("a.zip", make_zip({"run.vbs": "x"}))
    docx = make_zip({"[Content_Types].xml": "x", "word/document.xml": "x"})
    assert inspect("a.docx", docx)["detected_type"] == "docx" and not file_codes("a.docx", docx)
    assert not file_codes("a.png", b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 1))


def test_archive_bomb_is_not_opened():
    assert "file_archive_bomb" in file_codes("big.zip", make_zip({"zeros.bin": b"\0" * 30_000_000}))
    assert not file_codes("broken.zip", b"PK\x03\x04garbage")
