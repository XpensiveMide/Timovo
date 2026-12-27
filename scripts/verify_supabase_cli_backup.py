#!/usr/bin/env python3
"""Validate Supabase CLI roles/schema/data exports and managed-schema data.

The schema dump excludes managed Auth/Storage definitions, while the data-only
dump includes Auth account records and Storage metadata. Storage object bytes
are exported separately.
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
    "auth.sessions",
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

    schema_tables = set(re.findall(
        r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\s+public\.([a-zA-Z_][a-zA-Z0-9_]*)\b",
        schema,
    ))
    required_data_tables = set(REQUIRED_DATA_TABLES) | {
        "public." + table for table in schema_tables
    }
    missing_data = [
        table for table in sorted(required_data_tables)
        if not re.search(r"(?im)^COPY\s+" + re.escape(table) + r"\s*\(", data)
    ]
    if missing_data:
        raise RuntimeError("Application data export is missing required TIMOVO table data")

    if re.search(r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\s+(?:auth|storage)\.", schema):
        raise RuntimeError("Managed Auth/Storage schema DDL must not be copied from the source project")
    excluded_storage_tables = ("storage.buckets_vectors", "storage.vector_indexes", "storage.buckets_analytics")
    for table in excluded_storage_tables:
        if re.search(r"(?im)^COPY\s+" + re.escape(table) + r"\s*\(", data):
            raise RuntimeError("Unsupported Storage analytics/vector table data was not excluded")

    return tuple(path.stat().st_size for path in paths)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py ROLES.sql SCHEMA.sql DATA.sql")
    try:
        sizes = verify_cli_backup(*sys.argv[1:])
        print("CLI dump verified: application data, Auth account records, and Storage metadata are present; Storage object bytes are archived separately. Byte sizes: " +
              ", ".join(str(size) for size in sizes) + ".")
    except Exception as exc:
        print("Supabase CLI backup verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
