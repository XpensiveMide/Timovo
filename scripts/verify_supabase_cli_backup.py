#!/usr/bin/env python3
"""Fail-closed structural checks for TIMOVO Supabase CLI database exports."""
import re
import sys
from pathlib import Path


def read_sql(path):
    p = Path(path)
    if not p.is_file() or p.stat().st_size == 0:
        raise RuntimeError(f"Required export is missing or empty: {p.name}")
    return p.read_text(encoding="utf-8", errors="replace")


def main():
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py roles.sql schema.sql data.sql")
    roles, schema, data = (read_sql(p) for p in sys.argv[1:])
    if not re.search(r"(?im)^CREATE ROLE\\s+", roles):
        raise RuntimeError("Role export contains no CREATE ROLE statements")
    if not re.search(r"(?im)^CREATE (TABLE|FUNCTION|SEQUENCE|VIEW)\\s+", schema):
        raise RuntimeError("Schema export contains no expected database objects")
    # Supabase's supported CLI data dump preserves Auth state such as password
    # hashes, MFA factor secrets and active refresh tokens. Do not replace it
    # with a raw pg_dump of auth.users alone.
    if not re.search(r"(?im)^(COPY|INSERT INTO)\\s+auth\\.users\\b", data):
        raise RuntimeError("CLI data export does not contain auth.users")
    if "\\x00" in roles or "\\x00" in schema or "\\x00" in data:
        raise RuntimeError("Database export contains invalid NUL bytes")
    print("Database exports verified: roles, schema, application data and Supabase Auth data.")
    

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Database backup verification failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
