import secrets
import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core.errors import ApiError, not_found
from ..models import Achievement, Certificate, Course, Lesson, Quiz, QuizAttempt, User, UserAchievement, UserProgress

LESSON_XP, QUIZ_XP = 10, 50


def course_progress(db: Session, user: User) -> dict[uuid.UUID, int]:
    return dict(db.execute(select(Lesson.course_id, func.count()).join(UserProgress, UserProgress.lesson_id == Lesson.id)
                           .where(UserProgress.user_id == user.id).group_by(Lesson.course_id)).all())


def _award(db: Session, user: User) -> list[dict]:
    metrics = {
        "lessons": db.scalar(select(func.count()).select_from(UserProgress).where(UserProgress.user_id == user.id)),
        "courses": db.scalar(select(func.count()).select_from(Certificate).where(Certificate.user_id == user.id)),
        "xp": user.xp,
    }
    owned = set(db.scalars(select(UserAchievement.achievement_id).where(UserAchievement.user_id == user.id)))
    new = [a for a in db.scalars(select(Achievement)) if a.id not in owned and metrics[a.metric] >= a.threshold]
    db.add_all(UserAchievement(user_id=user.id, achievement_id=a.id) for a in new)
    return [{"code": a.code, "title_en": a.title_en, "title_km": a.title_km} for a in new]


def _lock(db: Session, user: User) -> User:
    """Serialize XP changes per user so repeated taps cannot award twice."""
    return db.scalars(select(User).where(User.id == user.id).with_for_update().execution_options(populate_existing=True)).one()


def _maybe_certify(db: Session, user: User, course: Course) -> Certificate | None:
    cert = db.scalars(select(Certificate).where(Certificate.user_id == user.id, Certificate.course_id == course.id)).first()
    if cert:
        return cert
    done = course_progress(db, user).get(course.id, 0)
    passed = course.quiz is None or db.scalar(select(func.count()).select_from(QuizAttempt).where(
        QuizAttempt.user_id == user.id, QuizAttempt.quiz_id == course.quiz.id, QuizAttempt.passed))
    if done < len(course.lessons) or not passed:
        return None
    cert = Certificate(serial=f"CSK-{secrets.token_hex(6).upper()}", user_id=user.id, course_id=course.id,
                       holder_name=user.display_name or "CyberShield learner")
    db.add(cert)
    db.flush()
    return cert


def complete_lesson(db: Session, user: User, lesson_id: uuid.UUID) -> dict:
    lesson = db.get(Lesson, lesson_id)
    course = db.get(Course, lesson.course_id) if lesson else None
    if course is None or not course.published:
        raise not_found("Lesson")
    user = _lock(db, user)
    if not db.scalar(select(UserProgress.id).where(UserProgress.user_id == user.id, UserProgress.lesson_id == lesson.id)):
        db.add(UserProgress(user_id=user.id, lesson_id=lesson.id))
        user.xp += LESSON_XP
        db.flush()
    cert = _maybe_certify(db, user, course)
    badges = _award(db, user)
    db.commit()
    return {"xp": user.xp, "new_achievements": badges, "certificate": cert.serial if cert else None}


def grade(quiz: Quiz, answers: dict[str, int]) -> tuple[int, list[dict]]:
    review, right = [], 0
    for q in quiz.questions:
        given = answers.get(str(q.id))
        ok = given == q.correct_index
        right += ok
        review.append({"question_id": str(q.id), "correct": ok, "correct_index": q.correct_index,
                       "explanation": {"en": q.explanation_en, "km": q.explanation_km}})
    return round(100 * right / len(quiz.questions)) if quiz.questions else 0, review


def submit_quiz(db: Session, user: User | None, quiz_id: uuid.UUID, answers: dict[str, int]) -> dict:
    quiz = db.get(Quiz, quiz_id)
    course = db.get(Course, quiz.course_id) if quiz else None
    if course is None or not course.published:
        raise not_found("Quiz")
    if set(answers) - {str(q.id) for q in quiz.questions}:
        raise ApiError(422, "validation_error", "Answers do not match this quiz")
    score, review = grade(quiz, answers)
    passed = score >= quiz.pass_score
    out = {"score": score, "passed": passed, "pass_score": quiz.pass_score, "review": review,
           "new_achievements": [], "certificate": None, "xp": None}
    if user is None:
        return out
    user = _lock(db, user)
    before = db.scalar(select(func.count()).select_from(QuizAttempt).where(
        QuizAttempt.user_id == user.id, QuizAttempt.quiz_id == quiz.id, QuizAttempt.passed))
    db.add(QuizAttempt(user_id=user.id, quiz_id=quiz.id, score=score, passed=passed, answers=answers))
    if passed and not before:
        user.xp += QUIZ_XP
    db.flush()
    cert = _maybe_certify(db, user, course) if passed else None
    out |= {"new_achievements": _award(db, user), "certificate": cert.serial if cert else None, "xp": user.xp}
    db.commit()
    return out
