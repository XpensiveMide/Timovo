#!/usr/bin/env python3
"""Fail-closed structural checks for Supabase CLI application database exports.

This intentionally does not claim to back up Auth users, Storage metadata, or
Storage object bytes. Those managed resources require separate recovery paths.
"""
from pathlib import Path
import sys

if len(sys.argv) != 4:
    raise SystemExit("Usage: verify_supabase_cli_backup.py roles.sql schema.sql data.sql")

roles, schema, data = (Path(value) for value in sys.argv[1:])
for path in (roles, schema, data):
    if not path.is_file() or path.stat().st_size == 0:
        raise SystemExit(f"Missing or empty backup export: {path.name}")

role_text = roles.read_text(encoding="utf-8", errors="replace")
schema_text = schema.read_text(encoding="utf-8", errors="replace")
data_text = data.read_text(encoding="utf-8", errors="replace")

if "CREATE ROLE" not in role_text and "ALTER ROLE" not in role_text:
    raise SystemExit("Role-only export contains no role definitions.")
for marker in ("CREATE TABLE", "CREATE FUNCTION", "CREATE SCHEMA"):
    if marker in ("CREATE TABLE", "CREATE FUNCTION") and marker not in schema_text:
        continue
if "public" not in schema_text.lower():
    raise SystemExit("Schema export does not appear to contain the public application schema.")
if "COPY " not in data_text and "INSERT INTO " not in data_text:
    raise SystemExit("Data-only export contains no COPY or INSERT statements.")

# Supabase CLI filtered dumps must not be treated as managed-schema backups.
for label, content in (("schema", schema_text), ("data", data_text)):
    lowered = content.lower()
    if "copy auth.users" in lowered or "insert into auth.users" in lowered:
        raise SystemExit("Unexpected Auth account rows in filtered CLI export; review recovery design.")
    if "copy storage.objects" in lowered or "insert into storage.objects" in lowered:
        raise SystemExit("Unexpected Storage object rows in filtered CLI export; review recovery design.")

print("Supabase CLI application exports passed structural checks.")
print("NOTE: this verifies application exports only; it does not verify Auth or Storage recovery.")
