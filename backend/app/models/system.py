import uuid
from datetime import datetime

from sqlalchemy import Boolean, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from ..core.database import Base
from .mixins import PK, Created, Timestamps

TZ = DateTime(timezone=True)


class AIProvider(PK, Timestamps, Base):
    """Which provider is active. API keys stay in the environment and are never stored here."""
    __tablename__ = "ai_providers"
    slug: Mapped[str] = mapped_column(String(24), unique=True)
    enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    priority: Mapped[int] = mapped_column(Integer, default=100)
    model: Mapped[str] = mapped_column(String(80), default="")


class DetectionRule(PK, Timestamps, Base):
    __tablename__ = "detection_rules"
    code: Mapped[str] = mapped_column(String(40), unique=True)
    category: Mapped[str] = mapped_column(String(32))
    weight: Mapped[int] = mapped_column(Integer)
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    groups: Mapped[list] = mapped_column(JSONB)
    negation: Mapped[str | None] = mapped_column(Text)
    title: Mapped[dict] = mapped_column(JSONB)
    detail: Mapped[dict] = mapped_column(JSONB)


class AuditLog(PK, Created, Base):
    __tablename__ = "audit_logs"
    actor_id: Mapped[uuid.UUID | None] = mapped_column(index=True)
    action: Mapped[str] = mapped_column(String(64), index=True)
    target_type: Mapped[str] = mapped_column(String(40), default="")
    target_id: Mapped[str] = mapped_column(String(64), default="", index=True)
    ip_hash: Mapped[str | None] = mapped_column(String(64))
    detail: Mapped[dict] = mapped_column(JSONB, default=dict)


class SystemSetting(Timestamps, Base):
    __tablename__ = "system_settings"
    key: Mapped[str] = mapped_column(String(64), primary_key=True)
    value: Mapped[dict | list | int | str | bool] = mapped_column(JSONB)
    description: Mapped[str] = mapped_column(String(255), default="")


class EmergencyContact(PK, Timestamps, Base):
    """Shown to citizens only when verified against an official source."""
    __tablename__ = "emergency_contacts"
    kind: Mapped[str] = mapped_column(String(16))  # bank | cyber | police
    name_en: Mapped[str] = mapped_column(String(160), unique=True)
    name_km: Mapped[str] = mapped_column(String(160))
    phones: Mapped[list] = mapped_column(JSONB, default=list)
    email: Mapped[str | None] = mapped_column(String(160))
    website: Mapped[str | None] = mapped_column(String(255))
    source_url: Mapped[str | None] = mapped_column(String(500))
    verified_at: Mapped[datetime | None] = mapped_column(TZ)
    verified_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    position: Mapped[int] = mapped_column(Integer, default=100)


class KnowledgeDocument(PK, Timestamps, Base):
    """Reviewed guidance used to ground the assistant."""
    __tablename__ = "knowledge_documents"
    slug: Mapped[str] = mapped_column(String(80), unique=True)
    title_en: Mapped[str] = mapped_column(String(200))
    title_km: Mapped[str] = mapped_column(String(200))
    body_en: Mapped[str] = mapped_column(Text)
    body_km: Mapped[str] = mapped_column(Text)
    keywords: Mapped[str] = mapped_column(Text, default="")
    source_name: Mapped[str] = mapped_column(String(160))
    source_url: Mapped[str | None] = mapped_column(String(500))
    is_emergency: Mapped[bool] = mapped_column(Boolean, default=False)
    position: Mapped[int] = mapped_column(Integer, default=100)
