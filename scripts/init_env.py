"""Create .env from .env.example with random secrets. Refuses to overwrite an existing file."""
import base64
import os
import secrets
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
target = root / ".env"
if target.exists():
    sys.exit(".env already exists; nothing changed")
out = []
for line in (root / ".env.example").read_text(encoding="utf-8").splitlines():
    key, sep, value = line.partition("=")
    if sep and value == "change-me":
        value = (base64.urlsafe_b64encode(os.urandom(32)).decode() if key == "DATA_ENCRYPTION_KEY"
                 else secrets.token_hex(24))
        line = f"{key}={value}"
    out.append(line)
target.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
if os.name == "posix":
    target.chmod(0o600)
(root / "secrets").mkdir(exist_ok=True)
print("Created .env. Back up DATA_ENCRYPTION_KEY separately: without it, evidence cannot be read.")
