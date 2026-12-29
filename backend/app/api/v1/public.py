"""Threats, alerts, academy, assistant, notifications, devices and emergency help."""
import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Request
from sqlalchemy import func, or_, select, update
from sqlalchemy.dialects.postgresql import insert

from ...core.errors import not_found
from ...integrations.ai.base import ChatTurn
from ...models import (
    Achievement,
    Certificate,
    Course,
    Device,
    EmergencyContact,
    KnowledgeDocument,
    Lesson,
    Notification,
    NotificationPreference,
    SecurityAdvisory,
    ThreatIndicator,
    UserAchievement,
    UserProgress,
)
from ...models.mixins import utcnow
from ...schemas import ChatIn, DeviceIn, PreferenceIn, QuizSubmitIn
from ...security.ratelimit import client_ip, hit, limit
from ...security.redact import defang
from ...seed.content import TIPS
from ...services import academy, assistant
from ..deps import CurrentUser, Db, MaybeUser, Paging, ok

router = APIRouter()


def threat_view(t: ThreatIndicator) -> dict:
    return {"id": str(t.id), "type": t.type, "value": defang(t.value) if t.type in ("url", "domain", "ip") else t.value,
            "severity": t.severity, "confidence": t.confidence, "malware": t.malware, "description": t.description[:600],
            "tags": t.tags, "sources": [s.name for s in t.sources if s.public_display],
            "first_seen": t.first_seen.isoformat(), "last_seen": t.last_seen.isoformat()}


@router.get("/threats", tags=["threats"], dependencies=[Depends(limit("threats", 60))])
def threats(db: Db, page: Paging, type: str | None = None, severity: str | None = None, q: str | None = None):
    """Public view: only indicators marked public, active, and always defanged."""
    stmt = select(ThreatIndicator).where(
        ThreatIndicator.is_public, ThreatIndicator.revoked.is_(False),
        or_(ThreatIndicator.expires_at.is_(None), ThreatIndicator.expires_at > utcnow()))
    if type:
        stmt = stmt.where(ThreatIndicator.type == type)
    if severity:
        stmt = stmt.where(ThreatIndicator.severity == severity)
    if q:
        like = "%" + q[:80].replace("[.]", ".").replace("\\", "\\\\").replace("%", r"\%").replace("_", r"\_") + "%"
        stmt = stmt.where(or_(ThreatIndicator.value.ilike(like), ThreatIndicator.description.ilike(like)))
    return page.run(db, stmt.order_by(ThreatIndicator.first_seen.desc(), ThreatIndicator.id), threat_view)


def alert_view(a: SecurityAdvisory) -> dict:
    return {"id": str(a.id), "category": a.category, "severity": a.severity, "verification": a.verification,
            "title": {"en": a.title_en, "km": a.title_km}, "summary": {"en": a.summary_en, "km": a.summary_km},
            "source_name": a.source_name, "source_url": a.source_url,
            "published_at": a.published_at.isoformat() if a.published_at else None}


def _published():
    return select(SecurityAdvisory).where(SecurityAdvisory.status == "published", SecurityAdvisory.organization_id.is_(None))


@router.get("/alerts", tags=["alerts"])
def alerts(db: Db, page: Paging, category: str | None = None, severity: str | None = None):
    stmt = _published().order_by(SecurityAdvisory.published_at.desc())
    if category:
        stmt = stmt.where(SecurityAdvisory.category == category)
    if severity:
        stmt = stmt.where(SecurityAdvisory.severity == severity)
    return page.run(db, stmt, alert_view)


@router.get("/alerts/{alert_id}", tags=["alerts"])
def alert(alert_id: uuid.UUID, db: Db):
    row = db.scalars(_published().where(SecurityAdvisory.id == alert_id)).first()
    if row is None:
        raise not_found("Alert")
    return ok(alert_view(row))


@router.get("/notifications", tags=["notifications"])
def notifications(db: Db, user: CurrentUser, page: Paging):
    out = page.run(db, select(Notification).where(Notification.user_id == user.id).order_by(Notification.created_at.desc()),
                   lambda n: {"id": str(n.id), "kind": n.kind, "title": {"en": n.title_en, "km": n.title_km},
                              "advisory_id": str(n.advisory_id) if n.advisory_id else None,
                              "read": n.read_at is not None, "created_at": n.created_at.isoformat()})
    out["meta"]["unread"] = db.scalar(select(func.count()).select_from(Notification)
                                      .where(Notification.user_id == user.id, Notification.read_at.is_(None)))
    return out


@router.post("/notifications/read", tags=["notifications"])
def mark_read(db: Db, user: CurrentUser, id: uuid.UUID | None = None):
    stmt = update(Notification).where(Notification.user_id == user.id, Notification.read_at.is_(None))
    if id:
        stmt = stmt.where(Notification.id == id)
    n = db.execute(stmt.values(read_at=utcnow())).rowcount
    db.commit()
    return ok({"updated": n})


@router.get("/notifications/preferences", tags=["notifications"])
def get_preferences(db: Db, user: CurrentUser):
    p = db.scalars(select(NotificationPreference).where(NotificationPreference.user_id == user.id)).first()
    return ok({"push_enabled": p.push_enabled, "min_severity": p.min_severity, "muted_categories": p.muted_categories}
              if p else PreferenceIn().model_dump())


@router.put("/notifications/preferences", tags=["notifications"])
def set_preferences(body: PreferenceIn, db: Db, user: CurrentUser):
    stmt = insert(NotificationPreference).values(id=uuid.uuid4(), user_id=user.id, **body.model_dump())
    db.execute(stmt.on_conflict_do_update(index_elements=["user_id"], set_=body.model_dump()))
    db.commit()
    return ok(body.model_dump())


@router.post("/devices/register", tags=["notifications"], dependencies=[Depends(limit("device", 10))])
def register_device(body: DeviceIn, db: Db, user: MaybeUser):
    values = body.model_dump() | {"user_id": user.id if user else None}
    db.execute(insert(Device).values(id=uuid.uuid4(), **values)
               .on_conflict_do_update(index_elements=["push_token"], set_=values))
    db.commit()
    return ok({"status": "registered"})


def course_card(c: Course, done: int = 0) -> dict:
    return {"id": str(c.id), "slug": c.slug, "title": {"en": c.title_en, "km": c.title_km},
            "summary": {"en": c.summary_en, "km": c.summary_km}, "lesson_count": len(c.lessons), "completed_lessons": done}


@router.get("/courses", tags=["academy"])
def courses(db: Db, user: MaybeUser):
    done = academy.course_progress(db, user) if user else {}
    rows = db.scalars(select(Course).where(Course.published).order_by(Course.position)).all()
    return ok([course_card(c, done.get(c.id, 0)) for c in rows])


@router.get("/courses/{course_id}", tags=["academy"])
def course(course_id: uuid.UUID, db: Db, user: MaybeUser):
    c = db.get(Course, course_id)
    if c is None or not c.published:
        raise not_found("Course")
    done = set(db.scalars(select(UserProgress.lesson_id).where(UserProgress.user_id == user.id))) if user else set()
    # Correct answers are returned only after submission.
    quiz = c.quiz and {"id": str(c.quiz.id), "pass_score": c.quiz.pass_score, "questions": [
        {"id": str(q.id), "kind": q.kind, "prompt": {"en": q.prompt_en, "km": q.prompt_km}, "choices": q.choices}
        for q in c.quiz.questions]}
    return ok(course_card(c, sum(x.id in done for x in c.lessons)) | {
        "lessons": [{"id": str(x.id), "title": {"en": x.title_en, "km": x.title_km}, "body": {"en": x.body_en, "km": x.body_km},
                     "video_url": x.video_url, "completed": x.id in done} for x in c.lessons], "quiz": quiz})


@router.post("/lessons/{lesson_id}/complete", tags=["academy"])
def complete_lesson(lesson_id: uuid.UUID, db: Db, user: CurrentUser):
    return ok(academy.complete_lesson(db, user, lesson_id))


@router.post("/quizzes/submit", tags=["academy"], dependencies=[Depends(limit("quiz", 20))])
def submit_quiz(body: QuizSubmitIn, db: Db, user: MaybeUser):
    return ok(academy.submit_quiz(db, user, body.quiz_id, body.answers))


@router.get("/academy/me", tags=["academy"])
def my_progress(db: Db, user: CurrentUser):
    owned = dict(
        db.execute(
            select(UserAchievement.achievement_id, UserAchievement.created_at)
            .where(UserAchievement.user_id == user.id)
        ).all()
    )
    certs = db.execute(select(Certificate, Course).join(Course, Course.id == Certificate.course_id)
                       .where(Certificate.user_id == user.id)).all()
    return ok({"xp": user.xp, "level": user.xp // 100 + 1,
               "lessons_completed": db.scalar(select(func.count()).select_from(UserProgress).where(UserProgress.user_id == user.id)),
               "lessons_total": db.scalar(select(func.count()).select_from(Lesson)),
               "achievements": [{"code": a.code, "title": {"en": a.title_en, "km": a.title_km}, "earned": a.id in owned}
                                for a in db.scalars(select(Achievement).order_by(Achievement.metric, Achievement.threshold))],
               "certificates": [{"serial": c.serial, "course": {"en": k.title_en, "km": k.title_km},
                                 "holder_name": c.holder_name, "issued_at": c.created_at.isoformat()} for c, k in certs]})


@router.get("/certificates/{serial}", tags=["academy"], dependencies=[Depends(limit("cert", 20))])
def verify_certificate(serial: str, db: Db):
    row = db.execute(select(Certificate, Course).join(Course, Course.id == Certificate.course_id)
                     .where(Certificate.serial == serial.upper())).first()
    if row is None:
        raise not_found("Certificate")
    return ok({"valid": True, "serial": row[0].serial, "issued_at": row[0].created_at.isoformat(),
               "course": {"en": row[1].title_en, "km": row[1].title_km}})


@router.get("/tips/today", tags=["academy"])
def tip():
    return ok(TIPS[datetime.now(UTC).timetuple().tm_yday % len(TIPS)])


@router.post("/assistant/chat", tags=["assistant"], dependencies=[Depends(limit("chat", 12))])
def chat(body: ChatIn, request: Request, db: Db, user: MaybeUser):
    """Conversations are not stored on the server."""
    hit("chat-hour", str(user.id) if user else client_ip(request), 100 if user else 30, 3600)
    turns = [ChatTurn(role=m.role, content=m.content) for m in body.messages]
    return ok(assistant.answer(db, turns, body.locale, body.allow_external_ai))


@router.get("/emergency/contacts", tags=["emergency"])
def contacts(db: Db):
    """Only entries that a person verified against an official source."""
    rows = db.scalars(select(EmergencyContact).where(EmergencyContact.verified_at.is_not(None),
                                                     EmergencyContact.source_url.is_not(None))
                      .order_by(EmergencyContact.position)).all()
    return ok([{"id": str(c.id), "kind": c.kind, "name": {"en": c.name_en, "km": c.name_km}, "phones": c.phones,
                "email": c.email, "website": c.website, "source_url": c.source_url,
                "verified_at": c.verified_at.isoformat()} for c in rows])


@router.get("/emergency/guides", tags=["emergency"])
def guides(db: Db):
    rows = db.scalars(select(KnowledgeDocument).where(KnowledgeDocument.is_emergency).order_by(KnowledgeDocument.position))
    return ok([{"slug": g.slug, "title": {"en": g.title_en, "km": g.title_km}, "steps": {
        "en": g.body_en.split("\n"), "km": g.body_km.split("\n")}, "source_name": g.source_name} for g in rows])


