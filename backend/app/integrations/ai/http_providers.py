"""Gemini, OpenAI and Ollama adapters over their public REST APIs."""
import json

import httpx
from pydantic import ValidationError

from ...security.netguard import safe_client
from .base import ASSESS_SYSTEM, AIError, ChatTurn, ScamAssessment, wrap_message

SCHEMA = ScamAssessment.model_json_schema()


class _HttpProvider:
    external = True
    base = ""

    def __init__(self, model: str, timeout: float, key: str = ""):
        self.model, self.timeout, self.key = model, timeout, key

    def _client(self) -> httpx.Client:
        return safe_client(self.timeout)

    def _post(self, url: str, body: dict, headers: dict | None = None) -> dict:
        try:
            with self._client() as client:
                r = client.post(url, json=body, headers=headers or {})
                r.raise_for_status()
                return r.json()
        except httpx.HTTPStatusError as e:
            raise AIError(f"status_{e.response.status_code}") from e
        except (httpx.HTTPError, ValueError) as e:
            raise AIError("connection") from e

    def _complete(self, system: str, turns: list[ChatTurn], schema: dict | None) -> str:
        raise NotImplementedError

    def assess(self, text: str) -> ScamAssessment:
        raw = self._complete(ASSESS_SYSTEM, [ChatTurn(role="user", content=wrap_message(text))], SCHEMA)
        try:
            return ScamAssessment.model_validate(json.loads(raw))
        except (ValidationError, ValueError) as e:
            raise AIError("invalid_output") from e

    def chat(self, system: str, turns: list[ChatTurn]) -> str:
        text = self._complete(system, turns, None).strip()
        if not text:
            raise AIError("empty_output")
        return text


class GeminiProvider(_HttpProvider):
    slug = "gemini"

    def _complete(self, system, turns, schema):
        config = {"responseMimeType": "application/json", "responseJsonSchema": schema} if schema else {}
        data = self._post(
            f"https://generativelanguage.googleapis.com/v1beta/models/{self.model}:generateContent",
            {"systemInstruction": {"parts": [{"text": system}]}, "generationConfig": config,
             "contents": [{"role": "model" if t.role == "assistant" else "user", "parts": [{"text": t.content}]}
                          for t in turns]},
            {"x-goog-api-key": self.key})
        try:
            return "".join(p.get("text", "") for p in data["candidates"][0]["content"]["parts"])
        except (KeyError, IndexError) as e:
            raise AIError("invalid_output") from e


class OpenAIProvider(_HttpProvider):
    slug = "openai"

    def _complete(self, system, turns, schema):
        body = {"model": self.model,
                "messages": [{"role": "system", "content": system}, *[t.model_dump() for t in turns]]}
        if schema:
            body["response_format"] = {"type": "json_schema",
                                       "json_schema": {"name": "assessment", "strict": True, "schema": schema}}
        data = self._post("https://api.openai.com/v1/chat/completions", body,
                          {"Authorization": f"Bearer {self.key}"})
        try:
            return data["choices"][0]["message"]["content"] or ""
        except (KeyError, IndexError) as e:
            raise AIError("invalid_output") from e


class GroqProvider(_HttpProvider):
    """Groq Cloud OpenAI-compatible inference API (e.g. llama-3.3-70b-versatile)."""
    slug = "groq"

    def _complete(self, system, turns, schema):
        sys_prompt = system
        body: dict = {
            "model": self.model,
            "temperature": 0.2,
            "messages": [{"role": "system", "content": sys_prompt}, *[t.model_dump() for t in turns]],
        }
        if schema:
            sys_prompt = (
                f"{system}\nReturn ONLY valid JSON matching this exact JSON Schema (no extra keys, no markdown): "
                f"{json.dumps(schema, separators=(',', ':'))}"
            )
            body["messages"][0]["content"] = sys_prompt
            body["response_format"] = {"type": "json_object"}
        data = self._post(
            "https://api.groq.com/openai/v1/chat/completions",
            body,
            {"Authorization": f"Bearer {self.key}"},
        )
        try:
            return data["choices"][0]["message"]["content"] or ""
        except (KeyError, IndexError) as e:
            raise AIError("invalid_output") from e


class OllamaProvider(_HttpProvider):
    """Runs on infrastructure the operator controls, so a private address is expected here."""
    slug = "ollama"
    external = False

    def __init__(self, model, timeout, url):
        super().__init__(model, timeout)
        self.url = url.rstrip("/")

    def _client(self):
        return httpx.Client(timeout=self.timeout, trust_env=False)

    def _complete(self, system, turns, schema):
        body = {"model": self.model, "stream": False,
                "messages": [{"role": "system", "content": system}, *[t.model_dump() for t in turns]]}
        if schema:
            body["format"] = schema
        try:
            return self._post(f"{self.url}/api/chat", body)["message"]["content"]
        except KeyError as e:
            raise AIError("invalid_output") from e


class MockProvider:
    """DEVELOPMENT ONLY. Settings refuse to start with this provider in staging or production."""
    slug = "mock"
    model = "mock-development-only"
    external = False

    def assess(self, text: str) -> ScamAssessment:
        return ScamAssessment(risk_score=10, confidence="low", category="none",
                              explanation_en="[MOCK] Development response, not a real AI analysis.",
                              explanation_km="[MOCK] ចម្លើយសាកល្បង មិនមែនជាការវិភាគ AI ពិតទេ។")

    def chat(self, system: str, turns: list[ChatTurn]) -> str:
        return "[MOCK] Development response, not a real AI answer."
