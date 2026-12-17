#!/usr/bin/env python3
"""Validate Supabase CLI roles/schema/data SQL exports without printing SQL contents."""
import sys
from pathlib import Path

REQUIRED_SCHEMA_MARKERS = (
    "CREATE TABLE public.profiles",
    "CREATE TABLE public.bookings",
)
REQUIRED_DATA_MARKERS = (
    "COPY public.profiles (",
    "COPY public.bookings (",
    "COPY auth.users (",
    "COPY auth.identities (",
)


def verify_cli_backup(roles_path, schema_path, data_path):
    paths = [Path(roles_path), Path(schema_path), Path(data_path)]
    for path in paths:
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError("A required Supabase CLI SQL export is missing or empty")

    schema = paths[1].read_text(encoding="utf-8", errors="replace")
    data = paths[2].read_text(encoding="utf-8", errors="replace")

    missing_schema = [marker for marker in REQUIRED_SCHEMA_MARKERS if marker not in schema]
    if missing_schema:
        raise RuntimeError("Application schema export is missing required TIMOVO tables")

    missing_data = [marker for marker in REQUIRED_DATA_MARKERS if marker not in data]
    if missing_data:
        raise RuntimeError("Data export is missing required application or Auth table data")

    if "CREATE TABLE auth.users" in schema or "CREATE TABLE auth.identities" in schema:
        raise RuntimeError("Managed Auth schema DDL must not be copied from the source project")

    return tuple(path.stat().st_size for path in paths)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py ROLES.sql SCHEMA.sql DATA.sql")
    try:
        sizes = verify_cli_backup(*sys.argv[1:])
        print("Supabase CLI backup verified: roles, application schema, application/Auth data; byte sizes " +
              ", ".join(str(size) for size in sizes) + ".")
    except Exception as exc:
        print("Supabase CLI backup verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
