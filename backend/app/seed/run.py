"""Idempotent seed: adds what is missing and never overwrites administrators' edits."""
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import (
    Achievement,
    AIProvider,
    Course,
    DetectionRule,
    EmergencyContact,
    KnowledgeDocument,
    Lesson,
    Permission,
    Quiz,
    QuizQuestion,
    Role,
    ThreatSource,
)
from ..security.permissions import ALL, ROLES
from ..services.knowledge import security_data
from .content import ACHIEVEMENTS, CONTACTS, COURSES, GUIDES, SOURCES, VERIFIED_ON


def run(db: Session) -> None:
    perms = {p.code: p for p in db.scalars(select(Permission))}
    for code in ALL:
        if code not in perms:
            perms[code] = Permission(code=code)
            db.add(perms[code])
    roles = {r.name: r for r in db.scalars(select(Role))}
    for name, (description, codes) in ROLES.items():
        role = roles.get(name) or Role(name=name)
        role.description, role.permissions = description, [perms[c] for c in codes]
        db.add(role)

    have = set(db.scalars(select(DetectionRule.code)))
    db.add_all(DetectionRule(**{k: r.get(k) for k in ("code", "category", "weight", "groups", "negation", "title", "detail")})
               for r in security_data()["rules"] if r["code"] not in have)

    have = set(db.scalars(select(Course.slug)))
    for i, c in enumerate(COURSES):
        if c["slug"] not in have:
            db.add(Course(position=i + 1, **{k: c[k] for k in ("slug", "title_en", "title_km", "summary_en", "summary_km")},
                          lessons=[Lesson(position=n + 1, **x) for n, x in enumerate(c["lessons"])],
                          quiz=Quiz(questions=[QuizQuestion(position=n + 1, **q) for n, q in enumerate(c["questions"])])))

    have = set(db.scalars(select(KnowledgeDocument.slug)))
    db.add_all(KnowledgeDocument(position=i + 1, **g) for i, g in enumerate(GUIDES) if g["slug"] not in have)

    have = set(db.scalars(select(EmergencyContact.name_en)))
    for c in CONTACTS:
        if c["name_en"] not in have:
            verified = c.get("verified")
            db.add(EmergencyContact(**{k: v for k, v in c.items() if k != "verified"},
                                    verified_at=datetime.fromisoformat(VERIFIED_ON + "T00:00:00+07:00") if verified else None))

    have = set(db.scalars(select(Achievement.code)))
    db.add_all(Achievement(code=a, title_en=b, title_km=c, metric=d, threshold=e)
               for a, b, c, d, e in ACHIEVEMENTS if a not in have)

    have = set(db.scalars(select(ThreatSource.slug)))
    db.add_all(ThreatSource(slug=a, name=b, homepage=c, license_note=d, enabled=e, public_display=f, interval_minutes=g)
               for a, b, c, d, e, f, g in SOURCES if a not in have)

    have = set(db.scalars(select(AIProvider.slug)))
    db.add_all(AIProvider(slug=s, priority=(i + 1) * 10) for i, s in enumerate(("anthropic", "gemini", "openai", "groq", "ollama"))
               if s not in have)
