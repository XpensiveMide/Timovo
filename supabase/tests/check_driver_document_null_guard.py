#!/usr/bin/env python3
"""Regression guard: driver document review triggers must reject NULL decisions."""
from pathlib import Path
import re

checks = {
    "supabase/migrations/202612100011_serialize_driver_document_review.sql":
        "public.guard_driver_document_expiry",
    "supabase/migrations/202612100013_admin_mfa_aal2_enforcement.sql":
        "public.guard_driver_document_expiry",
}
pattern = re.compile(
    r"create\\s+or\\s+replace\\s+function\\s+"
    r"public\\.guard_driver_document_expiry\\s*\\(.*?\\$function\\$(.*?)\\$function\\$\\s*;",
    re.IGNORECASE | re.DOTALL,
)
for filename, function_name in checks.items():
    source = Path(filename).read_text()
    matches = list(pattern.finditer(source))
    if not matches:
        raise SystemExit(f"Missing {function_name} in {filename}")
    body = re.sub(r"\\s+", " ", matches[-1].group(1)).lower()
    if not re.search(
        r"new\\.review_status\\s+is\\s+null\\s+or\\s+new\\.review_status\\s+not\\s+in\\s*\\(\\s*'approved'\\s*,\\s*'rejected'\\s*\\)",
        body,
    ):
        raise SystemExit(f"{filename}: NULL review_status is not explicitly rejected")
print("Both driver-document review triggers explicitly reject NULL decisions.")
