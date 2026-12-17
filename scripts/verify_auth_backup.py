#!/usr/bin/env python3
"""Verify a data-only PostgreSQL archive contains the core Supabase Auth account tables."""
import subprocess
import sys
from pathlib import Path


REQUIRED_AUTH_TABLES = ("users", "identities")


def verify_auth_dump(path, runner=subprocess.run):
    archive = Path(path)
    if not archive.is_file() or archive.stat().st_size < 5:
        raise RuntimeError("Auth data archive is missing or empty")
    with archive.open("rb") as stream:
        if stream.read(5) != b"PGDMP":
            raise RuntimeError("Auth data archive is not PostgreSQL custom format")
    result = runner(
        ["pg_restore", "--list", str(archive)],
        check=False, capture_output=True, text=True, timeout=120
    )
    if result.returncode != 0:
        raise RuntimeError("pg_restore could not read the Auth data archive")
    entries = [
        line for line in result.stdout.splitlines()
        if line.strip() and not line.lstrip().startswith(";")
    ]
    missing = [
        table for table in REQUIRED_AUTH_TABLES
        if not any(
            "TABLE DATA auth " + table in line
            for line in entries
        )
    ]
    if missing:
        raise RuntimeError("Auth data archive is missing required account tables")
    return len(entries)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: verify_auth_backup.py AUTH-DATA.dump")
    try:
        count = verify_auth_dump(sys.argv[1])
        print("Auth data archive verified: core account tables present; " + str(count) + " entries.")
    except Exception as exc:
        print("Auth data archive verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
