"""Verify and restore a CyberShield Cambodia PostgreSQL backup.

Usage:
    # Safe verification into a scratch database (does not touch live data):
    python scripts/restore.py backups/cybershield-YYYYMMDDTHHMMSSZ --target-db cybershield_restore_test --drop-after-verify

    # Full restore into the primary database (stop api/worker/scheduler first):
    python scripts/restore.py backups/cybershield-YYYYMMDDTHHMMSSZ --target-db cybershield --confirm
"""

import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def run_psql(compose_file: Path, db: str, sql: str) -> str:
    res = subprocess.run(
        [
            "docker",
            "compose",
            "-f",
            str(compose_file),
            "exec",
            "-T",
            "postgres",
            "psql",
            "-U",
            "cybershield",
            "-d",
            db,
            "-v",
            "ON_ERROR_STOP=1",
            "-Atc",
            sql,
        ],
        capture_output=True,
        text=True,
    )
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip() or f"psql failed with {res.returncode}")
    return res.stdout.strip()


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify and restore a CyberShield PostgreSQL backup")
    parser.add_argument("backup_dir", help="Path to backup directory containing manifest.json and postgres.dump")
    parser.add_argument("--target-db", default="cybershield_restore_test", help="Target database name")
    parser.add_argument("--compose-file", default="docker-compose.yml", help="Compose file path")
    parser.add_argument("--confirm", action="store_true", help="Required when targeting the live 'cybershield' DB")
    parser.add_argument("--drop-after-verify", action="store_true", help="Drop scratch target DB after verification")
    args = parser.parse_args()

    if not re.fullmatch(r"[a-zA-Z0-9_]{1,63}", args.target_db):
        sys.exit("Invalid target database identifier")
    if args.target_db == "cybershield" and not args.confirm:
        sys.exit("Refusing to overwrite live 'cybershield' database without --confirm")

    root = Path(__file__).resolve().parent.parent
    compose_file = (root / args.compose_file).resolve()
    backup_dir = Path(args.backup_dir).resolve()
    manifest_path = backup_dir / "manifest.json"
    if not manifest_path.exists():
        sys.exit(f"Missing manifest.json in {backup_dir}")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    dump_path = backup_dir / manifest["dump_file"]
    if not dump_path.exists():
        sys.exit(f"Missing dump file {dump_path}")

    actual_hash = sha256_file(dump_path)
    if actual_hash != manifest["sha256"]:
        sys.exit(f"Checksum mismatch! expected={manifest['sha256']} actual={actual_hash}")
    print(f"Checksum verified: {actual_hash}")

    if args.target_db != "cybershield":
        run_psql(compose_file, "postgres", f"DROP DATABASE IF EXISTS {args.target_db};")
        run_psql(compose_file, "postgres", f"CREATE DATABASE {args.target_db} OWNER cybershield;")
    else:
        run_psql(compose_file, "cybershield", "DROP SCHEMA public CASCADE; CREATE SCHEMA public;")

    with dump_path.open("rb") as dump_file:
        proc = subprocess.run(
            [
                "docker",
                "compose",
                "-f",
                str(compose_file),
                "exec",
                "-T",
                "postgres",
                "pg_restore",
                "-U",
                "cybershield",
                "-d",
                args.target_db,
                "--no-owner",
                "--no-privileges",
                "--exit-on-error",
            ],
            stdin=dump_file,
            capture_output=True,
        )
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr.decode("utf-8", errors="replace"))
        return proc.returncode

    tables = run_psql(
        compose_file,
        args.target_db,
        "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';",
    )
    courses = run_psql(compose_file, args.target_db, "SELECT count(*) FROM courses;")
    roles = run_psql(compose_file, args.target_db, "SELECT count(*) FROM roles;")
    contacts = run_psql(compose_file, args.target_db, "SELECT count(*) FROM emergency_contacts;")
    print(
        f"Restore verified on '{args.target_db}': tables={tables}, courses={courses}, "
        f"roles={roles}, emergency_contacts={contacts}"
    )

    if args.drop_after_verify and args.target_db != "cybershield":
        run_psql(compose_file, "postgres", f"DROP DATABASE IF EXISTS {args.target_db};")
        print(f"Dropped scratch database '{args.target_db}'.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
