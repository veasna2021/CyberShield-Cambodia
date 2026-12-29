import hashlib

from fastapi import UploadFile

from ..core.errors import ApiError


def read_limited(file: UploadFile, limit: int) -> tuple[bytes, str]:
    out, digest = bytearray(), hashlib.sha256()
    while chunk := file.file.read(1024 * 1024):
        out += chunk
        digest.update(chunk)
        if len(out) > limit:
            raise ApiError(413, "file_too_large", f"The file is larger than {limit // 1024 // 1024} MB")
    if not out:
        raise ApiError(422, "empty_file", "The file is empty")
    return bytes(out), digest.hexdigest()


def clean_filename(name: str | None) -> str:
    name = (name or "file").replace("\\", "/").rsplit("/", 1)[-1]
    # Drop control and bidirectional characters used to fake an extension.
    name = "".join(c for c in name if c.isprintable() and c not in "\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069")
    return name[-120:] or "file"
