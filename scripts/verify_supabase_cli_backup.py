#!/usr/bin/env python3
"""Validate only the application-schema/data portions emitted by Supabase CLI.

Supabase CLI database dumps exclude managed schemas such as auth and storage.
Auth account migration is a separate recovery operation and must never be
inferred from the application data dump.
"""
import re
import sys
from pathlib import Path

REQUIRED_SCHEMA_TABLES = ("profiles", "bookings")
REQUIRED_DATA_TABLES = ("public.profiles", "public.bookings")


def verify_cli_backup(roles_path, schema_path, data_path):
    paths = [Path(roles_path), Path(schema_path), Path(data_path)]
    for path in paths:
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError("A required Supabase CLI SQL export is missing or empty")

    roles, schema, data = [
        path.read_text(encoding="utf-8", errors="replace") for path in paths
    ]
    if not re.search(r"(?im)^CREATE ROLE\\s+", roles):
        raise RuntimeError("Role-only export contains no role definitions")

    missing_schema = [
        table for table in REQUIRED_SCHEMA_TABLES
        if not re.search(
            r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\\s+public\\." + re.escape(table) + r"\\b",
            schema,
        )
    ]
    if missing_schema:
        raise RuntimeError("Application schema export is missing required TIMOVO tables")

    missing_data = [
        table for table in REQUIRED_DATA_TABLES
        if not re.search(r"(?im)^COPY\\s+" + re.escape(table) + r"\\s*\\(", data)
    ]
    if missing_data:
        raise RuntimeError("Application data export is missing required TIMOVO table data")

    if re.search(r"(?im)^(?:CREATE TABLE|COPY)\\s+auth\\.", schema + "\\n" + data):
        raise RuntimeError("Managed Auth records or DDL must be handled by a separate supported recovery path")
    if re.search(r"(?im)^(?:CREATE TABLE|COPY)\\s+storage\\.", schema + "\\n" + data):
        raise RuntimeError("Managed Storage records or DDL must be handled by a separate recovery path")

    return tuple(path.stat().st_size for path in paths)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py ROLES.sql SCHEMA.sql DATA.sql")
    try:
        sizes = verify_cli_backup(*sys.argv[1:])
        print(
            "Supabase CLI application export verified; roles, public schema and public data checked. "
            "Auth and Storage are intentionally verified separately; byte sizes "
            + ", ".join(str(size) for size in sizes) + "."
        )
    except Exception as exc:
        print("Supabase CLI backup verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
