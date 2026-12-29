"""Runtime configuration. Every secret comes from the environment."""
from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

PLACEHOLDER = "change-me"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=None, extra="ignore")

    worker_role: Literal["", "isolated"] = ""  # the isolated worker holds no application secrets
    environment: Literal["development", "testing", "staging", "production"] = "development"
    app_version: str = "1.0.0"
    log_level: str = "INFO"
    public_base_url: str = "http://localhost:18080"
    cors_origins: str = ""

    database_url: str = "postgresql+psycopg://cybershield:cybershield@postgres:5432/cybershield"
    redis_url: str = "redis://redis:6379/0"
    celery_broker_url: str = "redis://redis:6379/1"
    celery_result_url: str = "redis://redis:6379/2"

    jwt_secret: str = Field(default=PLACEHOLDER)
    data_encryption_key: str = Field(default="", description="base64url 32-byte key for field encryption")
    hash_pepper: str = Field(default=PLACEHOLDER)
    access_token_minutes: int = 15
    refresh_token_days: int = 30

    s3_endpoint: str = "storage:8333"
    s3_access_key: str = ""
    s3_secret_key: str = ""
    s3_secure: bool = False
    bucket_quarantine: str = "quarantine"
    bucket_evidence: str = "evidence"

    clamav_host: str = "clamav"
    clamav_port: int = 3310
    max_upload_bytes: int = 32 * 1024 * 1024
    max_image_bytes: int = 8 * 1024 * 1024
    max_evidence_files: int = 5

    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_tls: bool = True
    mail_from: str = "no-reply@localhost"

    # AI providers: keys stay on the server
    ai_provider: Literal["none", "anthropic", "gemini", "openai", "groq", "ollama", "mock"] = "none"
    ai_timeout_seconds: float = 30.0
    anthropic_api_key: str = ""
    anthropic_model: str = "claude-opus-5-6"
    gemini_api_key: str = ""
    gemini_model: str = ""
    openai_api_key: str = ""
    openai_model: str = ""
    groq_api_key: str = ""
    groq_model: str = "llama-3.3-70b-versatile"
    groq_vision_model: str = "meta-llama/llama-4-scout-17b-16e-instruct"
    ollama_url: str = ""
    ollama_model: str = ""

    # Threat intelligence and reputation (blank = disabled)
    virustotal_api_key: str = ""
    safe_browsing_api_key: str = ""
    abusech_auth_key: str = ""
    phishtank_app_key: str = ""
    phishtank_enabled: bool = False
    abuseipdb_api_key: str = ""
    otx_api_key: str = ""
    nvd_api_key: str = ""
    misp_url: str = ""
    misp_api_key: str = ""
    openphish_enabled: bool = False
    rdap_enabled: bool = True
    reputation_daily_quota: int = 400

    google_client_ids: str = ""
    apple_client_ids: str = ""
    fcm_project_id: str = ""
    fcm_credentials_file: str = ""

    moodle_url: str = ""
    moodle_token: str = ""

    shared_dir: str = ""

    @property
    def is_dev(self) -> bool:
        return self.environment in ("development", "testing")

    @model_validator(mode="after")
    def _guard(self):
        if self.worker_role == "isolated":
            return self
        if self.ai_provider == "mock" and not self.is_dev:
            raise ValueError("AI_PROVIDER=mock is only allowed in development or testing")
        for name in ("jwt_secret", "hash_pepper"):
            value = getattr(self, name)
            if value.startswith(PLACEHOLDER) or len(value) < 32:
                raise ValueError(f"{name.upper()} must be a random value of at least 32 characters")
        if not self.data_encryption_key:
            raise ValueError("DATA_ENCRYPTION_KEY is required")
        if not self.is_dev and not self.public_base_url.startswith("https://"):
            raise ValueError("PUBLIC_BASE_URL must use https outside development")
        return self

    def shared_path(self, name: str) -> Path:
        if self.shared_dir:
            return Path(self.shared_dir) / name
        here = Path(__file__).resolve()
        for parent in here.parents:
            if (parent / "shared" / name).exists():
                return parent / "shared" / name
        raise FileNotFoundError(name)


@lru_cache
def get_settings() -> Settings:
    return Settings()
