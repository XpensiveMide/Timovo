#!/usr/bin/env python3
"""Fail-closed structural checks for the three Supabase CLI backup exports."""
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
    if not re.search(r"(?im)^CREATE ROLE\s+", roles):
        raise RuntimeError("Role export contains no CREATE ROLE statements")
    if not re.search(r"(?im)^CREATE (TABLE|FUNCTION|SEQUENCE|VIEW)\s+", schema):
        raise RuntimeError("Schema export contains no expected database objects")
    # Supabase's supported CLI backup data dump includes auth.users. This table
    # contains password hashes and other highly sensitive authentication state.
    if not re.search(r"(?im)^(COPY|INSERT INTO)\s+auth\.users\b", data):
        raise RuntimeError("Data export does not contain auth.users; refusing incomplete backup")
    if not re.search(r"(?im)^(COPY|INSERT INTO)\s+public\.", data):
        raise RuntimeError("Data export does not contain application public-schema records")
    for label, sql in (("roles", roles), ("schema", schema), ("data", data)):
        if "\x00" in sql:
            raise RuntimeError(f"{label} export contains invalid NUL bytes")
    print("Supabase CLI exports passed structural checks (roles, schema, auth.users, authentication data).")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Supabase backup verification failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
