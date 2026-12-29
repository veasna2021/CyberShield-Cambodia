"""Claude adapter using the official SDK."""
import anthropic
from pydantic import ValidationError

from .base import ASSESS_SYSTEM, AIError, ChatTurn, ScamAssessment, wrap_message

# Safety classifiers can decline security content; the API then retries on a recommended model.
_FALLBACK = {"betas": ["server-side-fallback-2026-07-01"], "fallbacks": "default"}


class AnthropicProvider:
    slug = "anthropic"
    external = True

    def __init__(self, api_key: str, model: str, timeout: float):
        self.model = model
        self._client = anthropic.Anthropic(api_key=api_key, timeout=timeout, max_retries=1)

    def _call(self, fn, **kwargs):
        try:
            response = fn(model=self.model, max_tokens=16000, thinking={"type": "adaptive"}, **_FALLBACK, **kwargs)
        except anthropic.RateLimitError as e:
            raise AIError("rate_limited") from e
        except anthropic.AuthenticationError as e:
            raise AIError("authentication") from e
        except anthropic.APIStatusError as e:
            raise AIError(f"status_{e.status_code}") from e
        except anthropic.APIConnectionError as e:
            raise AIError("connection") from e
        except (ValidationError, ValueError) as e:
            raise AIError("invalid_output") from e
        if response.stop_reason != "end_turn":
            raise AIError(f"stopped_{response.stop_reason}")
        return response

    def assess(self, text: str) -> ScamAssessment:
        response = self._call(self._client.beta.messages.parse, system=ASSESS_SYSTEM,
                              messages=[{"role": "user", "content": wrap_message(text)}],
                              output_config={"effort": "low"}, output_format=ScamAssessment)
        if response.parsed_output is None:
            raise AIError("empty_output")
        return response.parsed_output

    def chat(self, system: str, turns: list[ChatTurn]) -> str:
        response = self._call(self._client.beta.messages.create, system=system,
                              messages=[t.model_dump() for t in turns], output_config={"effort": "low"})
        text = "".join(b.text for b in response.content if b.type == "text").strip()
        if not text:
            raise AIError("empty_output")
        return text
