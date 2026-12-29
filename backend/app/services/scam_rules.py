"""Deterministic Khmer and English scam rules."""
import logging
import unicodedata
from functools import lru_cache

import regex

from ..security.redact import redact
from .knowledge import combine, finding, security_data

log = logging.getLogger("cybershield")
TIMEOUT = 0.25
_INVISIBLE = regex.compile(r"[\u200b\u200c\u200d\u2060\ufeff\u00ad]")


def normalize(text: str) -> str:
    """Remove zero-width characters: Khmer uses them for line breaks and scammers use them to hide words."""
    return regex.sub(r"[ \t\u00a0]+", " ", _INVISIBLE.sub("", unicodedata.normalize("NFKC", text)))


@lru_cache(maxsize=512)
def _compile(pattern: str):
    return regex.compile(pattern, regex.IGNORECASE)


def validate_patterns(groups: list[list[str]], negation: str | None) -> str | None:
    if not groups or any(not g for g in groups):
        return "Each group needs at least one pattern"
    for p in [p for g in groups for p in g] + ([negation] if negation else []):
        if len(p) > 1000:
            return "Pattern is too long"
        try:
            compiled = regex.compile(p, regex.IGNORECASE)
            if compiled.search(""):
                return f"Pattern matches empty text: {p[:60]}"
            for probe in ("a" * 4000 + "!", "0 " * 2000, "ក" * 4000):
                compiled.search(probe, timeout=TIMEOUT)
        except regex.error as e:
            return f"Invalid pattern: {e}"
        except TimeoutError:
            return f"Pattern is too slow: {p[:60]}"
    return None


def match_rules(text: str, rules: list[dict] | None = None) -> list[dict]:
    text = normalize(text)
    hits = []
    for rule in security_data()["rules"] if rules is None else rules:
        try:
            subject = text
            if rule.get("negation"):
                subject = _compile(rule["negation"]).sub(" ", text, timeout=TIMEOUT)
            evidence = []
            for group in rule["groups"]:
                m = next((m for p in group if (m := _compile(p).search(subject, timeout=TIMEOUT))), None)
                if m is None:
                    break
                evidence.append(m.group(0).strip())
            else:
                hits.append({**finding(rule["code"], redact(" … ".join(evidence))[:160], rule["weight"], rule),
                             "category": rule["category"]})
        except (TimeoutError, regex.error) as e:
            log.warning("detection rule %s skipped: %s", rule["code"], type(e).__name__)
    return hits


def rule_score(hits: list[dict]) -> int:
    return combine([h["weight"] for h in hits])


def main_category(hits: list[dict]) -> str:
    return max(hits, key=lambda h: h["weight"])["category"] if hits else "none"
