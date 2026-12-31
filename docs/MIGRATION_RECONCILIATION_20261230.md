# TIMOVO migration reconciliation — 30 December 2026

## Scope and method

This is a read-only inventory of the connected TIMOVO Supabase project and the development branch `product/complete-workspace-structure`. It records migration metadata only; it does not inspect customer rows or change database state.

Project reference: `xgtqeoeuxlvqwyqyolki`.

## Production migration registry

- Production Supabase reports **310 applied migration records**.
- The latest recorded production migration is `20261223065554 improve_scheduled_reminder_reliability`.
- The repository development branch contains **246 SQL migration files**.
- Migration filenames and the production registry's generated version identifiers are not consistently identical. A raw timestamp-only comparison is therefore invalid. Earlier migrations must be reconciled by exact migration name and documented equivalence, not by filename timestamp alone.

## Late development migrations not found in the production registry

A comparison of normalized migration names found **39 development-branch migrations dated 28–31 December 2026** with no matching name in the production registry. These include controls for:

- Per-market operational readiness and service-specific approvals.
- Compliance evidence expiry and write-time validation.
- Active-session and MFA requirements for financial direct reads.
- Payout recipient, payout transfer, refund and claim concurrency protections.
- Driver document eligibility, service-area compliance and driver online/discovery/offer gates.
- Motorcycle parcel booking and rider revalidation.
- Stale driver presence cleanup and trip-share quota serialization.

The exact filenames are present in `supabase/migrations/` on the development branch. The absence of these names in the production migration registry is a migration-history finding; it is **not**, by itself, proof that every associated schema effect is absent or that the files can safely be applied without dependency analysis.

## Staging availability

The Supabase project branch inventory returned only the default `main` branch. No separate development/staging database branch was present at the time of this check. No staging branch or project was created, because provisioning can incur charges and requires a deliberate cost decision.

## Expanded exact-name reconciliation (30 December 2026)

A fresh read-only comparison was run against the production Supabase migration registry and the recursive development-branch Git tree. It found 310 production migration records and 246 SQL migration files in the development branch. After normalizing migration names (removing numeric prefixes and the `.sql` suffix), 191 branch files have an exact name match in the production registry and 55 do not. The 55 comprise the 39 late-December files listed above plus 16 earlier files:

- `202612100009_nationwide_university_town_recruitment.sql`
- `202612100013_admin_mfa_aal2_enforcement.sql`
- `202612100015_serialize_vehicle_detail_edits.sql`
- `20261214015500_clear_driver_presence_when_unavailable.sql`
- `20261214140000_enforce_one_active_trip_per_driver.sql`
- `20261214140000_restrict_internal_verification_helpers.sql`
- `20261214141000_withdraw_offers_when_driver_unavailable.sql`
- `20261214150000_exclude_busy_drivers_from_nearby_matching.sql`
- `20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql`
- `20261215150000_add_booking_pickup_coordinates.sql`
- `20261215180000_validate_trip_chat_message_length.sql`
- `20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql`
- `20261223150000_passenger_vehicle_approval_gate.sql`
- `20261223160000_evidence_based_trip_no_show_disputes.sql`
- `20261223170000_advanced_platform_foundations.sql`
- `20261223180000_optimize_auth_rls_initplans.sql`

This is an exact normalized-name comparison, not a schema-diff result and not proof that all 55 effects are absent from production. Some entries may be represented by differently named production migrations, merged migrations, or later corrective migrations. Each must be resolved by comparing SQL effects and current catalog definitions before any replay decision. The earlier 39-file figure was only the late-December subset, not the full unmatched set.

## Critical migration-version collision finding

A filename audit of all 246 development-branch SQL migrations found **13 duplicate 14-digit migration version groups affecting 31 files**. Supabase migration versions are derived from the numeric filename prefix, so multiple files sharing the same prefix cannot be treated as an unambiguous ordered migration history. The colliding groups are:

- `20261214120000`: `harden_intercity_booking_routes.sql`, `move_vehicle_storage_upload_guard_into_private_schema.sql`, `prevent_duplicate_open_paystack_attempts.sql`
- `20261214130000`: `enforce_scheduled_dispatch_window_during_negotiation.sql`, `fix_refund_selection_after_failed_retry.sql`, `optimize_verified_driver_discovery_indexes.sql`
- `20261214133000`: `index_support_and_refund_foreign_keys.sql`, `require_fresh_driver_presence_for_dispatch.sql`
- `20261214140000`: `enforce_one_active_trip_per_driver.sql`, `remove_duplicate_driver_offer_notifications.sql`, `restrict_internal_verification_helpers.sql`
- `20261214150000`: `exclude_busy_drivers_from_nearby_matching.sql`, `prevent_approval_of_superseded_driver_documents.sql`, `throttle_driver_trip_location_writes.sql`
- `20261214160000`: `harden_admin_safety_report_review_concurrency.sql`, `queue_refund_for_payment_after_cancellation.sql`, `revalidate_driver_eligibility_when_countering_fares.sql`
- `20261214170000`: `bound_driver_and_passenger_fares_to_supported_ngn_range.sql`, `prefer_captured_payment_in_driver_trip_summary.sql`
- `20261215170000`: `add_transactional_dispatch_offer_notifications.sql`, `notify_driver_offer_negotiation_changes.sql`
- `20261223031000`: `capture_assigned_driver_cancellation_when_assignment_cleared.sql`, `classify_assigned_trip_cancellation_actor.sql`
- `20261223032000`: `normalize_driver_cancellation_actor_classification.sql`, `require_admin_mfa_for_driver_protection_reviews.sql`
- `20261223040500`: `fairfare_readiness_fuel_coverage_gaps.sql`, `fix_declined_compensation_amount.sql`
- `20261223043500`: `reconcile_reversed_driver_transfers.sql`, `support_case_audit_and_admin_triage.sql`
- `20261223045500`: `driver_payout_transfer_initiation_claim.sql`, `fairfare_motorcycle_parcel_cost_components.sql`

This is a release-blocking repository migration-history defect until resolved. Do not run a full Supabase CLI migration replay or attempt `db push` with these collisions. Do not resolve by casually renaming files: first establish intended dependency/order, inspect whether each effect is already in production, and choose unique version prefixes in a controlled migration-history repair. Any renaming of migrations already recorded in a deployed environment needs a deliberate baseline/registry reconciliation plan. Production remains untouched.

## Resolution of all 31 duplicate-version migration effects (read-only verification)

The 31 files in the 13 duplicate-version groups were checked against the live production migration registry and, for the three without exact name matches, against the live PostgreSQL catalog and function definitions.

**Result: all 31 intended effects are already represented in production.** This does not repair the development branch's duplicate filename prefixes, but it does establish that these 31 files are not evidence of 31 missing production changes and must not be blindly replayed.

- **28 files:** exact normalized migration-name matches exist in the production registry, each recorded under a unique production version. These include the intercity route, vehicle-storage upload guard, Paystack duplicate-attempt guard, scheduled dispatch window, refund retry selection, verified-driver discovery indexes, support/refund indexes, fresh-presence dispatch gate, duplicate notification cleanup, superseded-document approval guard, location-write throttle, admin safety review concurrency, cancellation refund queue, fare revalidation and fare bounds, captured-payment summary, transactional offer notifications, driver cancellation classification, admin MFA protection review, FairFare fuel coverage, declined compensation correction, reversed-transfer reconciliation, support-case audit, payout transfer claim, and motorcycle parcel cost components.
- **1 file, `enforce_one_active_trip_per_driver`:** production catalog confirms the unique partial index `public.bookings_one_active_trip_per_driver_idx` exists on `bookings(driver_id)` for `accepted`, `arrived`, and `in_progress` statuses.
- **1 file, `restrict_internal_verification_helpers`:** production catalog confirms `driver_has_current_license(uuid)` and `vehicle_has_current_documents(uuid)` have execute privileges only for `postgres` and `service_role`; no `PUBLIC`, `anon`, or `authenticated` execute grants remain.
- **1 file, `exclude_busy_drivers_from_nearby_matching`:** the live `public.customer_find_nearby_drivers` definition excludes drivers with bookings in `accepted`, `arrived`, or `in_progress` status. It also requires a live TIMOVO session.

These were read-only checks using the production migration registry, `pg_indexes`, `pg_proc.proacl`, and `pg_get_functiondef`. No production DDL, migration, grant, function, or data was changed.

**Remaining action:** repair the development repository's duplicate version prefixes in a controlled, reviewed history-reconciliation change. Do not reapply these 31 effects. First determine the authoritative unique version/name for each source file and whether its source SQL is identical to the deployed migration or merely functionally equivalent. The three catalog-confirmed equivalents must be explicitly marked as already deployed in the reconciliation plan. Do not run `db push` or full replay until the entire migration directory has unique versions and all 55 unmatched names have been reconciled.

## Triage of the 16 earlier unmatched migration names

A second read-only pass inspected the earlier unmatched migrations and checked their intended effects against the live production catalog. Findings are deliberately classified rather than treating every missing registry name as a missing production feature:

| Development migration | Production finding | Disposition |
|---|---|---|
| `202612100009_nationwide_university_town_recruitment.sql` | Production currently has 233 service-city rows, 202 inactive. This does not prove every one of the 231 seed entries matches. | Compare the exact seed set before marking reconciled. |
| `202612100013_admin_mfa_aal2_enforcement.sql` | Its own header says branch-only/not applied. Its `is_admin_aal2()` helper is absent; production uses separate MFA controls. | Do not replay this older policy bundle without reviewing current MFA architecture. |
| `202612100015_serialize_vehicle_detail_edits.sql` | `driver_update_vehicle_details` exists, authenticated users have no direct UPDATE grant on `public.vehicles`, and the RPC checks active session. | Core control represented; compare complete RPC body and locking behavior before marking exact-equivalent. |
| `20261214015500_clear_driver_presence_when_unavailable.sql` | Trigger exists on production. The live trigger function also withdraws pending offers and notifies affected passengers. | Represented by a later/expanded production implementation. |
| `20261214140000_enforce_one_active_trip_per_driver.sql` | Unique partial index `bookings_one_active_trip_per_driver_idx` exists with the expected active statuses. | Verified represented. |
| `20261214140000_restrict_internal_verification_helpers.sql` | Both helper functions are executable only by `postgres` and `service_role`. | Verified represented. |
| `20261214141000_withdraw_offers_when_driver_unavailable.sql` | Live `clear_driver_presence_when_unavailable()` function updates pending driver offers as well as clearing presence. | Verified represented by expanded implementation. |
| `20261214150000_exclude_busy_drivers_from_nearby_matching.sql` | Live nearby-driver function excludes drivers with accepted, arrived, or in-progress bookings and requires an active TIMOVO session. | Verified represented. |
| `20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql` | The old public fare-offer RPC is now deliberately disabled and requires a server-issued FairFare quote through the newer flow. | Superseded; do not replay the older fare-offer implementation. |
| `20261215150000_add_booking_pickup_coordinates.sql` | Both pickup coordinate columns, validation constraint and pending-pickup index exist. | Verified represented. |
| `20261215180000_validate_trip_chat_message_length.sql` | The trip-message body-length constraint exists. | Verified represented. |
| `20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql` | The storage cleanup policy exists. | Verified represented. |
| `20261223150000_passenger_vehicle_approval_gate.sql` | The approval table and feature-gate table are absent. | Not deployed; keep disabled until the feature is approved and fully tested. |
| `20261223160000_evidence_based_trip_no_show_disputes.sql` | No-show report table and associated RPCs are absent. | Not deployed; requires product, support and abuse-review approval before rollout. |
| `20261223170000_advanced_platform_foundations.sql` | Its anomaly, demand, incentive, opt-in matching, parcel-stop and intercity-quote tables are absent. | Not deployed; optional advanced features remain out of production. |
| `20261223180000_optimize_auth_rls_initplans.sql` | Exact policy-by-policy equivalence has not yet been established against later production policy changes. | Requires targeted policy comparison; do not replay wholesale. |

The production checks were read-only. No missing optional feature was activated, and no production migration was applied. This pass reduces uncertainty but does not complete the reconciliation of all 55 unmatched filenames; the 39 late-December files still need the same effect-by-effect review.

## Late-December operational and financial security spot-check

A targeted read-only comparison of the first eight late-December migrations against production catalog definitions found several confirmed gaps:

| Migration area | Production result | Priority |
|---|---|---|
| Per-market operational readiness detail | The live launch-readiness RPC does not expose the new per-market driver/vehicle and operational-data readiness fields. | Operational release blocker |
| Motorcycle pilot scope | The live readiness RPC already contains the Ado-Ekiti motorcycle pilot scope. | Effect already represented |
| Core service controls approval | The live compliance snapshot requires all eight checks and does not count core checks as `not_required`; however, the write RPC does not contain the new explicit rejection for marking core controls `not_required`. | Tighten write validation |
| Expired compliance evidence | The expiry helper is absent; snapshot does not check expiry; privileged write RPC does not validate expiry dates. | Safety/compliance release blocker |
| Direct payout-ledger reads | Admin SELECT policy checks admin membership but not active session or AAL2; driver SELECT policy checks ownership but not active session. | High-priority financial-data security gap |
| Direct payout-transfer reads | Admin SELECT policy checks admin membership but not active session or AAL2; driver SELECT policy checks ownership but not active session. | High-priority financial-data security gap |
| Direct payment-dispute reads | Admin ALL policy checks admin membership but not active session or AAL2; driver SELECT policy checks ownership but not active session. | High-priority financial-data security gap |

The production migration registry currently ends at `20261223065554`; these later controls are not recorded under their development migration names. The catalog checks independently confirm the missing behavior above. Do not treat the existing privileged RPC protections as a substitute for direct-table RLS controls.

**Release implication:** per-market readiness details, expiry-aware compliance validation, and active-session/MFA protections for direct financial-table reads must be verified in an isolated environment before launch. No production change was made during this audit.

## Further late-December production verification: finance and dispatch gates

A second catalog audit checked the 29–31 December migrations against production function definitions, triggers, policies, table privileges and columns. The following controls are **not present in production**:

### Financial security and payout integrity
- Cancellation-compensation direct SELECT policy does not require an active TIMOVO session.
- Refund-request direct SELECT policy does not require an active session for passengers or administrators (the administrator AAL2 check exists, but the session check is missing).
- The append-only private refund audit table and its write trigger are absent.
- Payout-transfer state-transition guard function/trigger is absent.
- The immutable recipient-code snapshot column is absent.
- The live payout-claim RPC does not contain the newer payment/refund/FairFare revalidation or recipient snapshot logic.
- Payout-recipient SELECT policy does not require an active session.
- Authenticated still has TRUNCATE privilege on `public.driver_payout_recipients`; the migration intended to revoke it is not represented.
- Refund submission/decision/list/claim RPCs do check active sessions, but the refund claim still lacks the newer booking -> payment -> refund lock-order implementation.
- Route-quota RPC does not enforce an active session.
- Scheduled reminder SECURITY DEFINER function still has default execute ACL, rather than the explicit client-role revocation.

### Driver and service readiness
- Driver availability has no additional trigger enforcing the matching city's compliance approval at the online boundary (the RPC does check licence/current vehicle documents).
- Trip start has no final service-area compliance trigger.
- Safety-document submission serialization and superseded vehicle-document approval triggers are absent.
- Motorcycle parcel booking RPC does not contain the newer service-area compliance gate.
- Driver discovery/notification, offer creation, passenger offer summary, stale offer withdrawal, driver-offline reconciliation and parcel pickup revalidation controls from the remaining late-December migrations are not yet verified as present; several corresponding trigger/function objects are absent from production.

### What is already present
- Passenger refund request, admin refund list/decision, and refund submission claim RPCs each enforce an active TIMOVO session.
- The trip-earnings payout snapshot check constraint exists.
- Driver availability RPC already requires a current driver licence and at least one approved vehicle with current documents.
- The production nearby-driver function already excludes drivers with active trips and requires an active TIMOVO session (verified in the earlier audit).

These are read-only production catalog findings. They do not authorize a live patch. Because the latest production migration registry ends at `20261223065554`, the 29–31 December controls must be reconciled and tested in an isolated database before any controlled release. In particular, do not initiate live transfers or refunds while payout claim hardening remains unverified.

## Exact production check of remaining dispatch and refund-recovery controls

The live definitions were checked directly for the remaining 30 December migrations. Confirmed absent:
- Compliance gate in `customer_find_nearby_drivers` (the existing function does require an active session, but does not check city/service compliance).
- Compliance gate in new-booking driver notifications.
- Driver-offer compliance trigger.
- Pending-offer withdrawal triggers when service compliance/city activation is lost.
- Pending-offer withdrawal when a driver's current licence becomes invalid.
- Passenger offer-summary compliance gate.
- Fail-closed Paystack refund claim behavior for an already-persisted provider refund ID/reference/status.
- Per-passenger advisory lock for trip-share quota serialization.
- Stale driver-presence cleanup function/job.

This refines the previous summary: the nearby-driver function's session and active-trip protections exist, but its new city/service compliance condition does not. Likewise, the refund RPC has active-session and booking/payment/refund lock-order checks, but it does not yet contain the later "existing provider identity means reconcile-only" safeguard.

The checks are based on the live function bodies and trigger catalog, not filename-only inference. No production object or data was changed.

## Current production launch-readiness snapshot (read-only)

A fresh production query returned:
- Approved drivers: **0**
- Approved vehicles: **0**
- Service-area compliance records: **0**
- Compliance-ready city/service modes: **0**
- Active driver-presence records updated within 90 seconds: **0**
- Nigerian service-city rows: **233 total, 31 active**

Therefore no city/service can currently be treated as dispatch-ready, even before the missing late-December enforcement controls are repaired. The service-city list is not proof of legal or operational launch approval. Driver recruitment can proceed separately, but do not enable live rides or motorcycle parcel dispatch until verified drivers, vehicles, local compliance evidence and all server-side gates are in place.

## Schema-replay workflow scope finding

Inspection of `.github/workflows/full-schema-replay.yml` confirms that the workflow does not automatically replay all branch migrations. After restoring the live schema-only baseline, it applies a manually curated list of 20 feature migration files, then applies three single-active-session migrations. It then runs targeted schema, RLS, Auth/Storage and feature-contract checks. The workflow does not enumerate all branch migration files, compare them with the source `supabase_migrations.schema_migrations` registry, or apply every migration absent from that registry. Therefore, even a successful run of this workflow would validate only its selected replay set and targeted assertions—not the full development-branch migration chain. The 39 late-December migration files identified above are not included in its explicit replay list.

## CI evidence correction

The pull-request history for commit `6a6686e32c8142e148567fb3a1bc41f498834e31` contains 24 successful PR workflows and no full schema-replay workflow. The latest verified PR commit `12056d127de15cdd0a0f296cb3d2f9cb0e190a51` contains 25 successful PR workflows, also without a full schema-replay workflow.

An earlier PR description claimed a complete Supabase schema replay passed on the former commit. That claim was unsupported by the recorded PR workflow history and has been corrected in the PR description.

## Required next steps

1. Produce a reviewed schema-only baseline of the existing application schema, including tables, constraints, indexes, functions, triggers, grants, RLS policies, Storage bucket metadata and Storage policies. Exclude all production rows and secrets.
2. Reconcile all 246 branch migration files against the 310 production registry entries using exact names, known historical aliases and schema effects. Resolve the 39 late branch-only migration records explicitly.
3. Provision an isolated Supabase test environment only after its cost and owner are clear. Do not use production or another project as staging.
4. Apply the reviewed baseline and the intended migration sequence in that isolated environment; test Auth, Storage, RLS, MFA/session cases, workflows and concurrency using synthetic accounts and records.
5. Record the exact tested commit, migration output, schema diff and test results before closing this release blocker.

## Safety boundary

- No production SQL, migration, policy, function, Auth setting, Storage object, payment or payout was changed by this inventory.
- Do not apply the 39 late migrations to production as an experiment.
- No PR merge or Cloudflare production deployment is authorised by this document.
- TIMOVO remains unverified for public launch until the integrated migration and operational gates pass.


## Duplicate-prefix effect review — payout webhook overlap (30 December 2026)

A source-level review of the colliding `20261223043500` and `20261223045500` migrations found a concrete order-sensitive overlap:

- `20261223043500_reconcile_reversed_driver_transfers.sql` replaces `public.record_paystack_driver_transfer_event(...)` and accepts `pending`, `otp`, `success`, `failed`, and `reversed`.
- `20261223045500_driver_payout_transfer_initiation_claim.sql` also replaces that same RPC and additionally accepts `rejected`, records rejection failure reasons, and timestamps rejected terminal states.
- If the earlier-prefix reconciliation migration is applied after the initiation-claim migration, it can replace the shared function with a definition that rejects the `rejected` provider status. Equal version prefixes do not define a deterministic replay order, so this is a real migration composition defect—not merely a naming collision.

**Branch correction:** `20261223043500_reconcile_reversed_driver_transfers.sql` now accepts `rejected`, records its failure reason, and timestamps the rejected terminal state. A regression test, `scripts/test_duplicate_transfer_migration_compatibility.mjs`, asserts that both colliding definitions preserve the same rejected-state behavior. The migration collision CI workflow runs this test alongside the filename collision inventory.

This correction makes the two inspected webhook definitions compatible with respect to the rejected status. It does **not** resolve the duplicate version prefixes, establish the complete dependency order, prove the full schema replay, or authorize applying either migration to production. The other 12 collision groups still require individual SQL-effect and dependency review. No production database was changed.


## Duplicate-prefix effect review — cancellation review trigger overlap (30 December 2026)

A source-level review of the two `20261223031000` migrations found both replace `public.record_driver_cancellation_review()`:

- The assignment-cleared migration records the previously assigned driver from `OLD.driver_id`, including when the new booking row has already cleared its driver assignment.
- The actor-classification migration added `cancelled_by_role` and classified passenger, driver, and unknown actors, but its original trigger condition also required `NEW.driver_id IS NOT NULL`. That could skip the cancellation precisely when assignment was cleared.
- If the two same-version files were applied in either order, the last function definition could change whether those records were captured and whether actor classification was retained. The first file also needed to establish the role column before a function that writes it could compile.

**Branch correction:** both files now establish `cancelled_by_role` before defining the trigger and install the same function body. The shared body preserves `OLD.driver_id`, classifies the actor using the prior passenger and driver IDs, and records unknown actors safely. A regression test checks the shared function body and required behavior in both files.

The migration collision CI workflow now runs both the filename inventory and the payout/cancellation compatibility regression script. This review and correction cover two collision groups only. Eleven other duplicate-version groups still need effect/dependency review. The migration sequence remains unapproved for production replay; no production database was changed.


## Duplicate dispatch-notification trigger recreated after cleanup (30 December 2026)

A cross-group ordering review found that `20261214140000_remove_duplicate_driver_offer_notifications.sql` drops the legacy `trg_notify_driver_offer_changes` trigger, but the later `20261215170000_notify_driver_offer_negotiation_changes.sql` migration recreated it. The newer `20261215170000_add_transactional_dispatch_offer_notifications.sql` also installs `trg_notify_dispatch_offer_events`. With both active, a single offer insert/update could generate duplicate notifications.

**Branch correction:** the later legacy migration now explicitly drops (and does not recreate) `trg_notify_driver_offer_changes`. The transactional dispatch notification trigger remains the active notification path. The compatibility regression script now asserts this relationship. This is a cross-prefix ordering defect, not an additional duplicate numeric-prefix group. CI must still confirm the new regression run. No production database was changed.


## Duplicate-prefix groups reviewed: `20261214130000` and `20261214133000` (31 December 2026)

Source-level object review of these two groups found no direct same-prefix object replacement:

- `20261214130000`: scheduled-dispatch negotiation functions, cancelled-booking refund selection, and verified-driver discovery indexes touch distinct named functions/indexes within the group.
- The `driver_counter_customer_offer` function is also replaced by the later `20261214160000_revalidate_driver_eligibility_when_countering_fares.sql`. The later definition retains the scheduled-pickup time-window checks while adding current driver, vehicle/license, service-area, active-trip and fresh-presence eligibility checks. This is an intentional later hardening replacement based on source comparison, not a duplicate-prefix collision.
- `20261214133000`: support/refund foreign-key indexes are distinct from the dispatch RPC definitions (`customer_accept_driver_offer`, `driver_respond_to_counteroffer`, and `driver_submit_fare_offer`). No same-prefix function, trigger, policy or constraint replacement was identified in these two files during this review.

This is a source-level overlap review only; it does not prove the complete migration chain is replayable or that production schema matches the branch. The migration-version guard remains necessary, and the remaining duplicate-prefix groups still require review.


## Cancellation-review duplicate-prefix recovery (31 December 2026)

The two distinct migrations sharing prefix `20261223032000` perform separate required changes: one widens `driver_cancellation_reviews.cancelled_by_role` to include `admin_or_system`; the other requires AAL2 MFA for administrator access to cancellation reviews and payment disputes. A migration runner that records only one migration per version could otherwise leave one of these effects unapplied.

**Forward reconciliation added:** `20261231230000_reconcile_driver_cancellation_mfa_and_actor_role.sql` independently enforces the complete actor-role constraint and recreates both administrator policies with AAL2 checks. It is idempotent with respect to the intended final state and does not rewrite the historical duplicate migration files. The trip-lifecycle contract test now asserts both protections in the forward migration.

Commit: `8e222a2f99c4e2d4da4ec34673bb003dfc7600bc` (migration); regression assertions: `59fbb6ece97a3eb44541bf8fbe16dc779bbd661a`.

**Important:** this forward reconciliation does not make the 13 duplicate version groups safe for full migration replay or `db push`. The original collision still requires a controlled history repair, and the new migration/test must pass the current CI run before being marked validated. No production database was changed.


## Declined driver-compensation recovery (31 December 2026)

The duplicate `20261223040500` prefix covers two separate changes: FairFare readiness reporting and the correction that stores declined driver-compensation decisions with a NULL amount instead of a placeholder ₦1. If only one file is recorded for that migration version, the compensation correction may be omitted.

**Forward reconciliation added:** `20261231240000_reconcile_declined_driver_compensation_amount.sql` drops the old NOT NULL/amount constraint, backfills historical declined rows to NULL, applies the corrected amount invariant, and reinstates the compensation-decision function with administrator AAL2 enforcement. The backfill occurs before the new check constraint so pre-existing placeholder rows cannot block the migration.

Regression assertions cover the historical backfill, declined/approved amount invariants and MFA requirement. No production database was changed. The original duplicate version group remains a migration-history repair item; this forward migration does not make full replay safe.


The same `20261223040500` collision also risks omitting the FairFare operational-readiness RPC if only the compensation correction is recorded. A separate forward migration, `20261231250000_reconcile_fairfare_readiness_rpc.sql`, now restores `admin_get_fairfare_readiness()` with administrator MFA, session validation, verified 72-hour Nigerian fuel-price coverage, approved driver/vehicle cost-profile checks, payout-recipient checks and active-city coverage. Its execution grant remains limited to authenticated users, with the function enforcing admin MFA internally. Regression assertions cover the recovered RPC and key readiness safeguards. This is a recovery path, not a claim that the duplicate historical migration version is repaired.
