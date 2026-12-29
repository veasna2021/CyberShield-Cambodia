"""Create a verified PostgreSQL backup archive for CyberShield Cambodia.

Usage:
    python scripts/backup.py [--out-dir backups]

Note: Evidence objects in SeaweedFS are encrypted with DATA_ENCRYPTION_KEY.
Back up DATA_ENCRYPTION_KEY in a separate secret manager or offline vault.
"""

import argparse
import hashlib
import json
import subprocess
import sys
from datetime import UTC, datetime
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description="Back up CyberShield PostgreSQL database")
    parser.add_argument("--out-dir", default="backups", help="Directory to store backup folders")
    parser.add_argument("--compose-file", default="docker-compose.yml", help="Compose file path")
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    stamp = datetime.now(UTC).strftime("%Y%m%dT%H%M%SZ")
    dest = (root / args.out_dir / f"cybershield-{stamp}").resolve()
    dest.mkdir(parents=True, exist_ok=True)

    dump_path = dest / "postgres.dump"
    cmd = [
        "docker",
        "compose",
        "-f",
        str(root / args.compose_file),
        "exec",
        "-T",
        "postgres",
        "pg_dump",
        "-U",
        "cybershield",
        "-d",
        "cybershield",
        "--format=custom",
        "--no-owner",
        "--no-privileges",
    ]
    with dump_path.open("wb") as out:
        proc = subprocess.run(cmd, stdout=out, stderr=subprocess.PIPE)
    if proc.returncode != 0:
        dump_path.unlink(missing_ok=True)
        sys.stderr.write(proc.stderr.decode("utf-8", errors="replace"))
        return proc.returncode

    digest = sha256_file(dump_path)
    manifest = {
        "created_at": datetime.now(UTC).isoformat(),
        "database": "cybershield",
        "dump_file": dump_path.name,
        "size_bytes": dump_path.stat().st_size,
        "sha256": digest,
        "notes": "Evidence files in SeaweedFS require DATA_ENCRYPTION_KEY (stored separately).",
    }
    (dest / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Backup written to {dest} ({manifest['size_bytes']} bytes, sha256={digest[:16]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
