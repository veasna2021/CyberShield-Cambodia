"""Request bodies and typed responses. Unknown fields are rejected."""
import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, HttpUrl, field_validator

Locale = Literal["km", "en"]
Severity = Literal["info", "low", "medium", "high", "critical"]
AlertCategory = Literal["banking_scam", "telegram_scam", "phishing", "malicious_app", "data_breach", "vulnerability",
                        "fake_service", "public_warning"]
ReportCategory = Literal["banking_fraud", "telegram_scam", "facebook_scam", "phishing_website", "malicious_apk",
                         "investment_scam", "identity_theft", "account_compromise", "shopping_fraud", "other"]
ReportStatus = Literal["submitted", "under_review", "investigating", "verified", "unsubstantiated", "resolved", "closed"]
IndicatorType = Literal["domain", "url", "ip", "sha256", "md5", "malware", "cve"]


class Body(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Envelope[T](BaseModel):
    data: T
    meta: dict[str, Any] | None = None


class Text2(BaseModel):
    en: str
    km: str


class FindingOut(BaseModel):
    code: str
    weight: int
    title: Text2
    detail: Text2
    evidence: str | None = None


class SourceOut(BaseModel):
    name: str
    status: str
    detail: str = ""


class AiOut(BaseModel):
    used: bool
    provider: str | None = None
    model: str | None = None
    explanation: Text2 | None = None


class ScanOut(BaseModel):
    id: uuid.UUID
    kind: str
    status: Literal["pending", "completed", "failed"]
    analyzed_at: datetime
    offline: bool = False
    result_token: str | None = Field(None, description="Guests need this value to read the result later")
    error_code: str | None = None
    risk_level: Literal["low", "suspicious", "high", "critical", "unknown"] | None = None
    risk_score: int | None = Field(None, description="Heuristic indicator 0-100, not a probability")
    confidence: Literal["low", "medium", "high"] | None = None
    category: str | None = None
    summary: Text2 | None = None
    findings: list[FindingOut] = []
    recommendations: list[Text2] = []
    limitations: list[Text2] = []
    data: dict[str, Any] = {}
    sources: list[SourceOut] = []
    ai: AiOut | None = None


class TokenOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str
    expires_in: int


class RegisterIn(Body):
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    display_name: str = Field("", max_length=80)
    locale: Locale = "km"
    accept_terms: Literal[True]


class LoginIn(Body):
    email: EmailStr
    password: str = Field(max_length=128)
    totp_code: str | None = Field(None, pattern=r"^\d{6}$")


class EmailIn(Body):
    email: EmailStr


class VerifyIn(EmailIn):
    code: str = Field(pattern=r"^\d{6}$")


class ResetIn(VerifyIn):
    new_password: str = Field(min_length=10, max_length=128)


class RefreshIn(Body):
    refresh_token: str = Field(max_length=200)


class SocialIn(Body):
    id_token: str = Field(max_length=8000)
    nonce: str | None = Field(None, max_length=200)
    display_name: str = Field("", max_length=80)
    locale: Locale = "km"


class CodeIn(Body):
    code: str = Field(pattern=r"^\d{6}$")


class ProfileIn(Body):
    display_name: str | None = Field(None, max_length=80)
    locale: Locale | None = None


class DeleteAccountIn(Body):
    confirm: Literal["DELETE"]
    password: str | None = Field(None, max_length=128)


class MessageScanIn(Body):
    text: str = Field(min_length=3, max_length=8000)
    source: Literal["telegram", "facebook", "messenger", "sms", "email", "whatsapp", "other"] = "other"
    allow_external_ai: bool = Field(False, description="Consent to send a redacted copy to an external AI provider")


class UrlScanIn(Body):
    url: str = Field(min_length=3, max_length=4096)


class QrScanIn(Body):
    payload: str = Field(min_length=1, max_length=4096)


class HashScanIn(Body):
    sha256: str = Field(pattern=r"^[0-9a-fA-F]{64}$")
    filename: str = Field("file", max_length=200)
    size: int = Field(0, ge=0)


class ReportIn(Body):
    category: ReportCategory
    description: str = Field(min_length=20, max_length=5000)
    incident_date: date | None = None
    platform: str | None = Field(None, max_length=32)
    suspicious_url: str | None = Field(None, max_length=2048)
    suspect_account: str | None = Field(None, max_length=300)
    loss_amount: Decimal | None = Field(None, ge=0, le=Decimal("99999999999"), decimal_places=2)
    loss_currency: Literal["USD", "KHR"] | None = None
    province: str | None = Field(None, max_length=48)
    contact: str | None = Field(None, max_length=200)
    anonymous: bool = False
    share_consent: bool = False

    @field_validator("incident_date")
    @classmethod
    def not_future(cls, v):
        if v and v > date.today():
            raise ValueError("The date cannot be in the future")
        return v


class ReportStatusIn(Body):
    status: ReportStatus
    public_note: str | None = Field(None, max_length=500)
    internal_note: str | None = Field(None, max_length=2000)


class DeviceIn(Body):
    platform: Literal["android", "ios"]
    push_token: str = Field(min_length=20, max_length=512)
    locale: Locale = "km"
    app_version: str = Field("", max_length=24)


class PreferenceIn(Body):
    push_enabled: bool = True
    min_severity: Severity = "medium"
    muted_categories: list[AlertCategory] = Field(default_factory=list, max_length=8)


class QuizSubmitIn(Body):
    quiz_id: uuid.UUID
    answers: dict[str, int] = Field(max_length=100)


class ChatMessage(Body):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=4000)


class ChatIn(Body):
    messages: list[ChatMessage] = Field(min_length=1, max_length=20)
    locale: Locale = "km"
    allow_external_ai: bool = False

    @field_validator("messages")
    @classmethod
    def alternating(cls, v):
        roles = [m.role for m in v]
        if roles != ["user" if i % 2 == 0 else "assistant" for i in range(len(v))] or roles[-1] != "user":
            raise ValueError("Messages must alternate and end with the user")
        return v


class IndicatorIn(Body):
    type: IndicatorType
    value: str = Field(min_length=1, max_length=2048)
    confidence: int = Field(60, ge=0, le=100)
    severity: Severity = "medium"
    malware: str | None = Field(None, max_length=120)
    description: str = Field("", max_length=2000)
    reference: str | None = Field(None, max_length=500)
    is_public: bool = False


class IndicatorPatch(Body):
    severity: Severity | None = None
    confidence: int | None = Field(None, ge=0, le=100)
    description: str | None = Field(None, max_length=2000)
    is_public: bool | None = None
    revoked: bool | None = None


class AdvisoryIn(Body):
    category: AlertCategory
    severity: Severity
    title_en: str = Field(min_length=3, max_length=200)
    title_km: str = Field(min_length=3, max_length=200)
    summary_en: str = Field(min_length=10, max_length=5000)
    summary_km: str = Field(min_length=10, max_length=5000)
    source_name: str | None = Field(None, max_length=160)
    source_url: HttpUrl | None = None
    verification: Literal["verified", "unverified"] = "unverified"


class RulePatch(Body):
    weight: int | None = Field(None, ge=0, le=100)
    enabled: bool | None = None
    groups: list[list[str]] | None = Field(None, max_length=6)
    negation: str | None = Field(None, max_length=1000)


class RuleTestIn(Body):
    text: str = Field(min_length=1, max_length=4000)


class ContactIn(Body):
    kind: Literal["bank", "cyber", "police"]
    name_en: str = Field(min_length=2, max_length=160)
    name_km: str = Field(min_length=2, max_length=160)
    phones: list[str] = Field(default_factory=list, max_length=6)
    email: EmailStr | None = None
    website: HttpUrl | None = None
    source_url: HttpUrl | None = None
    position: int = Field(100, ge=0, le=1000)


class RolesIn(Body):
    roles: list[str] = Field(max_length=8)


class ActiveIn(Body):
    is_active: bool


class SourcePatch(Body):
    enabled: bool | None = None
    public_display: bool | None = None
    interval_minutes: int | None = Field(None, ge=15, le=10080)


class ProviderPatch(Body):
    enabled: bool | None = None
    priority: int | None = Field(None, ge=1, le=1000)
    model: str | None = Field(None, max_length=80)


class RetentionIn(Body):
    scan_days: int = Field(ge=1, le=365)
    guest_scan_days: int = Field(ge=1, le=90)
    audit_days: int = Field(ge=90, le=3650)
    indicator_expired_days: int = Field(ge=1, le=3650)


class CourseIn(Body):
    title_en: str = Field(min_length=3, max_length=160)
    title_km: str = Field(min_length=3, max_length=160)
    summary_en: str = Field("", max_length=2000)
    summary_km: str = Field("", max_length=2000)
    published: bool = True
    position: int = Field(100, ge=0, le=1000)
    moodle_course_id: int | None = None


class LessonIn(Body):
    title_en: str = Field(min_length=3, max_length=160)
    title_km: str = Field(min_length=3, max_length=160)
    body_en: str = Field(min_length=10, max_length=20000)
    body_km: str = Field(min_length=10, max_length=20000)
    video_url: HttpUrl | None = None
    position: int = Field(100, ge=0, le=1000)


class QuestionIn(Body):
    kind: Literal["choice", "simulation"] = "choice"
    prompt_en: str = Field(min_length=3, max_length=2000)
    prompt_km: str = Field(min_length=3, max_length=2000)
    choices: list[Text2] = Field(min_length=2, max_length=6)
    correct_index: int = Field(ge=0, le=5)
    explanation_en: str = Field("", max_length=2000)
    explanation_km: str = Field("", max_length=2000)
    position: int = Field(100, ge=0, le=1000)


class OrganizationIn(Body):
    name: str = Field(min_length=2, max_length=160)
    kind: Literal["bank", "financial", "company", "university", "government", "soc"]
    agreement_reference: str | None = Field(None, max_length=160)


class MemberIn(Body):
    email: EmailStr
    role: Literal["admin", "analyst", "viewer"] = "viewer"


class ReferralIn(Body):
    organization_id: uuid.UUID
    summary: str = Field(min_length=20, max_length=2000)


class ReferralPatch(Body):
    status: Literal["open", "acknowledged", "actioned", "closed"]
