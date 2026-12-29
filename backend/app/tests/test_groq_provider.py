import json

import pytest

from app.integrations.ai.base import AIError, ChatTurn
from app.integrations.ai.http_providers import GroqProvider


def test_groq_assess_parses_structured_json(monkeypatch):
    captured = {}

    def fake_post(self, url, body, headers=None):
        captured["url"] = url
        captured["body"] = body
        captured["headers"] = headers
        return {
            "choices": [
                {
                    "message": {
                        "content": json.dumps({
                            "risk_score": 88,
                            "confidence": "high",
                            "category": "otp_theft",
                            "explanation_en": "This asks for an OTP code, which is a classic banking scam.",
                            "explanation_km": "សារនេះស្នើសុំលេខកូដ OTP ដែលជាការបោកប្រាស់ធនាគារ។",
                        })
                    }
                }
            ]
        }

    monkeypatch.setattr(GroqProvider, "_post", fake_post)
    provider = GroqProvider("llama-3.3-70b-versatile", 15.0, "gsk_test_key")
    res = provider.assess("Send your OTP [CODE] now")

    assert captured["url"] == "https://api.groq.com/openai/v1/chat/completions"
    assert captured["headers"] == {"Authorization": "Bearer gsk_test_key"}
    assert captured["body"]["response_format"] == {"type": "json_object"}
    assert res.risk_score == 88
    assert res.category == "otp_theft"
    assert "OTP" in res.explanation_km


def test_groq_chat_returns_reply_and_rejects_empty(monkeypatch):
    monkeypatch.setattr(
        GroqProvider,
        "_post",
        lambda self, url, body, headers=None: {"choices": [{"message": {"content": "កុំចែករំលែក OTP។"}}]},
    )
    provider = GroqProvider("llama-3.3-70b-versatile", 15.0, "gsk_test_key")
    assert provider.chat("system", [ChatTurn(role="user", content="OTP scam?")]) == "កុំចែករំលែក OTP។"

    monkeypatch.setattr(
        GroqProvider,
        "_post",
        lambda self, url, body, headers=None: {"choices": [{"message": {"content": "   "}}]},
    )
    with pytest.raises(AIError, match="empty_output"):
        provider.chat("system", [ChatTurn(role="user", content="hi")])
