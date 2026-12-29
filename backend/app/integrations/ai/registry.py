from sqlalchemy import select
from sqlalchemy.orm import Session

from ...core.config import get_settings
from ...models import AIProvider
from .anthropic_provider import AnthropicProvider
from .base import AIProviderAdapter
from .http_providers import GeminiProvider, GroqProvider, MockProvider, OllamaProvider, OpenAIProvider

SLUGS = ("anthropic", "gemini", "openai", "groq", "ollama")


def configured(slug: str) -> bool:
    s = get_settings()
    return {"anthropic": bool(s.anthropic_api_key), "gemini": bool(s.gemini_api_key and s.gemini_model),
            "openai": bool(s.openai_api_key and s.openai_model), "groq": bool(s.groq_api_key and s.groq_model),
            "ollama": bool(s.ollama_url and s.ollama_model), "mock": s.is_dev}.get(slug, False)


def build(slug: str, model: str = "") -> AIProviderAdapter | None:
    s = get_settings()
    if not configured(slug):
        return None
    t = s.ai_timeout_seconds
    if slug == "anthropic":
        return AnthropicProvider(s.anthropic_api_key, model or s.anthropic_model, t)
    if slug == "gemini":
        return GeminiProvider(model or s.gemini_model, t, s.gemini_api_key)
    if slug == "openai":
        return OpenAIProvider(model or s.openai_model, t, s.openai_api_key)
    if slug == "groq":
        return GroqProvider(model or s.groq_model, t, s.groq_api_key)
    if slug == "ollama":
        return OllamaProvider(model or s.ollama_model, t, s.ollama_url)
    return MockProvider()


def active_provider(db: Session) -> AIProviderAdapter | None:
    """An administrator's choice wins; otherwise the AI_PROVIDER environment default applies."""
    for row in db.scalars(select(AIProvider).where(AIProvider.enabled).order_by(AIProvider.priority)):
        adapter = build(row.slug, row.model)
        if adapter:
            return adapter
    default = get_settings().ai_provider
    return None if default == "none" else build(default)
