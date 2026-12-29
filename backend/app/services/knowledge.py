"""Access to shared/security_data.json, the file also bundled in the mobile app."""
import json
from functools import lru_cache

from ..core.config import get_settings


@lru_cache
def security_data() -> dict:
    return json.loads(get_settings().shared_path("security_data.json").read_text(encoding="utf-8"))


def finding(code: str, evidence: str | None = None, weight: int | None = None, text: dict | None = None) -> dict:
    base = text or security_data()["findings"][code]
    return {"code": code, "weight": base["weight"] if weight is None else weight,
            "title": base["title"], "detail": base["detail"], "evidence": evidence}


def level_for(score: int | None) -> str:
    if score is None:
        return "unknown"
    return "critical" if score >= 75 else "high" if score >= 50 else "suspicious" if score >= 25 else "low"


def combine(weights: list[int]) -> int:
    """Noisy-OR: several weak signs add up, but never past 100. A heuristic, not a probability."""
    remaining = 1.0
    for w in weights:
        remaining *= 1 - min(max(w, 0), 100) / 100
    return round(100 * (1 - remaining))


def outcome(kind: str, score: int | None, confidence: str, category: str, findings: list[dict],
            data: dict, sources: list[dict] | None = None, ai: dict | None = None) -> dict:
    level = level_for(score)
    d = security_data()
    return {
        "kind": kind, "risk_level": level, "risk_score": score, "confidence": confidence, "category": category,
        "summary": d["summaries"][level],
        "findings": sorted(findings, key=lambda f: -f["weight"]),
        "recommendations": d["recommendations"][level],
        "limitations": [d["limitations"]["heuristic"]],
        "data": data, "sources": sources or [],
        "ai": ai or {"used": False, "provider": None, "model": None, "explanation": None},
    }
