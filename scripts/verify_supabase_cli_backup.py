#!/usr/bin/env python3
"""Fail-closed validation of the TIMOVO Supabase CLI export bundle.

Supabase's current CLI reference says managed schemas (including auth and
storage) are excluded, while its platform restore guide describes Auth data
in the data dump. Until the exact pinned CLI artifact is tested, this verifier
accepts application data only and rejects managed-schema data sections rather
than claiming they are safely backed up.
"""
import re
import sys
from pathlib import Path

# Reconcile this inventory whenever a production migration adds/removes a table.
REQUIRED_SCHEMA_TABLES = ["profiles","drivers","vehicles","bookings","driver_offers","trip_updates","service_cities","admin_users","notifications","driver_locations","trip_messages","driver_verification_documents","trip_safety_reports","trip_reviews","trip_payment_attempts","driver_recruitment_followups","vehicle_verification_documents","timovo_account_consents","timovo_communication_preferences","timovo_privacy_requests","driver_presence","driver_offer_private_terms","trip_refund_requests","support_cases","support_case_messages"]
REQUIRED_DATA_TABLES = tuple("public." + name for name in REQUIRED_SCHEMA_TABLES)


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
        raise RuntimeError("Data export is missing required TIMOVO application table data")

    if re.search(r"(?im)^CREATE TABLE(?: IF NOT EXISTS)?\s+(?:auth|storage)\.", schema):
        raise RuntimeError("Managed Auth/Storage schema DDL must not be copied from the source project")

    if re.search(r"(?im)^COPY\s+(?:auth|storage)\.", data):
        raise RuntimeError("Managed Auth/Storage data export is unverified; backup validation fails closed")

    return tuple(path.stat().st_size for path in paths)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_supabase_cli_backup.py ROLES.sql SCHEMA.sql DATA.sql")
    try:
        sizes = verify_cli_backup(*sys.argv[1:])
        print(
            "Supabase CLI application export structure verified; Auth and Storage "
            "recovery remains unverified; byte sizes " + ", ".join(str(size) for size in sizes) + "."
        )
    except Exception as exc:
        print("Supabase CLI backup verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
