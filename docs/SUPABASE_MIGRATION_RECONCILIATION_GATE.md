# TIMOVO Supabase migration reconciliation gate

**Status: BLOCKED — do not bulk-push, repair migration history, or deploy database changes until reconciled.**

Review snapshot: 18 December 2026  
Repository: `XpensiveMide/Timovo`  
Reviewed branch: `feature/role-private-ai`  
Production Supabase project: `xgtqeoeuxlvqwyqyolki`

## Read-only findings

The live `supabase_migrations.schema_migrations` ledger was re-read on 18 December 2026 and reports 169 applied migrations, with latest version `20261216044008`.

The current `feature/role-private-ai` branch contains 120 SQL migration files. Only 7 filenames have an exact version prefix matching an applied production ledger version. A name-only comparison finds 89 branch migration names present in the production ledger and 31 branch migration names absent from it. Consequently:

- 113 branch migration files do not have an exact version match in the production ledger (120 files minus 7 exact version matches).
- 162 production ledger versions have no exact-version file in the reviewed branch.
- 80 applied migration names are not present as exact filenames in the branch.
- 31 branch migration names are not present in the production ledger by name.
- 6 version prefixes are duplicated across branch files. A Supabase migration directory must not contain multiple files with the same version.

These are filename/version-ledger comparisons, not proof that 162 production schema changes are missing or that all 31 unmatched branch migrations are safe to apply. Several production migration names do exist in the branch under different version prefixes. SQL content and actual schema/function state must be reconciled before any replay or deployment.

Duplicated branch versions observed:

- `20261214120000` — 3 files
- `20261214130000` — 3 files
- `20261214133000` — 2 files
- `20261214140000` — 3 files
- `20261214150000` — 3 files
- `20261214160000` — 3 files

These are version-ledger comparisons, not proof that the live schema is missing the corresponding SQL changes. Some live migrations may have been applied under different versions or names. The schema and function definitions must be compared before deciding whether a migration is already represented.

A source-level review of the 17 files across those 6 remaining duplicate-version groups confirms they are not safely reorderable by filename alone: the set includes table constraints and indexes, replacement definitions for booking/dispatch/refund RPCs, private-schema storage authorization changes, driver-location write guards, and notification trigger/function changes. In particular, the former `20261215170000` collision was resolved by moving `notify_driver_offer_negotiation_changes.sql` to `20261215170500`, placing it after the transactional trigger migration and before `20261215171000`. The latter extends the authoritative handler to notify drivers when passengers decline revised fares, then removes the legacy trigger. A migration-level assertion requires exactly one authoritative trigger to remain. This is a branch-only correction; the other six duplicate-version groups still block replay until migration history is reconciled. No other duplicate version was renumbered.

## Required release procedure

1. Freeze migration pushes and do not use `migration repair` as a shortcut.
2. Obtain a verified backup and restore it to an isolated database before testing.
3. Build a mapping of every applied production migration to its corresponding repository change using SQL contents, schema/function definitions, and commit history—not names alone.
4. Resolve duplicate local version prefixes. Assign unique versions only after establishing the correct chronological dependency order.
5. Determine which branch migrations are already represented in production under alternate versions and which are genuinely unapplied.
6. Replay only the genuinely missing migrations in dependency order on the isolated database.
7. Run database regression tests and compare the resulting schema/functions with the expected branch state.
8. Only after a successful restore/replay and explicit release approval should a production migration plan be considered.

## Safety boundary

This review used read-only GitHub and Supabase queries. It did not alter the production database, migration ledger, user accounts, or deployments. The staged migrations in this branch remain unreleased.

## Targeted live-schema comparison (18 December 2026)

A second read-only inspection compared the live definitions of two RPCs directly against the draft migrations that are intended to correct them:

- `public.driver_save_vehicle_access_details(...)` still validates with `v_arrangement NOT IN (...)` but does not first reject NULL. Because SQL three-valued logic makes that condition NULL for a missing arrangement, the validation branch is bypassed. The draft migration `20261218150000_reject_null_driver_vehicle_arrangement.sql` adds an explicit NULL rejection. This is a confirmed live/draft difference.
- `public.customer_open_support_case(...)` still accepts only `trip, payment, account, driver, safety, other`; it does not accept `partnership`. Its booking ownership check uses ordinary inequality, which can also fail to reject a NULL ownership column. The draft migration `20261218130000_fix_partnership_support_case_rpc.sql` adds the partnership category, explicit missing-category rejection, and NULL-safe ownership checks. The live `support_cases_category_check` constraint also currently excludes `partnership`; draft migration `20261218030000_add_partnership_support_category.sql` is intended to extend it.

The pull request currently contains 14 migration files, all versioned after the live ledger's latest version `20261216044008`. Their presence in the pull request does not mean they are applied. The two confirmed differences above are evidence that at least these targeted fixes remain unapplied in production; they do not establish the state of every other draft migration.

The live function ACL inspection also confirmed the affected support and vehicle-arrangement RPCs are SECURITY DEFINER functions executable by authenticated users, so their internal authorization checks must be retained exactly when these functions are replaced. No live function, constraint, or migration ledger entry was changed during this inspection.

## Production security-advisor snapshot (18 December 2026)

A read-only Supabase security-advisor run returned:

- Five `rls_enabled_no_policy` INFO findings, all on tables in the non-exposed `private` schema: booking pickup codes, driver location write guard, driver weekly goals, trip-share tokens and trusted contacts. These are currently deny-by-default tables; do not add broad policies merely to silence the advisor. Review each table's intended service-role/owner RPC access separately.
- One anonymous-executable SECURITY DEFINER warning: `public.get_public_trip_share(text)`. This is the intentional token-gated public trip-share lookup. Its security depends on the high-entropy token, expiry/revocation and minimal response contract documented in the existing security review. Preserve that deliberate capability; do not revoke it without replacing the public share flow.
- Fifty authenticated-executable SECURITY DEFINER warnings, including admin RPCs and user-scoped passenger/driver RPCs. These are not automatically vulnerabilities: each endpoint must retain its in-function identity, ownership, admin allow-list and MFA checks as applicable. Do not broadly revoke authenticated EXECUTE or change all functions to SECURITY INVOKER as a blanket cleanup.
- One actionable Auth configuration warning: leaked-password protection is disabled. This is a dashboard-level Auth setting and was not changed. The project owner should enable it after checking sign-in/recovery behavior in a safe test context.

This advisor snapshot is a triage record, not a certification. No policies, function grants, Auth settings or production data were changed as part of the review.

## Targeted RPC review — passenger discovery, offer acceptance, driver availability and public trip sharing (18 December 2026)

Read-only inspection of the live function bodies and grants found:

- `customer_find_nearby_drivers`: requires an authenticated profile with role `customer`; validates coordinate ranges, radius (500–15,000 m), canonical vehicle category, active Nigerian service city, driver approval/current licence, current location (90 seconds), approved vehicle/current documents, availability and absence of an active trip. It rounds coordinates to three decimal places and caps results at 30. This is a deliberate approximate-location disclosure to passenger accounts, not exact driver-location access.
- `customer_accept_driver_offer`: rejects admin and driver accounts, locks the booking and selected driver, verifies passenger ownership and pending/unassigned status, checks the scheduled dispatch window, driver availability/fresh location/service area/current licence, approved vehicle/current documents and category match. The accepted fare is the original driver quote; it does not permit passenger counteroffers. It assigns the driver/vehicle, rejects competing offers and marks the driver unavailable in one transaction.
- `driver_submit_fare_offer`: requires a registered driver, pending unassigned booking, current dispatch window, approved/available driver, fresh location, active service city, current licence, matching approved vehicle and one fixed fare. It prevents a duplicate pending offer from the same driver. The booking is row-locked before insertion.
- `driver_set_availability`: locks the caller's driver row; excludes admin accounts; requires approved driver status, valid partner/rental arrangement data, current licence, no active trip, an approved vehicle with current documents, and an active service city before enabling availability. Disabling availability removes the driver's presence row. The `drivers.is_available` column is NOT NULL, so a NULL input cannot persist as an invalid state.
- `driver_update_trip_status`: verifies assignment and legal status transitions; rechecks driver, licence and vehicle eligibility before trip start; validates a six-digit passenger pickup code, rate-limits failed attempts and locks the code after five failures. It does not accept a status change for a booking assigned to another driver.
- `get_public_trip_share(text)`: accepts only a 64-character lowercase hex token, hashes it before lookup, requires a non-revoked unexpired share and an active trip, and returns only trip route/status plus a recent location (120-second freshness window). It does not return passenger or driver identity/contact fields. Its anonymous EXECUTE grant is necessary for the public share link and should remain only while the token and response safeguards are preserved.

No obvious authorization bypass was identified in these reviewed function bodies. This is a focused source review, not adversarial testing or a complete review of all 50 advisor findings. No live RPC, grants, data or Auth settings were changed.

## Additional trip privacy and cancellation RPC review (18 December 2026)

Read-only review of eight live functions:

- `create_my_trip_share` only creates a link for the authenticated passenger who owns an assigned active trip, accepts a 15–120 minute lifetime, revokes the prior active link for that booking, generates 32 random bytes, stores only the SHA-256 token hash, and caps creation at 20 links per passenger per 24 hours.
- `get_my_trip_share_status` checks booking ownership and returns only whether a non-revoked, unexpired share remains active and its expiry.
- `customer_get_pickup_code` checks the authenticated passenger owns the booking, that the stored passenger/driver IDs match the booking, and that the trip remains in accepted/arrived state before returning the code.
- `customer_get_assigned_driver_details` checks passenger ownership and active assigned-trip status. New trips resolve the exact vehicle bound to the booking and require approved driver and vehicle records. Legacy bookings without a bound vehicle are explicitly marked unverified and are limited to an approved driver's historical vehicle display; retain this compatibility only until legacy trips age out.
- `get_trip_counterpart_profile` and `get_trip_counterpart_reputation` require an authenticated trip participant and an assigned/completed trip; admin accounts are excluded. The profile response is limited to name, avatar, role, driver verification indicator and ratings; it does not return phone or address.
- `customer_cancel_assigned_booking` verifies passenger profile role, excludes admins and driver accounts, locks the owned booking, accepts only pre-start assigned trips, validates reason length and records the cancellation.
- `driver_cancel_assigned_booking` excludes admin accounts, requires the caller to be the assigned driver, locks the booking and allows cancellation only before trip start.

No obvious cross-account disclosure or authorization bypass was identified in these eight function bodies. Review limitation: this is static inspection of current production definitions, not concurrency/fuzz testing. No production changes were made.

## Admin verification and refund RPC review (18 December 2026)

Read-only inspection covered nine live functions: admin refund queue/decision/submission, passenger refund request, driver-document review, vehicle-document review, vehicle review, driver verification and restricted driver recruitment contact retrieval.

Confirmed safeguards:

- Admin refund queue, decision and submission require an authenticated admin allow-list entry and JWT AAL2. Decisions lock the request and only decide requests still in `requested` state. Notes are length-validated. Submission locks both request and payment, permits only approved/processing requests and successful/partially-refunded Paystack payments, checks the remaining refundable balance, and returns a stable request-derived provider reference.
- Passenger refund requests require a customer profile, exclude driver/admin accounts, lock the passenger-owned cancelled booking, select a successful Paystack payment with a remaining balance, and rely on uniqueness protection to prevent duplicate open requests.
- Driver/vehicle document reviews require MFA and admin allow-list membership, lock the relevant document and owner records, reject superseded submissions, enforce validity dates, and avoid interrupting active trips. Rejected safety-critical vehicle documents make the vehicle pending and driver unavailable. Private storage object integrity is separately enforced by the staged migration and still requires isolated migration testing.
- Driver approval requires the latest identity document and a current approved licence. Verification changes are blocked during active trips and always leave the driver unavailable.
- Vehicle approval requires complete vehicle identifiers and current approved documents; vehicle rejection is blocked while the vehicle is assigned to an active trip.
- Driver recruitment contact retrieval requires the admin MFA assertion and admin allow-list, and returns only name and phone.

Hardening note: `admin_review_vehicle` and `admin_set_driver_verification` do not explicitly reject NULL status arguments before their `NOT IN` checks. Current target columns are NOT NULL, so an attempted NULL update fails at the database constraint and rolls back; this is not an observed bypass. Add explicit NULL guards in a future migration for consistent validation and clearer errors. Document review functions already do this correctly.

Refund release gate: the RPC review confirms the database-side approval and stable reference, but does not prove Paystack submission/webhook idempotency or reconciliation end-to-end. Before any live refunds, inspect the Edge Function and webhook path for provider idempotency, signature verification, amount/currency/reference matching, duplicate delivery handling, and terminal-state transitions. Do not trigger a real refund as a test.

No live rows, RPC definitions, grants, verification decisions, refund requests, or payments were changed. This is static review only.

## Paystack refund Edge Function and webhook static review (18 December 2026)

Compared the draft branch implementations of `admin-submit-trip-refund` and `paystack-webhook`:

- Refund submission verifies the caller's Supabase session, delegates admin allow-list + AAL2 authorization to the claim RPC, requires configured Paystack/Supabase secrets, and blocks live keys unless `PAYSTACK_ALLOW_LIVE_PAYMENTS=true`. Provider submission uses a stable request-derived refund reference. Uncertain network outcomes are moved to `needs_attention` rather than blindly retried. A failed/ambiguous provider response triggers a reference lookup and transaction/amount/currency match before continuing.
- The webhook validates signed raw request bytes. The timestamped signature path enforces a five-minute clock window; legacy signature support uses the Paystack secret key. Payment-success events are independently verified against reference, status, amount, currency and booking metadata before recording success. Refund events are matched to a payment attempt and request, reject ambiguous matches, enforce monotonic status transitions, and reconcile totals against Paystack's refund history.
- The refund submission path reconciles processed totals from the provider's refund history and checks transaction reference, currency, amount and transaction ID. Unlike the webhook helper, however, its transaction verification helper does not explicitly require transaction status `success` or `reversed`. This is a defense-in-depth consistency gap: add an explicit allowed-status check before trusting refund-history totals, then add a test for a non-success transaction response. Do not test by issuing a real refund.
- The timestamped webhook signature path has replay-window protection, while legacy signatures do not carry an event timestamp. Keep legacy compatibility only if required by the configured Paystack webhook format; otherwise retire it after verifying the active provider format. Ensure duplicate deliveries remain idempotent in test-mode integration tests.

Static review only. No Edge Function was deployed, no secret was read or changed, and no Paystack request was sent. Live refunds remain blocked pending a complete test-mode lifecycle and explicit launch approval.

## Paystack refund status regression test (18 December 2026)

The refund source-transaction status check was extracted into the shared pure helper `isRefundReconciliationTransactionStatus`, used by `admin-submit-trip-refund`, and covered by Deno tests. The test accepts only `success` and `reversed` (case-insensitive) and rejects pending, failed, abandoned, processing, empty and null-like statuses. The Paystack refund workflow path filter now also runs when `admin-submit-trip-refund` changes; previously that function was not included in its path filter. This is a test-coverage improvement, not proof the workflow has passed yet.

## Payment checkout request validation (18 December 2026)

The draft `trip-payment-checkout` Edge Function now parses request JSON as untrusted data, rejects non-object payloads, validates the booking ID as a UUID, and validates the idempotency key as a bounded string before using either value in database queries or the Paystack idempotency header. The browser currently generates the idempotency key with `crypto.randomUUID()`, which satisfies the validation. Static regression guards were added to `scripts/validate_dashboard_ux.mjs`, and the dashboard validation workflow path filters include checkout changes. These are branch-only changes; the workflow has not yet reported a run for the latest commits.

The checkout path also now stops if its pending-attempt lookup returns a database error, rather than continuing towards a new initialization. A partial unique index is staged to prevent more than one open Paystack attempt per booking, but migration-ledger reconciliation and isolated database testing remain release blockers. No production migration, Edge Function deployment, payment, or refund was performed.

## Latest branch verification update (18 December 2026)

The documentation update at branch commit `02ad9fea9d192a3599782811d7d09256c12df08e` was also checked by GitHub Actions. All four workflows completed successfully:

- Dashboard UX validation — passed.
- Profile and passenger booking regression checks — passed.
- Inline JavaScript syntax — passed.
- Paystack refund reconciliation SQL tests — passed.

The completed runs covered dashboard UX validation, profile and passenger booking regression checks, inline JavaScript syntax, and Paystack refund reconciliation SQL tests. These results validate the checks that ran; they do not replace isolated-database migration replay, full integration testing, or production release approval. The migration reconciliation gate above remains blocked. PR #33 remains open and draft, and no production deployment or migration was performed.

### Latest payment webhook retry coverage

At branch commit `5c7da234bd37a8b91a648cfeb96970c4bfa97ac8`, all four branch CI workflows completed successfully, including the Paystack refund reconciliation SQL workflow. The webhook's charge-verification network call is isolated in a helper that returns a retryable failure when the provider request throws; the handler responds with HTTP 503 and does not record payment success in that case. Added helper tests cover simulated network failure, authorization header construction, and URL-encoded transaction references. This is automated helper coverage, not a live Paystack sandbox transaction or end-to-end webhook delivery test.

A read-only check of the production migration ledger on 18 December 2026 still showed the latest applied version as `20261216044008`. The migration reconciliation gate remains blocked until production history is mapped to repository SQL and replayed safely in an isolated database.

## Driver-offer notification deduplication (18 December 2026)

Source review found that the `20261215170000` and `20261215170500` migrations installed separate triggers for the same `driver_offers` insert/update events. This could generate duplicate notifications for new offers and overlapping negotiation transitions. The later unique-version migration `20261215171000_notify_driver_when_passenger_declines_revised_fare.sql` now:
- retains the comprehensive transactional dispatch notification function, including the passenger-declined-revised-fare event;
- removes the legacy `trg_notify_driver_offer_changes` and older `trg_notify_new_driver_offer` triggers; and
- fails closed unless exactly one authoritative `trg_notify_dispatch_offer_events` trigger remains.

A static regression guard was added to the dashboard validator, and its pull-request path filter now includes all migration files so this check runs when database migrations change. This is branch-only. The former `20261215170000` version collision has been resolved by sequencing the legacy notification migration at `20261215170500`; the remaining six duplicate-version groups still require dependency-aware reconciliation before isolated replay or production application. No live schema or notifications were changed.


## Migration ordering correction (18 December 2026)

The notification migration collision was resolved in the development branch after confirming its dependency sequence. `20261215170000_add_transactional_dispatch_offer_notifications.sql` creates the authoritative trigger, `20261215170500_notify_driver_offer_negotiation_changes.sql` creates the legacy trigger temporarily, and `20261215171000_notify_driver_when_passenger_declines_revised_fare.sql` extends the authoritative handler and removes the legacy trigger. This leaves six duplicate-version groups (17 files) instead of the original eight (21 files). The migration count remains 120. The production ledger remains unchanged, and no migration replay was run.

## Independent fare/payment migration ordering (18 December 2026)

The two former `20261214170000` migrations affect independent objects: one adds upper-bound constraints to fare columns, while the other replaces the driver's completed-trip payment-status RPC and its grants. Source inspection found no dependency between those changes. The payment-status migration has therefore been assigned the unique version `20261214171000`, after the fare-bound migration. This removes one more filename collision without changing either SQL body. Six duplicate-version groups (17 files) remain. This is branch-only; no production migration was applied.


## Production-ledger name mapping audit (18 December 2026)

A fresh read-only production ledger query returned 169 applied migrations, with latest version `20261216044008`. Comparing the 120 branch migration filenames by migration name (not version prefix) found 89 names present in the production ledger and 31 names absent by name. This confirms that the duplicate branch prefixes cannot be repaired safely by assigning arbitrary adjacent timestamps.

Fourteen migrations within the remaining duplicate-version groups have names already present in the production ledger under different version numbers:

| Branch migration name | Production ledger version |
| --- | --- |
| `move_vehicle_storage_upload_guard_into_private_schema` | `20261214050349` |
| `optimize_verified_driver_discovery_indexes` | `20261214060141` |
| `throttle_driver_trip_location_writes` | `20261214060515` |
| `harden_admin_safety_report_review_concurrency` | `20261214060632` |
| `prevent_duplicate_open_paystack_attempts` | `20261214073542` |
| `fix_refund_selection_after_failed_retry` | `20261214073713` |
| `harden_intercity_booking_routes` | `20261214103119` |
| `enforce_scheduled_dispatch_window_during_negotiation` | `20261214114430` |
| `require_fresh_driver_presence_for_dispatch` | `20261214114607` |
| `index_support_and_refund_foreign_keys` | `20261214123511` |
| `remove_duplicate_driver_offer_notifications` | `20261214123622` |
| `prevent_approval_of_superseded_driver_documents` | `20261214125852` |
| `revalidate_driver_eligibility_when_countering_fares` | `20261214133419` |
| `queue_refund_for_payment_after_cancellation` | `20261214194327` |

A name match is evidence of a recorded migration entry, not proof that the SQL bodies are identical or that the current production schema contains the intended definitions. These version mappings must be reconciled against live schema/function definitions before any filename is changed or migration is replayed. The remaining duplicate-group files without a production name match, and all 31 unmatched branch migration names, still require individual classification.

No production DDL, migration replay, payment operation, or deployment was performed during this audit.


## Remaining duplicate groups: second dependency pass (18 December 2026)

The four remaining groups at prefixes `20261214133000`, `20261214140000`, `20261214150000`, and `20261214160000` contain 11 files. A fresh production-ledger name comparison found eight names already recorded under other versions:

| Branch migration name | Production ledger version |
| --- | --- |
| `index_support_and_refund_foreign_keys` | `20261214123511` |
| `require_fresh_driver_presence_for_dispatch` | `20261214114607` |
| `remove_duplicate_driver_offer_notifications` | `20261214123622` |
| `prevent_approval_of_superseded_driver_documents` | `20261214125852` |
| `throttle_driver_trip_location_writes` | `20261214060515` |
| `harden_admin_safety_report_review_concurrency` | `20261214060632` |
| `queue_refund_for_payment_after_cancellation` | `20261214194327` |
| `revalidate_driver_eligibility_when_countering_fares` | `20261214133419` |

Three names have no exact-name production ledger entry:

- `enforce_one_active_trip_per_driver` — adds a partial unique index preventing a driver from holding multiple active trips.
- `restrict_internal_verification_helpers` — revokes direct client execution of internal driver-license and vehicle-document helper functions.
- `exclude_busy_drivers_from_nearby_matching` — replaces nearby-driver discovery to omit drivers already assigned to an active trip.

The SQL bodies touch distinct concerns, but that alone does not establish safe migration ordering. In particular, the nearby-driver replacement calls eligibility helpers and depends on the current driver/vehicle schema; the helper-revocation migration changes execute privileges; and the active-trip index may fail if duplicate active-trip data already exists. No timestamps were reassigned. The next safe step is a read-only comparison of these definitions, grants, indexes, and existing data against production, followed by isolated replay with representative fixtures.

The 8 name matches above are not proof of body equivalence. Existing production versions remain authoritative until their SQL and resulting database objects are compared. No live database changes were made.


## Production object verification for the three unmatched migration names (18 December 2026)

A read-only query against the production catalog verified that all three effects described above are already represented in production:

1. `bookings_one_active_trip_per_driver_idx` exists as a UNIQUE partial index on `bookings(driver_id)` for `accepted`, `arrived`, and `in_progress` trips. A read-only data check found zero duplicate active-driver groups and zero active-trip rows at the time of inspection. The zero-row observation is only a point-in-time check; the unique index itself is the persistent guard.
2. The production ACL for `driver_has_current_license(uuid)` and `vehicle_has_current_documents(uuid)` grants execute to the database owner and service role, but not `PUBLIC`, `anon`, or `authenticated`, matching the branch revocation migration's intended restriction.
3. Production's `customer_find_nearby_drivers(double precision,double precision,integer,text,text,text)` definition includes the `NOT EXISTS` filter excluding drivers with bookings in `accepted`, `arrived`, or `in_progress` states. Its definition also retains customer-role validation, approved/current driver and vehicle checks, active service-area matching, coordinate/radius/category bounds, and a 30-result limit.

This is direct evidence that these three unmatched migration names do not represent missing production effects. Do not replay these SQL files against production simply because their filenames are unmatched. The remaining task is to map the actual production object definitions to their original applied migration sources and complete isolated replay of the whole branch history. The check does not certify every other unmatched migration or every SQL body.

### CI after the latest reconciliation update

At branch commit `64584dfcdb55213d359da2367499e72042f48aab`, all four workflows completed successfully: dashboard UX validation, profile/passenger booking regression, inline JavaScript syntax, and Paystack refund reconciliation SQL tests. This is automated CI evidence only; isolated migration replay and full integration testing remain outstanding.

No production data, schema, grants, secrets, payment settings, or deployments were changed during these checks.


## Duplicate-version provenance inventory (18 December 2026)

A read-only GitHub history check was performed for all 17 files in the six duplicate-version groups. The latest file-creation or modification commits provide useful provenance clues, but commit time is not proof of SQL dependency order and must not be used alone to assign new migration versions.

Observed commit chronology within each duplicate group (UTC):

- `20261214120000`: `move_vehicle_storage_upload_guard_into_private_schema` — 05:03:55; `prevent_duplicate_open_paystack_attempts` — 07:36:02 (latest content correction); `harden_intercity_booking_routes` — 10:31:17.
- `20261214130000`: `optimize_verified_driver_discovery_indexes` — 06:01:47; `fix_refund_selection_after_failed_retry` — 07:37:15; `enforce_scheduled_dispatch_window_during_negotiation` — 11:44:23.
- `20261214133000`: `require_fresh_driver_presence_for_dispatch` — 11:46:15 (latest content correction); `index_support_and_refund_foreign_keys` — 12:35:08.
- `20261214140000`: `restrict_internal_verification_helpers` — 06:03:44; `enforce_one_active_trip_per_driver` — 07:38:48; `remove_duplicate_driver_offer_notifications` — 12:36:18.
- `20261214150000`: `throttle_driver_trip_location_writes` — 06:05:26; `exclude_busy_drivers_from_nearby_matching` — 07:41:33; `prevent_approval_of_superseded_driver_documents` — 12:58:49.
- `20261214160000`: `harden_admin_safety_report_review_concurrency` — 06:06:41; `revalidate_driver_eligibility_when_countering_fares` — 13:34:02; `queue_refund_for_payment_after_cancellation` — 19:43:24.

This inventory narrows the historical investigation, but does not authorize renaming or replay. Before changing any prefix, compare each SQL body with the production migration ledger and resulting objects, identify dependencies across groups, inspect whether the migration has already been recorded under another version, and replay the proposed unique sequence on a restored isolated database. In particular, do not infer that a later commit must run later if its SQL replaces an object introduced or changed by another migration.

The branch still contains 120 migration files and exactly six duplicate version groups. No migration filename, SQL body, production ledger entry, or live database object was changed by this provenance check.


## Live migration-ledger mapping for the six duplicate groups (18 December 2026)

A fresh read-only query of `supabase_migrations.schema_migrations` on the production project matched 14 of the 17 duplicate-group migration names to applied production entries. The production ledger stores unique versions that differ from the colliding prefixes currently used in the branch. This is a direct name-to-ledger match; it is stronger evidence than Git commit chronology.

| Branch filename suffix | Applied production version |
| --- | --- |
| `move_vehicle_storage_upload_guard_into_private_schema` | `20261214050349` |
| `optimize_verified_driver_discovery_indexes` | `20261214060141` |
| `throttle_driver_trip_location_writes` | `20261214060515` |
| `harden_admin_safety_report_review_concurrency` | `20261214060632` |
| `prevent_duplicate_open_paystack_attempts` | `20261214073542` |
| `fix_refund_selection_after_failed_retry` | `20261214073713` |
| `harden_intercity_booking_routes` | `20261214103119` |
| `enforce_scheduled_dispatch_window_during_negotiation` | `20261214114430` |
| `require_fresh_driver_presence_for_dispatch` | `20261214114607` |
| `index_support_and_refund_foreign_keys` | `20261214123511` |
| `remove_duplicate_driver_offer_notifications` | `20261214123622` |
| `prevent_approval_of_superseded_driver_documents` | `20261214125852` |
| `revalidate_driver_eligibility_when_countering_fares` | `20261214133419` |
| `queue_refund_for_payment_after_cancellation` | `20261214194327` |

The other three duplicate-group names do not appear in the production ledger by name: `enforce_one_active_trip_per_driver`, `restrict_internal_verification_helpers`, and `exclude_busy_drivers_from_nearby_matching`. The earlier read-only catalog verification documented in this report found their intended effects already present in production (the unique partial active-trip index, restricted helper EXECUTE grants, and active-trip exclusion in nearby-driver discovery). Do not apply these three files to production based only on filename absence. Their original applied migration provenance remains to be located, and the object-level evidence must be retained in the final reconciliation record.

This result means the 14 matching migrations have an authoritative production version available for a carefully reviewed branch filename reconciliation. It does not authorize changing filenames yet: first compare the exact SQL blob at each mapped branch file with the deployed effect, confirm the migration's full content corresponds to that ledger entry, and test the renamed unique sequence against a restored isolated baseline. The three object-represented migrations require a separate decision for local replay (baseline already contains the effects, so replaying replacements may be redundant or unsafe).

No migration filenames, SQL, production migration rows, database objects, or deployments were changed by this read-only check.


## Live SQL body-drift check for duplicate-group migrations (18 December 2026)

A further read-only production catalog comparison checked live indexes, constraints, grants, and selected RPC body markers against the 17 duplicate-group SQL files. This confirms why a migration-ledger name match must not be treated as proof of exact SQL equivalence.

Confirmed live object presence:
- The intercity destination constraint `bookings_intercity_destination_required` exists with the expected non-empty, distinct destination-city/state checks.
- The partial unique active-trip index, three driver/service-area/vehicle discovery indexes, open Paystack-attempt unique index, and four support/refund foreign-key indexes all exist with the expected indexed columns and predicates.
- The driver-location write guard uses the private guard table and a three-second throttle.
- The safety-report review RPC locks the report row.
- The nearby-driver discovery RPC retains customer-role validation and excludes drivers with active trips.
- The helper ACLs for `driver_has_current_license(uuid)` and `vehicle_has_current_documents(uuid)` grant execution to the database owner and service role, not PUBLIC, anon, or authenticated.

Important live-vs-branch SQL differences were also found:
1. `customer_accept_driver_offer(uuid)`: production enforces fresh presence and the scheduled dispatch window, but still accepts only the original driver quote. It does not contain the branch migration's `driver_countered` fare acceptance path. The branch file `require_fresh_driver_presence_for_dispatch` therefore is not body-equivalent to the current live RPC.
2. `driver_counter_customer_offer(uuid,numeric)`: production has the scheduled dispatch-window check, but the inspected live body did not contain the branch migration's fresh-presence and approved/current vehicle-document checks.
3. `admin_review_driver_document(uuid,text,text)`: production prevents approval of superseded documents, but it blocks all identity/licence document review during an active trip. The branch migration blocks rejection during an active trip while allowing approval. These are materially different policies and must not be collapsed into a presumed exact match.

Other inspected live RPC markers are consistent with the intended behavior in their corresponding branch files: refund selection chooses the newest successful refundable payment and locks the booking; verified Paystack success queues an administrator-review refund for a payment detected after cancellation; the driver-location trigger uses the private write guard and three-second throttle; and safety-report review locks its target row. Marker checks are targeted comparisons, not byte-for-byte migration equivalence or a complete semantic proof.

**Reconciliation consequence:** do not rename the 14 ledger-matched files to their production ledger versions yet. A ledger entry proves that a migration name was recorded, while the live function may subsequently have been changed by later migrations or may differ from the current branch body. Build a per-object timeline from the applied migration SQL and later replacements, then reconcile the branch's desired final state separately. The three object-represented but name-unmatched migrations also remain excluded from any production apply plan unless their original provenance and replay treatment are established.

This was a read-only catalog inspection. No production DDL, data, grants, migration rows, payment state, or deployment was changed.


## Follow-up override-chain reconciliation — fare policy and active-trip document review (18 December 2026)

The earlier live-vs-branch differences for fare negotiation and active-trip document review are now explained by later production ledger entries. They are intentional product-policy changes, not evidence that the live database missed the earlier migrations.

### Fare negotiation was deliberately retired
Production migration ledger sequence:
- `20261213222813 hybrid_fare_negotiation`
- `20261214114607 require_fresh_driver_presence_for_dispatch`
- `20261214133419 revalidate_driver_eligibility_when_countering_fares`
- `20261216042651 enforce_driver_set_fares_only`
- `20261216043026 strict_driver_quote_acceptance_and_notifications`
- `20261216043206 driver_quotes_are_single_final_fares`

The later migration `20261216042651` adds the active `timovo_driver_set_fares_only` BEFORE trigger, forcing negotiation fields to inert defaults on insert/update and revoking EXECUTE from all four legacy counteroffer RPCs. A fresh production ACL check confirms anon, authenticated, and service_role cannot execute those four counteroffer RPCs. The later acceptance RPC `customer_accept_driver_offer(uuid)` accepts only `driver_offers.offered_fare`, and the later submission RPC requires the driver's single submitted fare to be at least ₦100 with the legacy minimum-fare argument equal to that quote.

**Product decision preserved:** drivers set one final fare; passengers accept or decline. The earlier hybrid-negotiation migrations are historical foundations and must not be replayed as the final product behavior. Their presence in the branch migration tree is not a reason to re-enable counteroffers.

### Active-trip identity/licence document review was deliberately tightened
Production migration `20261216031341 prevent_driver_verification_changes_during_active_trip` supersedes the earlier branch behavior in `20261214125852 prevent_approval_of_superseded_driver_documents`. The current live `admin_review_driver_document(uuid,text,text)`:
- still prevents approval of a superseded document;
- blocks both approval and rejection of identity/licence documents while the driver has an active trip;
- takes the driver offline after review, and changes verification status to pending on rejection.

This is stricter than the earlier migration's rejection-only active-trip guard. It preserves an assigned driver's active trip and tracking from a mid-trip identity/licence review interruption. Do not restore the earlier behavior by replaying or renaming the earlier file.

### Fresh production confirmation
- The current live `customer_accept_driver_offer(uuid)` uses the original driver quote and retains scheduled-window, fresh-presence, no-active-trip, service-area, approved-vehicle, current-vehicle-document and current-licence checks.
- The current live counteroffer functions still exist as database objects for compatibility, but their EXECUTE privileges are false for anon, authenticated and service_role, and the active trigger neutralizes legacy negotiation fields.
- The current live document-review RPC has the stricter active-trip guard described above.

**Reconciliation decision:** these override chains are now classified as intentional historical-to-current evolution. Keep the chronological production ledger history intact; do not rename the old migrations to later timestamps, and do not replay the obsolete hybrid-negotiation behavior. The branch release gate should compare the final desired schema to the latest production definitions, not demand that every historical migration body still match today's RPC body.

This was read-only inspection plus a documentation-only feature-branch update. No production schema, data, grants, migration ledger, payments or deployments were changed.


## Additional live dispatch and workflow gaps — 18 December 2026

A further read-only comparison of live production function bodies against the branch migrations identified four concrete differences. These are not safe to dismiss as historical naming drift; they affect current feature behavior and require isolated validation before any production rollout.

### 1. Passenger-facing vehicle labels currently fail dispatch notification matching

The live `notify_dispatch_ready_drivers_of_new_booking()` checks `new.vehicle_type` directly against the canonical values `motorcycle`, `car`, `van`, and `truck`. The live scheduled-booking notification function likewise expects canonical values. The branch migrations `20261218100000_fix_dispatch_vehicle_category_notifications.sql` and `20261218110000_fix_scheduled_dispatch_vehicle_category_notifications.sql` normalize labels such as `Economy car`, `Comfort car`, and `Executive car` to `car`, and `Motorcycle` to `motorcycle`.

**Risk:** if the passenger booking form persists those display labels, the live trigger/cron may silently skip notifying eligible drivers. Keep both fixes staged until isolated tests confirm every supported label maps correctly and unknown labels fail closed. Verify the actual production booking values before deciding whether a live hotfix is needed.

### 2. Partnership support category is not accepted by the live support RPC

The live `customer_open_support_case(uuid,text,text,text)` allow-list contains `trip, payment, account, driver, safety, other`; it does not contain `partnership`. The branch migration `20261218130000_fix_partnership_support_case_rpc.sql` aligns the RPC with the support category constraint/UI.

**Risk:** partnership enquiries may be rejected by the server even if the UI offers that category. Keep the RPC fix staged pending isolated authorization, ownership, validation, and notification tests.

### 3. Blank driver vehicle arrangement is not explicitly rejected by the live RPC

The live `driver_save_vehicle_access_details(...)` normalizes the supplied arrangement with `nullif(btrim(...),'')`, then checks `v_arrangement NOT IN (...)` without a preceding `v_arrangement IS NULL` guard. In PostgreSQL, a NULL result in an IF condition does not enter the branch, so NULL/blank input can bypass that allow-list check unless another downstream constraint rejects it. The branch migration `20261218150000_reject_null_driver_vehicle_arrangement.sql` adds the explicit null-safe validation.

**Risk:** server-side validation is incomplete for blank input. Keep the explicit guard staged and test NULL, empty, whitespace-only, and every allowed value against the isolated database. Do not assume the client form is a sufficient security boundary.

### 4. Current production objects already include several other absent-ledger effects

The live driver-presence cleanup function also withdraws unaccepted offers and notifies affected passengers; pickup coordinate columns and the trip-message body-length constraint exist. These effects should be classified as already represented in production, not replayed solely because a particular migration filename is absent from the ledger.

### Reconciliation and release decision

- Treat the three fixes above (dispatch label normalization, partnership support RPC alignment, and null-safe vehicle-arrangement validation) as **staged production-gap candidates**, not approved production changes.
- Before any rollout, replay them against a disposable schema and add focused regression cases for booking creation/dispatch, scheduled dispatch, partnership support submission, and driver vehicle-arrangement validation.
- Confirm the booking form's actual persisted vehicle-type values and review notification trigger/cron wiring before declaring dispatch repaired.
- Do not apply migrations, edit production objects, or deploy from this review. Preserve the existing production ledger and the one-final-driver-fare policy.


### Production booking-value confirmation

A separate read-only aggregate query of production `bookings.vehicle_type` returned one stored value, `Motorcycle` (one row). This confirms that at least one passenger-facing label is actually persisted in production and is not merely a hypothetical UI label. The live immediate-dispatch trigger currently compares the value directly with lowercase canonical categories, so this booking would not pass that category gate for driver notifications. The scheduled notification function also compares against canonical values. The staged normalization fixes therefore address an evidenced production mismatch. No booking row was changed and no notification was sent by this inspection.
