#!/usr/bin/env python3
"""Ensure the PostgreSQL driver-document fixture uses the actual migration trigger body."""
from pathlib import Path
import re

pattern = re.compile(
    r"create\s+or\s+replace\s+function\s+public\.guard_driver_document_expiry\s*\(.*?\$function\$(.*?)\$function\$\s*;",
    re.IGNORECASE | re.DOTALL,
)

def body(path: str) -> str:
    matches = list(pattern.finditer(Path(path).read_text()))
    if not matches:
        raise SystemExit(f"Missing public.guard_driver_document_expiry() in {path}")
    return re.sub(r"\s+", "", matches[-1].group(1)).lower()

migration = body("supabase/migrations/202612100013_admin_mfa_aal2_enforcement.sql")
fixture = body("supabase/tests/vehicle_document_review_setup.sql")
if migration != fixture:
    raise SystemExit("Driver-document trigger fixture differs from migration 202612100013.")
if "new.review_statusisnullornew.review_statusnotin('approved','rejected')" not in migration:
    raise SystemExit("Migration driver-document trigger does not explicitly reject NULL review_status.")
print("Driver-document trigger fixture matches migration and rejects NULL review decisions.")
