import uuid
from datetime import datetime

from sqlalchemy import BigInteger, Boolean, DateTime, ForeignKey, Integer, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..core.database import Base
from .mixins import PK, Created

TZ = DateTime(timezone=True)


class ScanRequest(PK, Created, Base):
    """The submitted content itself is never stored; only a keyed hash and the outcome."""
    __tablename__ = "scan_requests"
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(12), index=True)
    status: Mapped[str] = mapped_column(String(12), default="pending")
    source: Mapped[str] = mapped_column(String(24), default="other")
    input_hash: Mapped[str] = mapped_column(String(64), index=True)
    guest_token_hash: Mapped[str | None] = mapped_column(String(64))
    error_code: Mapped[str | None] = mapped_column(String(40))
    result: Mapped["ScanResult | None"] = relationship(back_populates="request", lazy="joined",
                                                      cascade="all, delete-orphan")


class ScanResult(PK, Created, Base):
    __tablename__ = "scan_results"
    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("scan_requests.id", ondelete="CASCADE"), unique=True)
    risk_level: Mapped[str] = mapped_column(String(12), index=True)
    risk_score: Mapped[int | None] = mapped_column(Integer)
    confidence: Mapped[str] = mapped_column(String(8))
    category: Mapped[str] = mapped_column(String(32), index=True)
    payload: Mapped[dict] = mapped_column(JSONB)
    request: Mapped[ScanRequest] = relationship(back_populates="result")




class ScamAnalysis(PK, Base):
    __tablename__ = "scam_analysis"
    result_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("scan_results.id", ondelete="CASCADE"), unique=True)
    rule_codes: Mapped[list] = mapped_column(JSONB, default=list)
    rule_score: Mapped[int] = mapped_column(Integer)
    url_count: Mapped[int] = mapped_column(Integer, default=0)
    ai_provider: Mapped[str | None] = mapped_column(String(24))
    ai_score: Mapped[int | None] = mapped_column(Integer)


class UrlAnalysis(PK, Base):
    __tablename__ = "url_analysis"
    result_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("scan_results.id", ondelete="CASCADE"), index=True)
    host: Mapped[str] = mapped_column(String(255), index=True)
    registrable_domain: Mapped[str] = mapped_column(String(255), index=True)
    finding_codes: Mapped[list] = mapped_column(JSONB, default=list)
    providers: Mapped[list] = mapped_column(JSONB, default=list)


class QrAnalysis(PK, Base):
    __tablename__ = "qr_analysis"
    result_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("scan_results.id", ondelete="CASCADE"), unique=True)
    payload_type: Mapped[str] = mapped_column(String(16))
    format_valid: Mapped[bool | None] = mapped_column(Boolean)
    checksum_valid: Mapped[bool | None] = mapped_column(Boolean)
    currency: Mapped[str | None] = mapped_column(String(3))


class FileAnalysis(PK, Base):
    __tablename__ = "file_analysis"
    request_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("scan_requests.id", ondelete="CASCADE"), unique=True)
    sha256: Mapped[str] = mapped_column(String(64), index=True)
    size: Mapped[int] = mapped_column(BigInteger)
    detected_type: Mapped[str | None] = mapped_column(String(40))
    antivirus_status: Mapped[str | None] = mapped_column(String(16))
    antivirus_signature: Mapped[str | None] = mapped_column(String(200))
    yara_matches: Mapped[list] = mapped_column(JSONB, default=list)
    object_key: Mapped[str | None] = mapped_column(String(80))
    object_deleted_at: Mapped[datetime | None] = mapped_column(TZ)
