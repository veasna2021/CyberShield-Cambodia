import uuid
from datetime import date
from decimal import Decimal

from sqlalchemy import BigInteger, Boolean, Date, ForeignKey, Numeric, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from ..core.database import Base
from ..security.crypto import EncryptedText
from .mixins import PK, Created, Timestamps

REPORT_STATUSES = ("submitted", "under_review", "investigating", "verified", "unsubstantiated", "resolved", "closed")
REPORT_CATEGORIES = ("banking_fraud", "telegram_scam", "facebook_scam", "phishing_website", "malicious_apk",
                     "investment_scam", "identity_theft", "account_compromise", "shopping_fraud", "other")


class FraudReport(PK, Timestamps, Base):
    __tablename__ = "fraud_reports"
    tracking_id: Mapped[str] = mapped_column(String(24), unique=True)
    secret_hash: Mapped[str] = mapped_column(String(64))
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    category: Mapped[str] = mapped_column(String(32), index=True)
    status: Mapped[str] = mapped_column(String(20), default="submitted", index=True)
    description: Mapped[str] = mapped_column(EncryptedText)
    incident_date: Mapped[date | None] = mapped_column(Date)
    platform: Mapped[str | None] = mapped_column(String(32))
    suspicious_url: Mapped[str | None] = mapped_column(EncryptedText)
    suspect_account: Mapped[str | None] = mapped_column(EncryptedText)
    contact: Mapped[str | None] = mapped_column(EncryptedText)
    loss_amount: Mapped[Decimal | None] = mapped_column(Numeric(16, 2))
    loss_currency: Mapped[str | None] = mapped_column(String(3))
    province: Mapped[str | None] = mapped_column(String(48), index=True)
    share_consent: Mapped[bool] = mapped_column(Boolean, default=False)
    assigned_to: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    evidence: Mapped[list["ReportEvidence"]] = relationship(cascade="all, delete-orphan", lazy="selectin")
    history: Mapped[list["ReportStatusHistory"]] = relationship(
        cascade="all, delete-orphan", lazy="selectin", order_by="ReportStatusHistory.created_at")


class ReportEvidence(PK, Created, Base):
    """Metadata only. File bytes live encrypted in a separate storage bucket."""
    __tablename__ = "report_evidence"
    report_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("fraud_reports.id", ondelete="CASCADE"), index=True)
    object_key: Mapped[str] = mapped_column(String(80), unique=True)
    filename: Mapped[str] = mapped_column(EncryptedText)
    sha256: Mapped[str] = mapped_column(String(64))
    size: Mapped[int] = mapped_column(BigInteger)
    mime: Mapped[str] = mapped_column(String(80))
    av_status: Mapped[str] = mapped_column(String(16), default="unavailable")


class ReportStatusHistory(PK, Created, Base):
    __tablename__ = "report_status_history"
    report_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("fraud_reports.id", ondelete="CASCADE"), index=True)
    status: Mapped[str] = mapped_column(String(20))
    public_note: Mapped[str | None] = mapped_column(String(500))
    internal_note: Mapped[str | None] = mapped_column(EncryptedText)
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))


class OrgReferral(PK, Timestamps, Base):
    """A single consented report shared with a single organization."""
    __tablename__ = "org_referrals"
    __table_args__ = (UniqueConstraint("organization_id", "report_id"),)
    organization_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("organizations.id", ondelete="CASCADE"), index=True)
    report_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("fraud_reports.id", ondelete="CASCADE"))
    summary: Mapped[str] = mapped_column(EncryptedText)
    status: Mapped[str] = mapped_column(String(20), default="open")
    referred_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
