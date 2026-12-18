#!/usr/bin/env python3
"""Report known duplicate Supabase migration versions without renaming files.

This is an inventory guard, not a migration repair. Known collisions remain
visible as GitHub warnings until their dependency-aware reconciliation is
reviewed and approved.
"""
from collections import defaultdict
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
MIGRATIONS = ROOT / "supabase" / "migrations"
VERSION = re.compile(r"^(\d{14})_(.+)\.sql$")

# Exact known collisions reviewed on 2026-12-18. Keep this manifest in sync
# with the dependency analysis; do not resolve collisions by filename sorting.
EXPECTED = {
    "20261214120000": {
        "harden_intercity_booking_routes.sql",
        "move_vehicle_storage_upload_guard_into_private_schema.sql",
        "prevent_duplicate_open_paystack_attempts.sql",
    },
    "20261214130000": {
        "enforce_scheduled_dispatch_window_during_negotiation.sql",
        "fix_refund_selection_after_failed_retry.sql",
        "optimize_verified_driver_discovery_indexes.sql",
    },
    "20261214133000": {
        "index_support_and_refund_foreign_keys.sql",
        "require_fresh_driver_presence_for_dispatch.sql",
    },
    "20261214140000": {
        "enforce_one_active_trip_per_driver.sql",
        "remove_duplicate_driver_offer_notifications.sql",
        "restrict_internal_verification_helpers.sql",
    },
    "20261214150000": {
        "exclude_busy_drivers_from_nearby_matching.sql",
        "prevent_approval_of_superseded_driver_documents.sql",
        "throttle_driver_trip_location_writes.sql",
    },
    "20261214160000": {
        "harden_admin_safety_report_review_concurrency.sql",
        "queue_refund_for_payment_after_cancellation.sql",
        "revalidate_driver_eligibility_when_countering_fares.sql",
    },
}


def main() -> int:
    if not MIGRATIONS.is_dir():
        print(f"Migration directory not found: {MIGRATIONS}", file=sys.stderr)
        return 2

    groups = defaultdict(list)
    malformed = []
    for path in sorted(MIGRATIONS.glob("*.sql")):
        match = VERSION.match(path.name)
        if not match:
            malformed.append(path.name)
            continue
        groups[match.group(1)].append(match.group(2) + ".sql")

    actual = {
        version: set(names)
        for version, names in groups.items()
        if len(names) > 1
    }

    if malformed:
        print("::error::Migration filenames must start with a 14-digit version: "
              + ", ".join(malformed))
        return 1

    if actual != EXPECTED:
        missing = sorted(set(EXPECTED) - set(actual))
        unexpected = sorted(set(actual) - set(EXPECTED))
        changed = sorted(
            version for version in set(actual) & set(EXPECTED)
            if actual[version] != EXPECTED[version]
        )
        print("::error::Duplicate migration inventory changed; update and review "
              "the dependency manifest before proceeding.")
        if missing:
            print("No longer duplicated: " + ", ".join(missing))
        if unexpected:
            print("New duplicate versions: " + ", ".join(unexpected))
        for version in changed:
            print(f"{version}: expected {sorted(EXPECTED[version])}; "
                  f"found {sorted(actual[version])}")
        return 1

    total = sum(len(names) for names in actual.values())
    print(f"Scanned {len(list(MIGRATIONS.glob('*.sql')))} SQL migrations.")
    print(f"Known unresolved collisions: {len(actual)} timestamp groups, "
          f"{total} files.")
    for version in sorted(actual):
        names = ", ".join(sorted(actual[version]))
        print(f"::warning::Duplicate migration version {version}: {names}")
    print("No migration files were renamed or modified. These warnings are "
          "intentional until dependency-aware version reconciliation is approved.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
