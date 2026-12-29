"""Remove personal and financial data before text leaves our servers or is stored as evidence."""
import re

_PATTERNS = [
    (re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+"), "[EMAIL]"),
    (re.compile(r"\b(?:\d[ -]?){13,19}\b"), "[CARD_OR_ACCOUNT]"),
    (re.compile(r"(?:\+?855|\b0)[ -]?\d{2}[ -]?\d{3}[ -]?\d{3,4}\b"), "[PHONE]"),
    (re.compile(r"(?i)\b(password|passcode|pin|otp|code|cvv|លេខកូដ|កូដ|លេខសម្ងាត់|ពាក្យសម្ងាត់)(\s*(?:is|:|=|គឺ)\s*)\S+"), r"\1\2[SECRET]"),
    (re.compile(r"\b\d{9,}\b"), "[NUMBER]"),
    (re.compile(r"\b\d{4,8}\b(?!\s*(?:\$|usd|riel|khr|%|៛))", re.I), "[CODE]"),
]
_URL = re.compile(r"(?i)\b(?:https?|hxxps?)://\S+")
_KH = str.maketrans("០១២៣៤៥៦៧៨៩", "0123456789")


def redact(text: str) -> str:
    """URLs are kept without query strings, because they are the evidence being analyzed."""
    urls: list[str] = []

    def hold(m):
        urls.append(re.split(r"[?#]", m.group(0))[0])
        return f"\x00{chr(0xE000 + len(urls) - 1)}\x00"

    out = _URL.sub(hold, text.translate(_KH))
    for pattern, repl in _PATTERNS:
        out = pattern.sub(repl, out)
    for i, url in enumerate(urls):
        out = out.replace(f"\x00{chr(0xE000 + i)}\x00", url)
    return out


def defang(url: str) -> str:
    out = re.sub(r"(?i)^http", "hxxp", url)
    head, sep, tail = out.partition("://")
    if not sep:
        head, tail = "", out
    host, slash, path = tail.partition("/")
    return f"{head}{sep}{host.replace('.', '[.]')}{slash}{path}"
