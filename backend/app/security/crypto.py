"""AES-256-GCM encryption for sensitive columns and evidence files, plus keyed hashing."""
import base64
import hashlib
import hmac
import os
import secrets
from functools import lru_cache

from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from sqlalchemy import LargeBinary
from sqlalchemy.types import TypeDecorator

from ..core.config import get_settings


@lru_cache
def _aead() -> AESGCM:
    raw = get_settings().data_encryption_key
    key = base64.urlsafe_b64decode(raw + "=" * (-len(raw) % 4))
    if len(key) != 32:
        raise ValueError("DATA_ENCRYPTION_KEY must decode to 32 bytes")
    return AESGCM(key)


def encrypt(data: bytes, context: bytes = b"") -> bytes:
    nonce = os.urandom(12)
    return b"\x01" + nonce + _aead().encrypt(nonce, data, context)


def decrypt(blob: bytes, context: bytes = b"") -> bytes:
    if blob[:1] != b"\x01":
        raise ValueError("unknown ciphertext version")
    return _aead().decrypt(blob[1:13], blob[13:], context)


def keyed_hash(value: str) -> str:
    return hmac.new(get_settings().hash_pepper.encode(), value.encode(), hashlib.sha256).hexdigest()


def new_token(nbytes: int = 32) -> str:
    return secrets.token_urlsafe(nbytes)


class EncryptedText(TypeDecorator):
    """Text column stored encrypted at rest."""
    impl = LargeBinary
    cache_ok = True

    def process_bind_param(self, value, dialect):
        return None if value is None else encrypt(value.encode())

    def process_result_value(self, value, dialect):
        return None if value is None else decrypt(bytes(value)).decode()
