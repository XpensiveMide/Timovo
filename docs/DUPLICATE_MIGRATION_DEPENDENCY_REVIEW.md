# TIMOVO duplicate migration dependency review

Reviewed against the 17 SQL files sharing six timestamps on `feature/role-private-ai` (18 December 2026).

## Scope and safety

This is a source-level dependency review, not permission to rename, reorder, or apply migrations. The six timestamp groups contain 17 distinct files. No migration file is changed here. The repository's production migration ledger must be reconciled before any version renumbering; never rewrite a version already applied in production.

## Per-file dependency and validation map

| Timestamp / migration | Objects changed | Prerequisites to verify in the replay baseline | Required validation |
|---|---|---|---|
| 20261214120000 `harden_intercity_booking_routes` | Adds and validates a CHECK constraint on `public.bookings` | `journey_type`, `destination_city`, `destination_state`, `city`, and `state` columns; historical intercity rows must satisfy the rule | Count rows that would violate the check before applying; verify local bookings remain unaffected |
| 20261214120000 `move_vehicle_storage_upload_guard_into_private_schema` | Creates private upload predicate, changes Storage INSERT policy, drops public helper | `private` schema; `vehicles`, `drivers`, `admin_users`; Storage bucket/policy objects; authenticated role | Verify only the owning non-admin driver can upload to the correct vehicle path; verify anon/admin/other-driver denial and helper grants |
| 20261214120000 `prevent_duplicate_open_paystack_attempts` | Partial unique index on open Paystack attempts | `trip_payment_attempts(booking_id, provider, status)` | Detect duplicate created/pending Paystack attempts per booking before index creation; test failed/succeeded attempts do not block a new attempt |
| 20261214130000 `enforce_scheduled_dispatch_window_during_negotiation` | Replaces passenger and driver counteroffer RPCs | `driver_offers`, `bookings`, private fare terms, driver/profile eligibility helpers | Test expired, too-early scheduled, in-window and local bookings; note these legacy negotiation RPCs are superseded by later strict driver-set-fare policy |
| 20261214130000 `fix_refund_selection_after_failed_retry` | Replaces passenger refund-request RPC | `trip_payment_attempts`, `trip_refund_requests`, booking/payment foreign keys and refund uniqueness rules | A newer failed checkout must not hide an earlier successful refundable payment; test partial refund balance and duplicate open request |
| 20261214130000 `optimize_verified_driver_discovery_indexes` | Adds driver, service-area and approved-vehicle indexes | `drivers`, `service_cities`, `vehicles` and the indexed columns/predicates | Confirm index creation on the captured baseline and query plans; no behavior change expected |
| 20261214133000 `index_support_and_refund_foreign_keys` | Adds four support/refund lookup indexes | `support_case_messages`, `support_cases`, `trip_refund_requests` and referenced columns | Confirm tables/columns exist and indexes are created; no data mutation expected |
| 20261214133000 `require_fresh_driver_presence_for_dispatch` | Replaces passenger acceptance and driver counteroffer-response RPCs | `driver_presence`, `service_cities`, `vehicles`, driver eligibility helpers, booking/offer fields | Test fresh vs stale/missing coordinates, busy drivers, city eligibility, approved vehicle and licence; final fare behavior must be checked against later strict-fare migrations |
| 20261214140000 `enforce_one_active_trip_per_driver` | Partial unique index on active assigned trips | `bookings(driver_id,status)` | Before creation, detect drivers with multiple accepted/arrived/in-progress bookings; verify one active trip per driver under concurrent assignment |
| 20261214140000 `remove_duplicate_driver_offer_notifications` | Drops two legacy offer notification triggers if present | `driver_offers` and the named legacy triggers; the comprehensive replacement notification trigger must already exist | Confirm the replacement trigger covers create, decline, accept and other supported events before dropping either legacy trigger |
| 20261214140000 `restrict_internal_verification_helpers` | Revokes direct execution of two verification helper functions from app roles | Exact helper signatures must exist; dependent security-definer RPCs must execute as an owner that retains permission | Verify direct authenticated/anon calls are denied while intended security-definer callers still work; inspect function owners and all invoker callers |
| 20261214150000 `exclude_busy_drivers_from_nearby_matching` | Replaces nearby-driver discovery RPC | Driver presence, drivers/profiles/vehicles, service areas, bookings, verification helper functions | Verify busy drivers are excluded; confirm customer-only authorization, fresh location, radius/category bounds and no private identifiers in result |
| 20261214150000 `prevent_approval_of_superseded_driver_documents` | Replaces admin document-review RPC | `driver_verification_documents`, `drivers`, `admin_users`, active bookings, MFA assertion helper | Test older-vs-newer document submissions, expiry, active-trip rejection safeguards, admin MFA and audit behavior |
| 20261214150000 `throttle_driver_trip_location_writes` | Creates private write-guard table and trigger function | `private` schema, `bookings`, `auth.users`, driver presence trigger target and roles | Verify own-driver/active-trip/approved-driver checks, 3-second throttle, cascade cleanup and no direct app-role access to guard table |
| 20261214160000 `harden_admin_safety_report_review_concurrency` | Replaces safety-report admin review RPC | `trip_safety_reports`, `notifications`, `admin_users`, MFA assertion helper | Test admin MFA, non-admin denial, row-lock behavior, valid status transitions and notification only on actual status change |
| 20261214160000 `queue_refund_for_payment_after_cancellation` | Replaces verified Paystack success reconciliation RPC | Payment attempts, bookings, refund requests, service-role claim and refund uniqueness constraints | Verify booking-then-payment lock order, callback service-role-only grant, late payment on cancelled booking queues review but never calls provider refund |
| 20261214160000 `revalidate_driver_eligibility_when_countering_fares` | Replaces legacy driver counteroffer RPC | Driver presence, service cities, vehicle/document/license helpers, offer private terms | Test stale presence, active trip, changed city, revoked licence/document and vehicle mismatch; later strict-fare policy must keep this legacy RPC inaccessible |

## Ordering conclusions

1. Siblings sharing a timestamp touch separate primary objects in the reviewed source, so there is no obvious direct sibling-to-sibling ordering requirement. That does **not** prove they can be blindly replayed: each still depends on the captured baseline and historical trigger/function state.
2. The 14 December counteroffer RPC replacements are historical intermediate definitions. Later branch migrations establish the product rule: one final driver-set fare, passenger accept/decline only. The final replay must verify those later definitions and grants win; do not restore counteroffers.
3. The helper-function revokes at 14:00 must be tested together with every caller. Security-definer ownership may preserve intended internal calls, but that must be confirmed from the actual owners and function definitions rather than assumed.
4. The notification-trigger drops at 14:00 require proof that the comprehensive replacement trigger exists and covers the needed events before the drops are considered safe.
5. The unique indexes at 14:00 and 12:00 can fail on existing duplicate rows. Preflight duplicate queries are mandatory against the isolated schema baseline.
6. The 16:00 Paystack callback must remain service-role-only and preserve booking-before-payment row locking. No real Paystack calls or automatic refunds are part of this migration review.

## Release gate

Before proposing unique migration versions or replay order:

- Capture the exact current branch migration file list and exact read-only production migration ledger.
- Map each file to whether its version is already applied, genuinely unapplied, or represented by a later consolidated production migration.
- Run the duplicate-row preflight checks for the partial unique indexes.
- Verify helper-function owners/callers and replacement notification trigger definitions.
- Reconcile the later strict-fare RPC definitions and grants after all historical intermediate replacements.
- Replay the explicitly approved final sequence on a disposable Supabase stack and run behavioral, ACL, trigger and concurrency tests.
- Review the generated migration mapping and SQL diff before any production approval.

The targeted replay workflow is not a full replay of all 120 branch migrations and must not be described as one. No production database, migration ledger, Auth setting, payment configuration, or deployment is changed by this review.


## Read-only Production reconciliation (18 December 2026)

The live Supabase migration registry was queried again. It contains **169 applied versions**; the latest is `20261216044008_lock_accepted_booking_driver_vehicle_and_fare`.

### Exact migration-name matches

Fourteen of the 17 duplicate-group migration names already exist in the Production ledger under unique versions:

| Migration name | Applied Production version |
|---|---:|
| `harden_intercity_booking_routes` | `20261214103119` |
| `move_vehicle_storage_upload_guard_into_private_schema` | `20261214050349` |
| `prevent_duplicate_open_paystack_attempts` | `20261214073542` |
| `enforce_scheduled_dispatch_window_during_negotiation` | `20261214114430` |
| `fix_refund_selection_after_failed_retry` | `20261214073713` |
| `optimize_verified_driver_discovery_indexes` | `20261214060141` |
| `index_support_and_refund_foreign_keys` | `20261214123511` |
| `require_fresh_driver_presence_for_dispatch` | `20261214114607` |
| `remove_duplicate_driver_offer_notifications` | `20261214123622` |
| `prevent_approval_of_superseded_driver_documents` | `20261214125852` |
| `throttle_driver_trip_location_writes` | `20261214060515` |
| `harden_admin_safety_report_review_concurrency` | `20261214060632` |
| `queue_refund_for_payment_after_cancellation` | `20261214194327` |
| `revalidate_driver_eligibility_when_countering_fares` | `20261214133419` |

### Three files without an exact ledger-name match

The following three names do not appear in the applied migration registry under those exact names. A read-only Production catalog query confirms that their intended database effects are already present:

- `enforce_one_active_trip_per_driver`: `public.bookings_one_active_trip_per_driver_idx` exists as a unique partial index for accepted, arrived, and in-progress trips.
- `restrict_internal_verification_helpers`: both `public.driver_has_current_license(uuid)` and `public.vehicle_has_current_documents(uuid)` currently deny EXECUTE to `anon` and `authenticated`; both are owned by `postgres`.
- `exclude_busy_drivers_from_nearby_matching`: the live `public.customer_find_nearby_drivers(...)` definition excludes drivers with accepted, arrived, or in-progress bookings.

This verifies current state, not the historical provenance of those three effects. Do not create or replay these three migrations merely to make their names appear in the ledger.

### Later branch migrations compared with Production

The branch has **22 migration files** with versions later than the Production ledger's latest version `20261216044008`. Two of these already exist in Production under the same migration names but earlier unique versions, so they are not new changes to apply:

- Branch `20261216054500_avoid_duplicate_driver_decline_notifications_on_cancel.sql` is represented by Production version `20261216043908`.
- Branch `20261216061000_lock_accepted_booking_driver_vehicle_and_fare.sql` is represented by Production version `20261216044008`.

The remaining **20 branch migration names are absent from the Production registry** and are the unapplied candidates by ledger comparison:

| Version | Migration |
|---|---|
| `20261216190000` | `dual_workspace_passenger_capabilities` |
| `20261217010000` | `revoke_legacy_counteroffer_rpc_grants` |
| `20261217020000` | `reapply_strict_driver_set_fares_after_workspace_migration` |
| `20261217030000` | `normalize_vehicle_categories_for_driver_notifications` |
| `20261217040000` | `correct_cancellation_notification_attribution` |
| `20261218010000` | `add_express_logistics_delivery_tracking` |
| `20261218020000` | `add_admin_growth_contact_pipeline` |
| `20261218030000` | `add_partnership_support_category` |
| `20261218040000` | `add_admin_growth_analytics` |
| `20261218050000` | `add_approved_passenger_workspace_access` |
| `20261218060000` | `restrict_profile_system_field_updates` |
| `20261218070000` | `add_admin_auth_security_event_feed` |
| `20261218080000` | `add_application_security_event_monitoring` |
| `20261218090000` | `add_driver_document_review_audit` |
| `20261218090100` | `enforce_private_document_object_integrity` |
| `20261218100000` | `fix_dispatch_vehicle_category_notifications` |
| `20261218110000` | `fix_scheduled_dispatch_vehicle_category_notifications` |
| `20261218120000` | `enforce_booking_expiry_in_dispatch_rpcs` |
| `20261218130000` | `fix_partnership_support_case_rpc` |
| `20261218150000` | `reject_null_driver_vehicle_arrangement` |

### Dependency observations from source review

- `20261217020000` explicitly repairs strict driver-set fares after `20261216190000_dual_workspace_passenger_capabilities` redefines legacy fare RPCs. The dual-workspace migration is therefore a prerequisite for that repair in a clean ordered replay; the grant-revocation migration `20261217010000` belongs immediately after the final fare RPC/grant definitions.
- `20261218040000_add_admin_growth_analytics` reads `public.growth_contacts`; it must follow `20261218020000_add_admin_growth_contact_pipeline`.
- `20261218030000_add_partnership_support_category` changes the support category constraint, and `20261218130000_fix_partnership_support_case_rpc` updates the RPC allow-list to match it. Apply the constraint change before the RPC replacement.
- `20261218080000_add_application_security_event_monitoring` installs triggers on bookings, driver offers, refunds and vehicles; those source tables and their expected columns must exist before replay.
- `20261218090000_add_driver_document_review_audit` depends on both driver and vehicle document tables, their review columns, and the admin MFA helper. Its trigger behavior requires tests using an MFA-verified admin context.
- `20261218090100_enforce_private_document_object_integrity` replaces document-review logic and depends on Storage metadata schema. Its dynamic check is intended to tolerate optional Storage version columns, but both schema variants require isolated tests.
- `20261218120000_enforce_booking_expiry_in_dispatch_rpcs` replaces the final fare submission and acceptance RPCs. It must be ordered after the strict-fare reapplication and validated against current cancellation/expiry triggers.
- `20261218050000_add_approved_passenger_workspace_access` is a separate workspace request/grant layer and must be checked against the role semantics introduced by `20261216190000`; do not assume either migration can be skipped.
- `20261218100000` and `20261218110000` both adjust notification category normalization; inspect their trigger/function targets together so the last definition preserves immediate and scheduled dispatch behavior.

### Reconciliation decision

- **Do not apply or rename any of the 17 duplicate-timestamp files.** Their intended effects are already represented in Production; 14 have exact name matches and three are confirmed by live catalog state.
- The current ledger comparison identifies 20 unapplied migration names, not an approved deployment list. They still require dependency review, isolated replay, and staging validation. The two later-numbered branch files whose names are already in the ledger must not be replayed just because their branch version is higher.
- The comparison is read-only. No Production schema, data, migration history, Auth setting, payment configuration, or deployment was changed.
