import assert from 'node:assert/strict';
import { readdir } from 'node:fs/promises';
import path from 'node:path';

const migrationDir = path.resolve('supabase/migrations');
const files = (await readdir(migrationDir))
  .filter((name) => name.endsWith('.sql'))
  .sort();

const groups = new Map();
for (const file of files) {
  const match = /^((?:\\d{12}|\\d{14}))_/.exec(file);
  assert.ok(match, `Migration filename has no 12- or 14-digit version prefix: ${file}`);
  const version = match[1];
  groups.set(version, [...(groups.get(version) ?? []), file]);
}

const actual = Object.fromEntries(
  [...groups.entries()]
    .filter(([, names]) => names.length > 1)
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([version, names]) => [version, names.sort()]),
);

// Temporary, exact debt register. Do not add entries to silence new collisions.
// Each group must be deliberately resolved after migration-effect and dependency review.
const knownDebt = {
  '20261214120000': [
    '20261214120000_harden_intercity_booking_routes.sql',
    '20261214120000_move_vehicle_storage_upload_guard_into_private_schema.sql',
    '20261214120000_prevent_duplicate_open_paystack_attempts.sql',
  ],
  '20261214130000': [
    '20261214130000_enforce_scheduled_dispatch_window_during_negotiation.sql',
    '20261214130000_fix_refund_selection_after_failed_retry.sql',
    '20261214130000_optimize_verified_driver_discovery_indexes.sql',
  ],
  '20261214133000': [
    '20261214133000_index_support_and_refund_foreign_keys.sql',
    '20261214133000_require_fresh_driver_presence_for_dispatch.sql',
  ],
  '20261214140000': [
    '20261214140000_enforce_one_active_trip_per_driver.sql',
    '20261214140000_remove_duplicate_driver_offer_notifications.sql',
    '20261214140000_restrict_internal_verification_helpers.sql',
  ],
  '20261214150000': [
    '20261214150000_exclude_busy_drivers_from_nearby_matching.sql',
    '20261214150000_prevent_approval_of_superseded_driver_documents.sql',
    '20261214150000_throttle_driver_trip_location_writes.sql',
  ],
  '20261214160000': [
    '20261214160000_harden_admin_safety_report_review_concurrency.sql',
    '20261214160000_queue_refund_for_payment_after_cancellation.sql',
    '20261214160000_revalidate_driver_eligibility_when_countering_fares.sql',
  ],
  '20261214170000': [
    '20261214170000_bound_driver_and_passenger_fares_to_supported_ngn_range.sql',
    '20261214170000_prefer_captured_payment_in_driver_trip_summary.sql',
  ],
  '20261215170000': [
    '20261215170000_add_transactional_dispatch_offer_notifications.sql',
    '20261215170000_notify_driver_offer_negotiation_changes.sql',
  ],
  '20261223031000': [
    '20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql',
    '20261223031000_classify_assigned_trip_cancellation_actor.sql',
  ],
  '20261223032000': [
    '20261223032000_normalize_driver_cancellation_actor_classification.sql',
    '20261223032000_require_admin_mfa_for_driver_protection_reviews.sql',
  ],
  '20261223040500': [
    '20261223040500_fairfare_readiness_fuel_coverage_gaps.sql',
    '20261223040500_fix_declined_compensation_amount.sql',
  ],
  '20261223043500': [
    '20261223043500_reconcile_reversed_driver_transfers.sql',
    '20261223043500_support_case_audit_and_admin_triage.sql',
  ],
  '20261223045500': [
    '20261223045500_driver_payout_transfer_initiation_claim.sql',
    '20261223045500_fairfare_motorcycle_parcel_cost_components.sql',
  ],
};

assert.deepEqual(
  actual,
  knownDebt,
  [
    'Migration version collisions changed.',
    'Resolve the existing duplicate prefixes deliberately; do not expand this allowlist to hide new collisions.',
    'Actual collision groups:',
    JSON.stringify(actual, null, 2),
  ].join('\n'),
);

console.log(`Checked ${files.length} SQL migrations: no new migration-version collisions.`);
console.log(`Known release debt remains: ${Object.keys(actual).length} duplicate versions across ${Object.values(actual).reduce((n, names) => n + names.length, 0)} files.`);
