"""Tasks for the isolated worker: untrusted bytes in, plain JSON out.

This worker has no database credentials, no AI or feed keys and no internet route.
"""
import hashlib
import io
from functools import lru_cache
from pathlib import Path

import pytesseract
import yara
from PIL import Image, ImageOps

from ..core.config import get_settings
from ..integrations import storage
from ..services.file_inspect import inspect
from . import clamav
from .celery_app import celery

Image.MAX_IMAGE_PIXELS = 40_000_000


@lru_cache
def _rules() -> yara.Rules:
    return yara.compile(str(Path(__file__).with_name("rules.yar")))


def analyze_bytes(filename: str, data: bytes) -> dict:
    result = inspect(filename, data)
    try:
        matches = _rules().match(data=data, timeout=30)
        result["yara"] = [{"rule": m.rule, "weight": int(m.meta.get("weight", 50))} for m in matches]
    except yara.Error:
        result["yara"] = []
    result["antivirus"] = clamav.scan(data)
    return result


@celery.task(name="isolated.analyze_file", soft_time_limit=150, time_limit=170)
def analyze_file(object_key: str, filename: str, sha256: str) -> dict:
    data = storage.get(get_settings().bucket_quarantine, object_key)
    if hashlib.sha256(data).hexdigest() != sha256:
        raise ValueError("stored object does not match its hash")
    return analyze_bytes(filename, data)


def ocr_bytes(data: bytes) -> str:
    with Image.open(io.BytesIO(data), formats=("PNG", "JPEG", "WEBP")) as img:
        img = ImageOps.exif_transpose(img).convert("L")
        if img.width < 1000:
            img = img.resize((img.width * 2, img.height * 2))
        if img.width * img.height > 16_000_000:
            img.thumbnail((4000, 4000))
        if img.resize((1, 1)).getpixel((0, 0)) < 110:  # dark-mode screenshots read better inverted
            img = ImageOps.invert(img)
        return pytesseract.image_to_string(img, lang="khm+eng", timeout=45).strip()[:10000]


@celery.task(name="isolated.ocr", soft_time_limit=55, time_limit=65)
def ocr(object_key: str) -> dict:
    data = storage.get(get_settings().bucket_quarantine, object_key)
    try:
        return {"text": ocr_bytes(data)}
    except (OSError, ValueError, RuntimeError, Image.DecompressionBombError):
        return {"text": None}
