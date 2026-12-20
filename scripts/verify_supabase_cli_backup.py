#!/usr/bin/env python3
"""Validate Supabase CLI roles/schema/data exports without printing SQL contents.

The supported platform-to-self-hosted dump flow excludes managed Auth/Storage
schema definitions from schema.sql but includes their table data in data.sql.
"""
import re
import sys
from pathlib import Path

REQUIRED_SCHEMA_TABLES = ("profiles", "bookings")
REQUIRED_DATA_TABLES = (
    "public.profiles",
    "public.bookings",
    "auth.users",
    "auth.identities",
    "auth.mfa_factors",
    "auth.refresh_tokens",
    "storage.buckets",
    "storage.objects",
)


def verify_cli_backup(roles_path, schema_path, data_path):
    paths = [Path(roles_path), Path(schema_path), Path(data_path)]
    for path in paths:
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError("A required Supabase CLI SQL export is missing or empty")

    schema = paths[1].read_text(encoding="utf-8", errors="replace")
    data = paths[2].read_text(encoding="utf-8", errors="replace")

    missing_schema = [
        table for table in REQUIRED_SCHEMA_TABLES
        if not re.search(
            r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\s+public\." + re.escape(table) + r"\b",
            schema,
        )
    ]
    if missing_schema:
        raise RuntimeError("Application schema export is missing required TIMOVO tables")

    missing_data = [
        table for table in REQUIRED_DATA_TABLES
        if not re.search(r"(?im)^COPY\s+" + re.escape(table) + r"\s*\(", data)
    ]
    if missing_data:
        raise RuntimeError("Data export is missing required TIMOVO, Auth, or Storage table data")

    if re.search(r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\s+(?:auth|storage)\.", schema):
        raise RuntimeError("Managed Auth/Storage schema DDL must not be copied from the source project")

    return tuple(path.stat().st_size for path in paths)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py ROLES.sql SCHEMA.sql DATA.sql")
    try:
        sizes = verify_cli_backup(*sys.argv[1:])
        print(
            "Supabase CLI backup verified: application schema plus required application, "
            "Auth, and Storage data sections; byte sizes " + ", ".join(str(size) for size in sizes) + "."
        )
    except Exception as exc:
        print("Supabase CLI backup verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
