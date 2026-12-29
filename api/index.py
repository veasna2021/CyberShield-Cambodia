"""Vercel Serverless ASGI entrypoint for CyberShield Cambodia FastAPI backend."""
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BACKEND = ROOT / "backend"
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))

os.environ.setdefault("SHARED_DIR", str(ROOT / "shared"))

from app.main import app  # noqa: E402, F401
