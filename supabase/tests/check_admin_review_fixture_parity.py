#!/usr/bin/env python3
"""Fail CI if the admin race fixture's review RPC drifts from the migration."""
from pathlib import Path
import re
import sys

migration = Path("supabase/migrations/202612100013_admin_mfa_aal2_enforcement.sql").read_text()
fixture = Path("supabase/tests/admin_review_vehicle_edit_race_setup.sql").read_text()
pattern = re.compile(
    r"create\s+or\s+replace\s+function\s+public\.admin_review_vehicle\s*\(.*?\$function\$\s*;",
    re.IGNORECASE | re.DOTALL,
)

def normalized(source: str) -> str:
    match = pattern.search(source)
    if not match:
        raise SystemExit("Could not find public.admin_review_vehicle() definition")
    return re.sub(r"\s+", "", match.group(0))

if normalized(migration) != normalized(fixture):
    print("Admin vehicle-review fixture differs from migration 202612100013.")
    sys.exit(1)

print("Admin vehicle-review fixture matches migration function body.")
