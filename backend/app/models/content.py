import uuid
from datetime import datetime

from sqlalchemy import Boolean, DateTime, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..core.database import Base
from .mixins import PK, Created, Timestamps

TZ = DateTime(timezone=True)


class SecurityAdvisory(PK, Timestamps, Base):
    __tablename__ = "security_advisories"
    organization_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("organizations.id", ondelete="CASCADE"),
                                                              index=True)
    category: Mapped[str] = mapped_column(String(32), index=True)
    severity: Mapped[str] = mapped_column(String(12), index=True)
    status: Mapped[str] = mapped_column(String(16), default="draft", index=True)
    verification: Mapped[str] = mapped_column(String(16), default="unverified")
    title_en: Mapped[str] = mapped_column(String(200))
    title_km: Mapped[str] = mapped_column(String(200))
    summary_en: Mapped[str] = mapped_column(Text)
    summary_km: Mapped[str] = mapped_column(Text)
    source_name: Mapped[str | None] = mapped_column(String(160))
    source_url: Mapped[str | None] = mapped_column(String(500))
    author_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    approved_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    published_at: Mapped[datetime | None] = mapped_column(TZ, index=True)


class NotificationPreference(PK, Timestamps, Base):
    __tablename__ = "notification_preferences"
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    push_enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    min_severity: Mapped[str] = mapped_column(String(12), default="medium")
    muted_categories: Mapped[list] = mapped_column(JSONB, default=list)


class Notification(PK, Created, Base):
    __tablename__ = "notifications"
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    advisory_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("security_advisories.id", ondelete="CASCADE"))
    kind: Mapped[str] = mapped_column(String(24))
    title_en: Mapped[str] = mapped_column(String(200))
    title_km: Mapped[str] = mapped_column(String(200))
    read_at: Mapped[datetime | None] = mapped_column(TZ)
    __table_args__ = (UniqueConstraint("user_id", "advisory_id"),)


class Course(PK, Timestamps, Base):
    __tablename__ = "courses"
    slug: Mapped[str] = mapped_column(String(64), unique=True)
    position: Mapped[int] = mapped_column(Integer, default=0)
    title_en: Mapped[str] = mapped_column(String(160))
    title_km: Mapped[str] = mapped_column(String(160))
    summary_en: Mapped[str] = mapped_column(Text, default="")
    summary_km: Mapped[str] = mapped_column(Text, default="")
    published: Mapped[bool] = mapped_column(Boolean, default=True)
    moodle_course_id: Mapped[int | None] = mapped_column(Integer)
    lessons: Mapped[list["Lesson"]] = relationship(order_by="Lesson.position", cascade="all, delete-orphan")
    quiz: Mapped["Quiz | None"] = relationship(cascade="all, delete-orphan")


class Lesson(PK, Timestamps, Base):
    __tablename__ = "lessons"
    course_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"), index=True)
    position: Mapped[int] = mapped_column(Integer, default=0)
    title_en: Mapped[str] = mapped_column(String(160))
    title_km: Mapped[str] = mapped_column(String(160))
    body_en: Mapped[str] = mapped_column(Text)
    body_km: Mapped[str] = mapped_column(Text)
    video_url: Mapped[str | None] = mapped_column(String(500))


class Quiz(PK, Base):
    __tablename__ = "quizzes"
    course_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"), unique=True)
    pass_score: Mapped[int] = mapped_column(Integer, default=70)
    questions: Mapped[list["QuizQuestion"]] = relationship(order_by="QuizQuestion.position",
                                                           cascade="all, delete-orphan")


class QuizQuestion(PK, Base):
    __tablename__ = "quiz_questions"
    quiz_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("quizzes.id", ondelete="CASCADE"), index=True)
    position: Mapped[int] = mapped_column(Integer, default=0)
    kind: Mapped[str] = mapped_column(String(16), default="choice")  # choice | simulation
    prompt_en: Mapped[str] = mapped_column(Text)
    prompt_km: Mapped[str] = mapped_column(Text)
    choices: Mapped[list] = mapped_column(JSONB)
    correct_index: Mapped[int] = mapped_column(Integer)
    explanation_en: Mapped[str] = mapped_column(Text, default="")
    explanation_km: Mapped[str] = mapped_column(Text, default="")


class QuizAttempt(PK, Created, Base):
    __tablename__ = "quiz_attempts"
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    quiz_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("quizzes.id", ondelete="CASCADE"), index=True)
    score: Mapped[int] = mapped_column(Integer)
    passed: Mapped[bool] = mapped_column(Boolean)
    answers: Mapped[dict] = mapped_column(JSONB)


class UserProgress(PK, Created, Base):
    __tablename__ = "user_progress"
    __table_args__ = (UniqueConstraint("user_id", "lesson_id"),)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    lesson_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("lessons.id", ondelete="CASCADE"), index=True)


class Achievement(PK, Base):
    __tablename__ = "achievements"
    code: Mapped[str] = mapped_column(String(32), unique=True)
    title_en: Mapped[str] = mapped_column(String(80))
    title_km: Mapped[str] = mapped_column(String(80))
    threshold: Mapped[int] = mapped_column(Integer, default=1)
    metric: Mapped[str] = mapped_column(String(16))  # lessons | courses | xp


class UserAchievement(PK, Created, Base):
    __tablename__ = "user_achievements"
    __table_args__ = (UniqueConstraint("user_id", "achievement_id"),)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    achievement_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("achievements.id", ondelete="CASCADE"))


class Certificate(PK, Created, Base):
    __tablename__ = "certificates"
    __table_args__ = (UniqueConstraint("user_id", "course_id"),)
    serial: Mapped[str] = mapped_column(String(24), unique=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    course_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"))
    holder_name: Mapped[str] = mapped_column(String(80))
