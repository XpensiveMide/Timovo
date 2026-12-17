#!/usr/bin/env python3
"""Inspect a PostgreSQL custom-format dump without restoring or changing a database."""
import subprocess
import sys
from pathlib import Path


def verify_dump(path, runner=subprocess.run):
    archive = Path(path)
    if not archive.is_file() or archive.stat().st_size < 5:
        raise RuntimeError("Database dump is missing or empty")
    with archive.open("rb") as stream:
        if stream.read(5) != b"PGDMP":
            raise RuntimeError("Database dump is not PostgreSQL custom format")
    result = runner(
        ["pg_restore", "--list", str(archive)],
        check=False, capture_output=True, text=True, timeout=120
    )
    if result.returncode != 0:
        raise RuntimeError("pg_restore could not read the database archive")
    lines = [
        line for line in result.stdout.splitlines()
        if line.strip() and not line.lstrip().startswith(";")
    ]
    if not lines:
        raise RuntimeError("Database archive contains no restorable entries")
    return len(lines)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: verify_database_backup.py DATABASE.dump")
    try:
        count = verify_dump(sys.argv[1])
        print("Database archive verified: " + str(count) + " restorable entries; no restore performed.")
    except Exception as exc:
        print("Database archive verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
