import uuid
from datetime import datetime

from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Index, Integer, String, Table, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..core.database import Base
from .mixins import PK, Timestamps, utcnow

TZ = DateTime(timezone=True)
INDICATOR_TYPES = ("domain", "url", "ip", "sha256", "md5", "malware", "cve")

indicator_sources = Table(
    "indicator_sources", Base.metadata,
    Column("indicator_id", ForeignKey("threat_indicators.id", ondelete="CASCADE"), primary_key=True),
    Column("source_id", ForeignKey("threat_sources.id", ondelete="CASCADE"), primary_key=True, index=True),
    Column("confidence", Integer, nullable=False),
    Column("reference", String(500)),
    Column("last_seen", TZ, nullable=False),
)


class ThreatSource(PK, Timestamps, Base):
    __tablename__ = "threat_sources"
    slug: Mapped[str] = mapped_column(String(32), unique=True)
    name: Mapped[str] = mapped_column(String(80))
    homepage: Mapped[str] = mapped_column(String(255), default="")
    license_note: Mapped[str] = mapped_column(String(255), default="")
    enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    public_display: Mapped[bool] = mapped_column(Boolean, default=False)
    interval_minutes: Mapped[int] = mapped_column(Integer, default=360)
    last_sync_at: Mapped[datetime | None] = mapped_column(TZ)
    last_status: Mapped[str] = mapped_column(String(24), default="never")
    last_error: Mapped[str | None] = mapped_column(String(255))
    last_count: Mapped[int] = mapped_column(Integer, default=0)


class ThreatCampaign(PK, Timestamps, Base):
    __tablename__ = "threat_campaigns"
    name: Mapped[str] = mapped_column(String(160), unique=True)
    description_en: Mapped[str] = mapped_column(Text, default="")
    description_km: Mapped[str] = mapped_column(Text, default="")
    reference: Mapped[str | None] = mapped_column(String(500))
    is_public: Mapped[bool] = mapped_column(Boolean, default=False)


class ThreatIndicator(PK, Timestamps, Base):
    __tablename__ = "threat_indicators"
    __table_args__ = (UniqueConstraint("type", "value_hash"),
                      Index("ix_threat_indicators_lookup", "value_hash", "revoked"))
    type: Mapped[str] = mapped_column(String(12), index=True)
    value: Mapped[str] = mapped_column(Text)
    value_hash: Mapped[str] = mapped_column(String(64))
    confidence: Mapped[int] = mapped_column(Integer, default=50)
    severity: Mapped[str] = mapped_column(String(12), default="medium", index=True)
    malware: Mapped[str | None] = mapped_column(String(120))
    description: Mapped[str] = mapped_column(Text, default="")
    tags: Mapped[list] = mapped_column(JSONB, default=list)
    campaign_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("threat_campaigns.id", ondelete="SET NULL"))
    first_seen: Mapped[datetime] = mapped_column(TZ, default=utcnow)
    last_seen: Mapped[datetime] = mapped_column(TZ, default=utcnow, index=True)
    expires_at: Mapped[datetime | None] = mapped_column(TZ, index=True)
    is_public: Mapped[bool] = mapped_column(Boolean, default=False)
    revoked: Mapped[bool] = mapped_column(Boolean, default=False)
    sources: Mapped[list[ThreatSource]] = relationship(secondary=indicator_sources, lazy="selectin", viewonly=True)
