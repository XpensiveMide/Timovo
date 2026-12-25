#!/usr/bin/env python3
"""Export Supabase Auth schema data with pg_dump for isolated recovery testing.

This is a data-only export of the managed auth schema. It must be encrypted
immediately and restored only into a compatible isolated Supabase project.
"""
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import parse_qs, unquote, urlparse

URI_PATTERN = re.compile(r"^(?:postgres|postgresql)://")


class AuthExportError(RuntimeError):
    pass


def postgres_environment(database_url: str) -> dict:
    if not URI_PATTERN.match(database_url or ""):
        raise AuthExportError("A PostgreSQL connection URI is required")
    parsed = urlparse(database_url)
    if not parsed.hostname or not parsed.path.lstrip("/"):
        raise AuthExportError("PostgreSQL connection URI is incomplete")
    env = os.environ.copy()
    env.update({
        "PGHOST": parsed.hostname,
        "PGPORT": str(parsed.port or 5432),
        "PGUSER": unquote(parsed.username or "postgres"),
        "PGPASSWORD": unquote(parsed.password or ""),
        "PGDATABASE": unquote(parsed.path.lstrip("/")),
        "PGSSLMODE": parse_qs(parsed.query).get("sslmode", ["require"])[0],
        "PGCONNECT_TIMEOUT": "15",
    })
    return env


def export_auth_data(output_path: Path, database_url: str, runner=subprocess.run) -> int:
    env = postgres_environment(database_url)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        runner(
            [
                "pg_dump",
                "--data-only",
                "--schema=auth",
                "--no-owner",
                "--no-privileges",
                "--format=plain",
                "--file",
                str(output_path),
            ],
            check=True,
            capture_output=True,
            text=True,
            env=env,
            timeout=900,
        )
    except (OSError, subprocess.SubprocessError):
        raise AuthExportError("Supabase Auth data export failed") from None
    if not output_path.is_file() or output_path.stat().st_size == 0:
        raise AuthExportError("Supabase Auth data export is empty")
    return output_path.stat().st_size


def main(argv=None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1:
        print("Usage: backup_supabase_auth_data.py OUTPUT.sql", file=sys.stderr)
        return 2
    database_url = os.environ.get("TIMOVO_BACKUP_DB_URL", "")
    try:
        size = export_auth_data(Path(args[0]), database_url)
    except AuthExportError as exc:
        print(f"Supabase Auth data export failed: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: separate Supabase Auth data export created ({size} bytes); encrypt before storage.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
