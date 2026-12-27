#!/usr/bin/env python3
"""Source-level security regression checks for TIMOVO's pickup PIN trip lifecycle.

These checks complement (but do not replace) database integration and real-device tests.
"""
from pathlib import Path
import re

MIGRATION = Path("supabase/migrations/20261214060000_trip_pickup_verification_pin.sql")
source = MIGRATION.read_text(encoding="utf-8")
sql = re.sub(r"\s+", " ", source).lower()

required = {
    "pickup codes are six digits":
        r"pickup_code text not null check \(pickup_code ~ '\^\[0-9\]\{6\}\$'",
    "pickup-code records are inaccessible to client roles":
        r"revoke all on table private\.timovo_booking_pickup_codes from public, anon, authenticated",
    "only the assigned passenger can retrieve the code":
        r"and b\.customer_id = v_user and c\.customer_id = v_user and c\.driver_id = b\.driver_id",
    "only accepted or arrived trips expose the code":
        r"and b\.status in \('accepted','arrived'\)",
    "only the assigned driver can update the trip":
        r"v_booking\.driver_id is distinct from v_driver_id",
    "trip transitions are state-gated":
        r"p_next_status = 'arrived' and v_booking\.status <> 'accepted'.*?"
        r"p_next_status = 'in_progress' and v_booking\.status <> 'arrived'.*?"
        r"p_next_status = 'completed' and v_booking\.status <> 'in_progress'",
    "starting a trip requires a six-digit code":
        r"p_pickup_code is null or p_pickup_code !~ '\^\[0-9\]\{6\}\$'",
    "five failed attempts trigger a timed lock":
        r"v_attempts >= 5 then pg_catalog\.now\(\) \+ interval '15 minutes'",
    "a verified code cannot be reused":
        r"if v_pickup\.verified_at is not null then",
    "driver approval and current licence are rechecked":
        r"v_driver\.verification_status <> 'approved'.*?public\.driver_has_current_license\(v_driver_id\)",
    "vehicle approval and current documents are rechecked":
        r"v\.verification_status = 'approved'.*?public\.vehicle_has_current_documents\(v\.id\)",
    "completed and cancelled trips delete pickup codes":
        r"if new\.status in \('completed','cancelled'\) then delete from private\.timovo_booking_pickup_codes",
}

for label, pattern in required.items():
    if not re.search(pattern, sql, re.DOTALL):
        raise SystemExit(f"FAIL: {label}")

print(f"PASS: {len(required)} pickup-PIN and trip-lifecycle security invariants verified.")
print("NOTE: Database integration and passenger/driver real-device tests remain required.")
