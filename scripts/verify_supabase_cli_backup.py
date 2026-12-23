#!/usr/bin/env python3
"""Fail-closed structural checks for TIMOVO database exports."""
import re
import sys
from pathlib import Path


def read_sql(path):
    p = Path(path)
    if not p.is_file() or p.stat().st_size == 0:
        raise RuntimeError(f"Required export is missing or empty: {p.name}")
    return p.read_text(encoding="utf-8", errors="replace")


def main():
    if len(sys.argv) != 5:
        raise SystemExit("Usage: verify_supabase_cli_backup.py roles.sql schema.sql data.sql auth-users.sql")
    roles, schema, data, auth_users = (read_sql(p) for p in sys.argv[1:])
    if not re.search(r"(?im)^CREATE ROLE\\s+", roles):
        raise RuntimeError("Role export contains no CREATE ROLE statements")
    if not re.search(r"(?im)^CREATE (TABLE|FUNCTION|SEQUENCE|VIEW)\\s+", schema):
        raise RuntimeError("Schema export contains no expected database objects")
    # Supabase CLI excludes managed schemas, so Auth users are dumped separately
    # with pg_dump. The file contains password hashes and MFA-related secrets.
    if not re.search(r"(?im)^(COPY|INSERT INTO)\\s+auth\\.users\\b", auth_users):
        raise RuntimeError("Separate Auth export does not contain auth.users")
    if re.search(r"(?im)^(COPY|INSERT INTO)\\s+auth\\.", data):
        raise RuntimeError("Application data dump unexpectedly includes managed Auth schema")
    for label, sql in (("roles", roles), ("schema", schema), ("data", data), ("auth-users", auth_users)):
        if "\\x00" in sql:
            raise RuntimeError(f"{label} export contains invalid NUL bytes")
    print("Database exports verified: roles, schema, application data and separate auth.users.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Database backup verification failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
