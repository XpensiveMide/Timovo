# TIMOVO Migration Source Review Notes — 2 January 2027

This is a review ledger for the 21 same-name migration pairs whose SQL tokens differ between the current branch source and the exact SQL preserved from the production migration registry. It supplements, and does not replace, `MIGRATION_FORWARD_REPLAY_MANIFEST_20270101.json`.

## Review 1 — scheduled trip participant reminders

**Migration:** `20261223141000_scheduled_trip_participant_reminders.sql`  
**Production source:** `docs/MIGRATION_PRODUCTION_SOURCE_ARCHIVE_20270101.txt`, archive entry `scheduled_trip_participant_reminders`  
**Review status:** SEMANTICALLY REVIEWED; DETERMINISM FOLLOW-UP OPEN  
**Production mutation:** none

### Findings

- The reminder function body is unchanged in substance: it selects assigned scheduled bookings in the 24-hour, 1-hour and 15-minute reminder windows, creates deduplicated passenger and driver notifications, and does not assign drivers or change trip state.
- The source difference is in the cron-job upsert block. The preserved production source selects the job ID using `ORDER BY jobid LIMIT 1`, stores it in a variable, then alters that job or schedules a new one when none exists.
- The branch source checks `EXISTS` and passes a scalar subquery with `LIMIT 1` to `cron.alter_job`, but has no `ORDER BY`. That makes the selected job nondeterministic if duplicate rows with the same job name ever exist.
- The reviewed production schema snapshot had exactly one job with this name. Therefore the missing ordering did not change which job was selected in that snapshot. This observation is not a guarantee that duplicates can never occur.
- Neither version cleans up duplicate jobs. The branch difference should not be described as a duplicate-job prevention mechanism.

### Decision

Do not rewrite the historical migration or copy the archived production SQL over the branch file. Keep the source pair in the manual-review record. If a forward-only corrective migration is later approved, it should deterministically select the canonical job, inspect/remove duplicate jobs safely, and be tested against zero, one and multiple existing rows in a disposable database before any release. No production migration is authorised by this note.

## Remaining source review

After documenting Reviews 1–19, all 21 token-different source rows have now been examined and mapped to the 19 detailed reviews (Reviews 12 and 18 each cover two related rows). No source pair remains unexamined. Review 3 is the sole remaining product-intent decision: whether Osun should include Ikire, Ikirun, or both; neither town is to be removed or activated automatically. The 79 token-equivalent pairs are not thereby certified as semantically identical by PostgreSQL; the comparison is lexical normalization, not a PostgreSQL semantic parser. The 119 recovered historical SQL sources and 31 duplicate-version files remain baseline-present and excluded from individual forward replay.

## Current replay boundary

- The curated schema replay uses a read-only production schema/Storage snapshot restored into disposable local Supabase.
- It is not a from-zero replay of every historical migration.
- The latest run for the current PR head must pass before the current branch is considered replay-verified. Older successful runs recorded in the manifest apply only to their recorded commit SHAs.
- Production migration application remains unauthorized. Never replay the full branch migration directory or the historical source archive into production.


## Review 2 — Paystack refund aggregate reconciliation

**Production registry version:** `20261211045902_paystack_refund_reconciliation`  
**Branch migration:** `202612100014_paystack_refund_reconciliation.sql`  
**Follow-on branch migration:** `20261221131515_paystack_refund_observation_timestamp.sql`  
**Review status:** HISTORICAL SOURCE ORDER CONFIRMED; CURRENT-BASELINE REPLAY HAZARD DOCUMENTED  
**Production mutation:** none

### Findings

- The original production registry source and the corresponding historical branch migration define the fourth argument as `p_provider_updated_at`.
- The later migration `20261221131515_paystack_refund_observation_timestamp.sql` deliberately drops and recreates the same function signature with the renamed argument `p_observed_at`, while also changing the semantics from provider update time to TIMOVO's observation-start timestamp and inserting a reconciliation snapshot.
- Current production exposes the later `p_observed_at` function. The branch's older migration now correctly matches the original historical source, but that does **not** make it safe to replay by itself over a current-production schema baseline: PostgreSQL can reject `CREATE OR REPLACE FUNCTION` when the input parameter name differs for the same signature.
- The follow-on migration's explicit `DROP FUNCTION` then `CREATE FUNCTION` is the intentional historical transition. Do not remove it or rewrite either historical migration to collapse the two stages.
- The earlier note that the parameter-name correction alone made the migration safe against current production was too broad. It only restored fidelity to the original historical migration source.

### Decision

Preserve `p_provider_updated_at` in the original historical migration and preserve `p_observed_at` in the later forward migration. Keep both historical migrations excluded from independent replay against the current-production baseline unless the replay harness deliberately reconstructs the historical pre-transition state and applies the pair in order. If the migration is needed in a current-baseline replay, use a separately reviewed forward-only migration strategy; do not alter production history or drop/recreate the production function as a workaround.

## Review 3 — Osun selectable service-town source drift

**Production registry version:** `20261210124950_add_osun_towns`  
**Branch migration:** `202612100007_add_osun_towns.sql`  
**Review status:** DATA-VALUE DIFFERENCE IDENTIFIED; ADDITIVE RECONCILIATION REQUIRED  
**Production mutation:** none

### Findings

- The production registry source inserts `Ikire` and `Ile-Ife` as inactive Osun service-city rows.
- The branch source inserts `Ikirun` and `Ile-Ife` as inactive Osun service-city rows.
- The only data difference is `Ikire` versus `Ikirun`; both migrations use `ON CONFLICT (city, state, country) DO NOTHING`.
- This is not a harmless formatting difference. It changes which town is made selectable when the migration is applied to a clean schema.
- The archived production source is evidence that `Ikire` was the town in the production migration. It does not establish whether the later branch substitution to `Ikirun` was an intentional product decision or a correction to the original town list.

### Decision

Do not overwrite either historical migration and do not delete either town. Reconcile additively in a new forward-only migration after confirming the intended Osun service-town list: preserve the production `Ikire` row, add `Ikirun` as a separate inactive row if it is intended, and retain `Ile-Ife`. All remain inactive until service-area coverage, support and regulatory readiness are approved. This migration is not yet created because the exact product intent for the Ikire/Ikirun distinction has not been confirmed.


## Review 4 — FairFare quote object-name drift

**Production registry version:** `20261223013804`  
**Branch migration:** `20261223013804_fairfare_server_issued_quotes.sql`  
**Review status:** STRUCTURE AND ACCESS CONTROLS MATCH; OBJECT-NAME DRIFT CONFIRMED  
**Production mutation:** none

### Findings

- Compared the complete branch migration with the exact archived production registry SQL.
- Both define `private.fairfare_quotes` with the same columns, types, defaults, nullability, foreign keys, check expressions, RLS enablement, revokes and service-role grant.
- The only identified difference is the check-constraint name: branch uses `fairfare_quote_expiry_after_creation`; the archived production source uses `airfare_quote_expiry_after_creation`.
- The index name is identical in both sources: `fairfare_quotes_driver_booking_expiry_idx`. The earlier draft of this review incorrectly described the index name as different; that statement is corrected here.
- The check expressions and indexed columns are equivalent. No duplicate-index concern arises from the index name because the name matches exactly.
- The current replay manifest classifies this migration as baseline-present and excludes it from current-baseline forward replay. Preserve that exclusion; do not rename live production objects or replay this migration merely to align the constraint name.

### Decision

Classify as object-name drift with no identified runtime/schema-rule difference. Keep the production names as they are. Any future clean historical reconstruction may use the historically appropriate source, while current-baseline replay must continue to exclude this baseline-present migration. No corrective production migration is justified by this naming difference alone.


## Review 5 — automatic booking-expiry transaction wrapper

**Production registry version:** `20261214062504_add_automatic_expiry_for_unassigned_bookings`  
**Branch migration:** `20261214180000_add_automatic_expiry_for_unassigned_bookings.sql`  
**Related production migration:** `20261214062600_schedule_automatic_pending_booking_expiry`  
**Review status:** FUNCTION AND INDEX BODY MATCH; TRANSACTION-BOUNDARY DIFFERENCE DOCUMENTED  
**Production mutation:** none

### Findings

- Compared the branch SQL with the exact archived production registry SQL for `20261214062504`.
- The extension, two partial indexes, expiry function body, row-selection order, `FOR UPDATE SKIP LOCKED`, 200-row batch limit, cancellation fields/reasons, pending-offer rejection, function revokes and postgres execute grant are the same in substance.
- The branch wraps the migration's DDL/function/grants in explicit `BEGIN` and `COMMIT`; the archived production source does not contain those wrapper statements.
- The production history schedules the expiry function in a separate following migration (`20261214062600`), which first unschedules all existing jobs with the same name and then schedules one canonical per-minute job. The branch source contains only a commented scheduling example; this review must not conflate the function-definition migration with the separate scheduling migration.
- The wrapper difference is not a function-body or access-control difference. Whether it changes atomicity depends on how the migration runner executes each file; this source comparison alone does not establish the runner's transaction policy or prove that partial application was possible in production.
- The migration is baseline-present in the current production schema and must not be replayed against that current baseline.

### Decision

Classify the difference as transaction-wrapper-only at the source level, with runner-dependent atomicity impact not yet independently established. Preserve the historical source and current production state. Do not replay or add a corrective migration solely to remove/add wrapper statements. If historical reconstruction is needed, apply the expiry-definition and separate scheduling migrations in their recorded order and verify the final cron job count/name. No production migration is authorised by this note.


## Review 6 — duplicate-version Paystack open-attempt index

**Production registry version:** `20261214073542`  
**Branch migration:** `20261214120000_prevent_duplicate_open_paystack_attempts.sql`  
**Review status:** DUPLICATE-VERSION COLLISION; CURRENT PRODUCTION INDEX VERIFIED DIFFERENT FROM THIS REGISTRY ROW  
**Production mutation:** none

### Findings

- The branch source creates a partial unique index on `public.trip_payment_attempts (booking_id, provider)` for Paystack rows in `created` or `pending`.
- The archived registry source associated with version `20261214073542` instead creates the index on `(booking_id, payer_id)` under the same predicate.
- The registry version is not a unique historical identity: the same production history contains an earlier migration `20261211045646` that creates the provider-key index. The read-only current production snapshot has the provider-key index, not the payer-key index.
- This is a duplicate-version/history collision, not evidence that the branch index is wrong for current production. Replaying either duplicate-version file against the current baseline is unsafe and could create a second unique index or fail on existing data.
- The current index's business effect is to prevent more than one open Paystack attempt for a booking/provider pair. A payer-key index would express a different uniqueness boundary when payer identity differs.

### Decision

Keep the current provider-key index as observed in production. Exclude this duplicate-version migration from current-baseline replay. Preserve the historical registry record and document the collision; do not rename, drop or rebuild the production index based on this duplicate version alone. A future payment-model change must explicitly decide whether uniqueness is per booking/provider or per booking/payer and test multi-payer cases.

## Review 7 — malformed duplicate-version driver-presence migration

**Production registry version:** `20261214114607`  
**Branch migration:** `20261214133000_require_fresh_driver_presence_for_dispatch.sql`  
**Review status:** SOURCE FILE TERMINATOR DEFECT; DUPLICATE-VERSION COLLISION; CURRENT BASELINE EXCLUSION REQUIRED  
**Production mutation:** none

### Findings

- The branch file contains the `customer_accept_driver_offer`, `driver_respond_to_counteroffer` and `driver_submit_fare_offer` function definitions but ends at the dollar-quote terminator `$function$` without the required terminating semicolon for the final `CREATE OR REPLACE FUNCTION` statement.
- The drift inventory identifies this as a duplicate-version group and the file is already classified as baseline-present/excluded from curated current-baseline replay.
- The archived production registry record for the same version is a distinct source definition, so the duplicate version must not be treated as a reliable one-to-one mapping to this branch file.
- The branch's later migrations further evolve these RPCs (including FairFare quote enforcement and later dispatch/compliance guards). This intermediate file must not be judged as the final runtime behavior or applied in isolation.
- The missing terminator is a concrete syntax defect in this branch file if executed as-is. Its baseline-present status prevents it from being selected by the curated replay, but any historical reconstruction that attempts to execute it must first select a verified canonical source rather than silently patching the recorded migration.

### Decision

Keep the malformed historical branch file out of all executable replay sets. Do not edit already-recorded historical migration text merely to make it parse. For a clean historical reconstruction, use the verified canonical registry source and subsequent migrations in dependency order; add a forward-only repair only if the final production catalog is independently shown to need one. No production change is authorised by this review.


## Review 8 — payout-candidate eligibility filters

**Production registry version:** `20261223033622`  
**Branch migration:** `20261223064000_admin_trip_earnings_payout_candidates.sql`  
**Review status:** CONSERVATIVE DUPLICATE-SUCCESS PAYMENT GUARD; COMMISSION FILTER REDUNDANT UNDER QUOTE CONSTRAINTS  
**Production mutation:** none

### Findings

- Compared the full branch migration with the exact archived production registry SQL. Both define the same MFA-protected, active-session administrator payout-candidate RPC, the same completed-trip / driver / vehicle / NGN / consumed-FairFare-quote checks, the same exact Paystack payment match, active payout-recipient check, transfer/ledger exclusion and ordering/limit.
- Branch adds a FairFare commission-rate check requiring a non-null rate between 0 and 0.25. The archived FairFare quote table definition already declares `commission_rate NOT NULL CHECK (commission_rate >= 0 AND commission_rate <= 0.25)`; therefore this extra predicate is logically redundant under the declared schema constraints. It is harmless defense-in-depth if data is only admitted through constraint-respecting writes.
- Branch also requires exactly one successful Paystack payment attempt for the booking and customer. This is a meaningful eligibility restriction absent from the archived function. It prevents a payout candidate from being surfaced when the booking has multiple successful charge records, avoiding ambiguous duplicate-charge settlement.
- The predicate counts all `status='succeeded'` Paystack attempts for that booking/customer, including a succeeded attempt whose `amount_refunded` is non-zero. Thus a fully refunded successful attempt plus a later valid successful charge is also blocked. This is conservative and avoids automatic payout while a duplicate/refund history exists, but it can hold a legitimate replacement-payment case for manual reconciliation.
- The existing `supabase/tests/trip_earnings_payout_ledger_idempotency_test.sql` exercises one valid successful charge, duplicate successful charges, a refunded success plus a second successful charge, commission above 25%, and rejection of a passenger counteroffer as a driver-set payout. The test explicitly expects the refunded-success-plus-valid-success case to remain excluded. This is useful coverage of the chosen conservative policy, not evidence that manual resolution exists for every such case.

### Decision

Retain the one-successful-charge guard as a deliberate conservative payout-safety control; do not relax it by counting only unrefunded attempts without a separately approved duplicate-charge/refund policy and tests. Keep the redundant commission predicate as harmless defense-in-depth, while recognizing the quote table's constraints are the primary invariant. Ensure the admin payout workflow can identify and manually reconcile held bookings so legitimate replacement-payment cases are not silently lost. Preserve baseline-present exclusion; do not replay this migration against current production. No production mutation or payout action was performed.


## Review 9 — legacy driver-offer notification trigger superseded by transactional event trigger

**Production registry version:** `20261214075301`  
**Branch migration:** `20261215170000_notify_driver_offer_negotiation_changes.sql`  
**Branch replacement:** `20261215170000_add_transactional_dispatch_offer_notifications.sql`  
**Review status:** HISTORICAL TRIGGER REPLACEMENT; FINAL EVENT TRIGGER IS THE ACTIVE SEQUENCE TARGET  
**Production mutation:** none

### Findings

- The archived production source for registry version `20261214075301` creates `public.notify_driver_offer_changes()` and trigger `trg_notify_driver_offer_changes`. It emits generic driver-offer and negotiation notifications, and uses `auth.uid() = new.driver_id` to distinguish one accepted-offer path.
- The branch file at the matching timestamp does not preserve that old trigger. It redefines the legacy function, explicitly drops `trg_notify_driver_offer_changes`, and states that the transactional dispatch notification trigger is the single source of truth.
- The branch sibling migration creates `public.notify_dispatch_offer_events()` and `trg_notify_dispatch_offer_events`, with notifications based on the newer event model and actor identity. It is therefore not a simple rename of the old trigger: notification types, text, event conditions and accepted-offer actor classification differ.
- The production archive also contains a later registry source, `20261214075604_notify_driver_when_passenger_declines_revised_fare`, which defines the newer `notify_dispatch_offer_events` function. The current production trigger name was independently recorded in the prior source review as `trg_notify_dispatch_offer_events`.
- The branch's drop of the legacy trigger must be interpreted together with the sibling/newer event-trigger migration and subsequent sequence, not as a standalone removal of all driver-offer notifications. Replaying only the legacy source or only the drop migration would produce the wrong notification architecture.

### Decision

Treat the legacy trigger as superseded. Preserve the branch sequence that removes `trg_notify_driver_offer_changes` and installs/maintains the transactional `trg_notify_dispatch_offer_events` path. Do not recreate the legacy trigger, replay either duplicate-prefix historical file independently, or infer that the two notification functions are behaviorally identical. Current-baseline replay must continue to exclude the baseline-present migration. No production change is justified by this source comparison alone.


## Review 10 — support-case priority constraint evolution

**Production registry version:** `20261223043319`  
**Branch migration:** `20261223043500_support_case_audit_and_admin_triage.sql`  
**Review status:** REQUIRED SCHEMA / RPC VALIDATION ALIGNMENT  
**Production mutation:** none

### Findings

- The archived production registry source creates the support audit and private-note tables, audit triggers and MFA-protected `admin_triage_support_case` RPC. The RPC explicitly accepts `normal`, `high` and `urgent` priorities.
- The matching branch migration adds/replaces `support_cases_priority_check` so the table accepts those same three values before creating the audit tables and triage RPC.
- Without the branch constraint expansion, the RPC could accept `high` but the underlying `support_cases` row constraint could reject it during the update. This is a schema/function consistency issue, not cosmetic drift.
- The existing `supabase/tests/support_case_triage_test.sql` checks that the live priority constraint includes `high`, that the private notes and audit tables have RLS and no direct anon/authenticated reads, that the RPC grants are correct, and that triage requires MFA and records an internal note/audit event.
- The read-only production catalog review recorded that the current production priority constraint already allows all three values. The migration is baseline-present and must not be replayed over that current state.

### Decision

Preserve the branch's priority constraint expansion as a required prerequisite for the triage RPC. Keep the migration excluded from current-baseline replay because the production schema already contains the intended three-value constraint. Do not downgrade the RPC to two priority values or remove the test. No production mutation is authorised by this review.


## Review 11 — Paystack `rejected` transfer status and approval-stage mapping

**Production registry version:** `20261223023653`  
**Branch migration:** `20261223043500_reconcile_reversed_driver_transfers.sql`  
**Later branch implementation:** `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`  
**Related guard:** `20261229120000_guard_payout_transfer_status_transitions.sql`  
**Review status:** DORMANT APPROVAL-STATUS SUPPORT; NO ACTIVE URL-APPROVAL FLOW VERIFIED  
**Production mutation:** none

### Findings

- The archived production registry source accepts `pending`, `otp`, `success`, `failed` and `reversed`; the branch adds `rejected` to the accepted status set, records a failure reason for it and stamps the local verification/observation time.
- Paystack's current transfer documentation distinguishes `rejected` from ordinary processor failure: when URL approval is enabled, Paystack first places the external transfer in `received` while awaiting the merchant approval endpoint; an HTTP 400 response from that endpoint makes the external transfer `rejected`, while HTTP 200 makes it `pending`. The provider's `rejected` status is therefore an approval decision, not one of the usual processor webhook outcomes. <https://docs-v2.production.paystack.co/docs/transfers/how-transfers-work/>
- The branch's internal state machine has no `received` state. It allows internal `initiating` → `rejected`, which can represent the merchant's rejection while Paystack's external status is `received`; it should not be interpreted as proof that the Paystack `received` state was stored locally.
- The inspected TIMOVO `admin-initiate-driver-payout`, `admin-reconcile-driver-payout` and `admin-finalize-driver-payout` functions do not send `rejected` to the event RPC. Their verified-status allowlists include `pending`, `otp`, `success`, `failed` and `reversed`, but not `rejected`. No Paystack approval-URL handler or configured dashboard URL was identified in the inspected code. Thus the extra status support is not shown to be an active end-to-end feature.
- The state-machine test asserts that `initiating` → `rejected` is allowed and that `rejected` is terminal. It does not test an authenticated Paystack URL-approval request, the request's reference/amount binding, or the HTTP 400 response path.
- The later event RPC's `rejected` branch sets `verified_at` to `coalesce(p_verified_at, now())`. For an approval rejection this timestamp is an observation/decision timestamp, not proof of a successful bank transfer. No payout ledger entry is created for rejection.

### Decision

Retain the terminal `rejected` state as a valid future approval outcome, but do not claim Paystack URL approval is configured or tested. Do not map `rejected` to `failed`, `reversed` or a paid state. Before enabling URL approval, implement and test a dedicated approval endpoint that validates the Paystack request against the exact initiating transfer reference and amount, records the internal `initiating` → `rejected` transition before returning HTTP 400, and records approval before returning HTTP 200. Verify the actual Paystack dashboard setting and use Paystack's documented request-authentication mechanism. Keep live payouts disabled until this path and the complete transfer state machine are verified. The current migration remains baseline-present; do not replay it independently. No production change or transfer was made.


## Review 12 — generated driver-net column in Paystack payout ledger insertion

**Production registry version:** `20261223033245`  
**Branch migration:** `20261223062000_reconcile_trip_earnings_payouts.sql`  
**Follow-on webhook migration:** `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`  
**Ledger schema:** `20261223034500_verified_driver_payout_ledger.sql`  
**Regression test:** `supabase/tests/trip_earnings_payout_ledger_idempotency_test.sql`  
**Review status:** MATERIAL PRODUCTION DEFECT CORRECTED IN BRANCH; TESTED THROUGH DISPOSABLE SCHEMA FIXTURE

### Findings

- The production registry source for the transfer-event recorder explicitly inserts `driver_net` into `public.driver_payout_ledger`.
- The ledger schema defines `driver_net` as a stored generated column: `GENERATED ALWAYS AS (gross_fare-platform_fee)`. PostgreSQL rejects an explicit value for a generated-always column in an ordinary INSERT. Therefore, when a verified Paystack trip-earnings transfer succeeds, the production recorder can fail at ledger insertion even though the provider transfer itself has already succeeded.
- The branch version of `20261223062000` removes `driver_net` from both the INSERT column list and VALUES list. The later branch webhook implementation `20261223065000` also omits the generated column. The generated value is derived by PostgreSQL from gross fare less platform fee.
- The disposable payout integration test constructs the same generated-column schema and includes both migrations, later payout guards, recipient snapshots and driver-set-fare reconciliation. It asserts the generated ledger value and exercises duplicate success/reversal/stale event behavior. This is a targeted fixture test, not a production database execution.
- The historical production source also contains the same surrounding booking/payment locks and eligibility checks; the meaningful correction is to stop explicitly writing the generated column. This review does not establish that every production payout edge case is fixed or that live transfers are safe to enable.

### Decision

Retain the branch correction and its generated-column regression test. Do not restore the production INSERT form. Because the migration is already represented in the production baseline and its historical replay could reintroduce the defect, do not replay it independently. The forward-only reconciliation path must retain the corrected recorder definition. Keep live driver payouts locked until the complete payout workflow, provider event ordering, reversal handling, refund concurrency and end-to-end Paystack verification are independently passed and explicitly approved. No production SQL or transfer was executed.


## Review 13 — support-case booking ownership error SQLSTATE

**Production registry version:** `20261214082559`  
**Branch migration:** `20261215190000_create_secure_support_case_center.sql`  
**Review status:** AUTHORIZATION ERROR-CODE CLARIFICATION; NO POLICY CHANGE

### Findings

- The archived production function `customer_open_support_case` rejects a booking attachment when the booking does not exist or belongs to neither the authenticated customer nor driver. The branch retains the same ownership predicate and rejection message, and explicitly sets PostgreSQL SQLSTATE `42501` (insufficient privilege) on that rejection.
- The branch does not widen access, alter the ownership test, or change the authenticated role required to call the function. The function remains a security-definer RPC with its existing checks.
- The current `index.html` support/dispute caller displays `error.message` with a generic fallback and does not branch on SQLSTATE or depend on the prior database error code.
- The change therefore makes the denial machine-classifiable as an authorization failure without changing the authorization decision or user-facing message. It is a narrow correctness improvement.
- Other differences in the migration are formatting/statement grouping; the reviewed authorization delta is the explicit SQLSTATE.

### Decision

Retain the explicit `42501` authorization SQLSTATE. No client compatibility change is required based on the inspected caller. The migration is baseline-present and must not be replayed independently over current production. No production change was made.


## Review 14 — temporary direct-write privilege expansion in driver-protection ledger

**Production registry version:** `20261223014423`  
**Branch migration:** `20261223023000_driver_cancellation_protection_review_ledger.sql`  
**Follow-on hardening:** `20261223025500_admin_mfa_driver_protection_review_workflow.sql`, `20261223032000_require_admin_mfa_for_driver_protection_reviews.sql`, and `20261231230000_reconcile_driver_cancellation_mfa_and_actor_role.sql`  
**Review status:** INTERMEDIATE PRIVILEGE EXPANSION; FINAL SEQUENCE RESTORES MFA/ACTIVE-SESSION CONTROL  
**Production mutation:** none

### Findings

- The exact archived production source grants authenticated users `SELECT` on `public.driver_cancellation_reviews`; it does not grant direct `INSERT`, `UPDATE` or `DELETE`. It creates an `admin_manage_cancellation_reviews` permissive `FOR ALL` policy scoped to rows whose admin identity exists in `public.admin_users`, but that policy alone cannot confer table privileges that the role does not hold.
- The matching branch migration instead grants authenticated users `SELECT, INSERT, UPDATE, DELETE` and creates the same admin `FOR ALL` policy without an active-session or AAL2 condition. During this intermediate migration state, an authenticated admin can therefore write directly through the policy without the later MFA/session-gated RPC workflow. This is a real privilege expansion relative to the archived production source, not just a statement-grouping difference.
- The next branch migration `20261223025500` revokes authenticated `INSERT, UPDATE, DELETE`, drops the direct admin-write policies, and installs cancellation-review list/review RPCs that require an active TIMOVO session, an admin row and AAL2. It deliberately does not yet install the payment-dispute review RPC; that arrives in `20261223030000`. The accompanying `scripts/test_admin_driver_protection.mjs` asserts this intermediate no-direct-write gap for payment disputes and the MFA-gated replacement.
- Later migration `20261223032000` restores admin row policies with AAL2 checks; the later uniquely versioned reconciliation `20261231230000` replaces them with policies requiring active session, admin identity and AAL2 in both `USING` and `WITH CHECK`. The latter also reconciles the actor-role column and constraint. The final branch policy is therefore more restrictive than the intermediate version and includes the active-session check.
- The branch's test contract checks that authenticated direct DML remains revoked, admin write paths use MFA RPCs, and the later policies include both active-session and AAL2 predicates. The test is source-contract coverage; it does not by itself prove every migration boundary was atomically applied in production.

### Decision

Retain the final branch architecture: no authenticated direct DML on either driver-protection table; administrator review through active-session/AAL2-gated RPCs and policies. Treat `20261223023000` only as an intermediate historical step in its complete ordered sequence. Do not apply it alone, cherry-pick it without `20261223025500`, or replay the archived production version over the current baseline. Before any future deployment, keep the sequence and regression test together and verify the migration runner's transaction/failure behavior so a partially applied sequence cannot leave the temporary direct-write grant exposed. No production change was made.


## Review 15 — destination-coordinate column statement grouping

**Production registry version:** `20261215205442`  
**Branch migration:** `20261215193000_add_destination_coordinates.sql`  
**Review status:** TOKEN/STATEMENT-GROUPING DIFFERENCE ONLY  
**Production mutation:** none

### Findings

- The archived production source adds nullable `destination_latitude double precision` and `destination_longitude double precision` columns to `public.bookings`, drops the existing `bookings_destination_coordinates_valid` constraint if present, then adds the constraint.
- The branch source performs the same two nullable column additions in a single `ALTER TABLE` statement rather than two separate statements.
- Both sources install the same constraint expression: either both destination coordinates are null, or latitude is between -90 and 90 and longitude is between -180 and 180. Column types, nullability, constraint name and validation semantics match.
- No additional default, index, trigger, grant, RLS or data transformation difference was found in either source.

### Decision

Classify as statement grouping only; no semantic schema difference identified. Retain the branch form. No corrective migration or production action is required. This lexical comparison does not establish migration-runner atomicity; the branch's single ALTER statement makes the two column additions one statement, while both versions separately drop and add the constraint.


## Review 16 — safe optional Supabase Storage relation lookup

**Production registry version:** `20261221071933`  
**Branch migration:** `20261221000100_enforce_live_auth_session_for_rls.sql`  
**Review status:** SAFER OPTIONAL-RELATION GUARD; PRESERVE BRANCH CHANGE  
**Production mutation:** none

### Findings

- The two sources define the same `private.timovo_session_is_active()` function and the same user-scoped `public.timovo_validate_active_session()` RPC, with matching security-definer/invoker modes, search paths, grants and revokes.
- Both sources iterate over RLS-enabled public tables and add the same restrictive authenticated policy using the live-session helper. Both add the same restrictive authenticated policy to `storage.objects` when the Storage relation exists and has RLS enabled.
- The only material source difference is how the optional Storage relation is checked. The historical production source tests `to_regclass('storage.objects')` and then separately compares a catalog OID to the direct cast `'storage.objects'::regclass`. The branch resolves `to_regclass('storage.objects')` once into a `regclass` variable, tests that variable for NULL, and uses the resolved OID for the catalog check.
- The branch avoids evaluating a direct relation-name cast when the optional Storage schema/relation is absent. A direct regclass cast can raise an undefined-relation error before a boolean guard can protect it, depending on planning/evaluation. Resolving once with `to_regclass` is the robust optional-object pattern.
- The subsequent dynamic policy statement is identical in intent and targets `storage.objects` only after the relation and RLS checks succeed. No broader storage privileges are granted by this change.

### Decision

Retain the branch's resolved-regclass guard. It preserves the intended policy behaviour when Storage is installed and makes the migration safe when the optional relation is absent. No corrective migration is required. Keep a migration test case for both environments: Storage relation present with RLS enabled, and Storage relation absent. This source review does not itself prove those two runtime fixtures have both been executed. No production change was made.


## Review 17 — driver payment-dispute resolution RPC moved to a later migration boundary

**Production registry versions:** `20261223015746` and follow-on `20261223015752`  
**Branch migrations:** `20261223025500_admin_mfa_driver_protection_review_workflow.sql` and `20261223030000_store_driver_payment_resolution_reference.sql`  
**Review status:** INTENTIONAL FAIL-CLOSED MIGRATION BOUNDARY SPLIT  
**Production mutation:** none

### Findings

- The archived production migration `20261223015746` revokes direct authenticated DML, drops the permissive admin-write policies, and creates MFA/active-session-gated list/review RPCs for cancellation reviews and payment disputes. Its initial `admin_review_driver_payment_dispute` RPC accepts a resolution reference but does not persist it.
- The archived follow-on migration `20261223015752` adds `resolution_reference` and replaces the payment-dispute review RPC so a `resolved_driver_paid` outcome persists the supplied reference. The subsequent historical migration `20261223015915` disables driver-paid closure until a verified payout ledger exists.
- The branch's `20261223025500` performs the direct-DML revocations, drops direct-write policies, and creates MFA/active-session-gated list RPCs, but intentionally does not create the payment-dispute review RPC. The next migration `20261223030000` adds the reference column and creates the final reference-aware RPC.
- Thus, during the branch's intermediate boundary, authenticated users cannot write directly and no replacement dispute-review write RPC exists. This is a fail-closed temporary loss of admin write capability, not an authorization bypass. The final branch state includes the reference-aware RPC.
- `scripts/test_admin_driver_protection.mjs` explicitly asserts that direct DML is revoked before the later RPC exists, and that the later RPC requires an active TIMOVO session, admin identity and AAL2; it also checks the required payout reference and conditional state update. The next paid-closure guard migration disables `resolved_driver_paid` until a verified payout record exists.
- The branch split therefore changes the intermediate migration boundary, but preserves the final security posture and makes the intermediate state more restrictive than an immediately available dispute-review RPC. This review does not claim a test was executed on the latest branch head; CI remains pending.

### Decision

Retain the branch split and its explicit fail-closed test contract. Keep the ordered sequence `20261223025500` → `20261223030000` → `20261223030500` together. Do not reintroduce the earlier payment-dispute write RPC in the first migration merely to match the historical boundary, and do not allow driver-paid closure without a verified payout record. No production change was made.


## Review 18 — duplicate-prefix assigned-driver cancellation capture migrations

**Production registry versions:** `20261223020018` and `20261223014753`  
**Branch migrations:** `20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql` and `20261223031000_classify_assigned_trip_cancellation_actor.sql`  
**Related final actor-classification sequence:** `20261223031500_classify_driver_cancellation_actor.sql` and `20261223032000_normalize_driver_cancellation_actor_classification.sql`  
**Review status:** DUPLICATE-PREFIX BRANCH FILES CONTAIN THE SAME MERGED CANCELLATION CAPTURE; HISTORICAL STEPS MUST NOT BE REPLAYED INDIVIDUALLY  
**Production mutation:** none

### Findings

- The two branch files with the same `20261223031000` version prefix are byte-identical and have the same Git blob SHA. Each makes `cancelled_by` nullable, adds the nullable `cancelled_by_role` column with the interim three-value check, and replaces `record_driver_cancellation_review()` with the same merged function. Running both files would therefore execute the same DDL/function replacement twice; the duplicate prefix is not two distinct implementation steps.
- The archived production version `20261223020018` only made `cancelled_by` nullable and captured a cancellation when the old row had an assigned driver. It did not classify the actor.
- The archived production version `20261223014753` added the interim actor-role column and classified passenger/driver/unknown, but its function additionally required `new.driver_id IS NOT NULL`. That condition can suppress the audit row when a cancellation clears the assigned driver in the same update.
- The merged branch function correctly keys capture to `old.driver_id IS NOT NULL`, classifies `new.cancelled_by` against the old customer and driver IDs, and does not require the new row to retain the driver assignment. It retains `ON CONFLICT (booking_id) DO NOTHING` and the fallback reason text. The function remains non-callable directly by public/anon/authenticated roles; it is intended for its trigger path.
- `scripts/test_admin_driver_protection.mjs` asserts the old-driver condition, absence of the new-driver condition, actor source, nullable cancellation actor, and the later final actor classification/normalization sequence. The later `20261223031500` and `20261223032000` migrations establish the final actor categories including `admin_or_system` and normalize the column constraint. This review does not claim that CI for the latest branch head has passed.

### Decision

Retain one canonical merged cancellation-capture implementation and the existing regression assertions. Treat both same-prefix files as duplicate-version artifacts, not independent forward steps; do not replay either historical source or both duplicate branch files over the current production baseline. Preserve the later actor-classification and normalization migrations in order. Before any release, ensure the migration manifest/replay workflow chooses a single canonical source for this duplicate prefix and validates the final trigger path. No production SQL or data was changed.


## Review 19 — unused local variable in safety and service-area compliance migration

**Production registry version:** `20261223042642`  
**Branch migration:** `20261223090000_safety_rate_limits_and_area_compliance_register.sql`  
**Review status:** UNUSED LOCAL DECLARATION REMOVAL ONLY  
**Production mutation:** none

### Findings

- Compared the complete branch migration with the archived production registry source, including the trip-safety reporting RPC, its one-hour/five-report limit, participant ownership checks, service-area compliance and audit tables, restrictive grants/RLS setup, and the administrator list/upsert RPCs.
- The only substantive source difference identified is that the archived source declares `v_existing jsonb` in `admin_upsert_service_area_compliance`, but never reads, assigns, or otherwise uses that variable. The branch removes that unused declaration.
- The eight required compliance keys, allowed status values, evidence-note minimum, note length limit, active-session/AAL2 administrator checks, upsert behavior, audit insert, and return payload are unchanged.
- No policy, grant, function signature, validation predicate, data mutation, or authorization behavior was changed by removing the unused variable.

### Decision

Retain the branch cleanup. No corrective SQL, compatibility shim, or production change is required. This source-only review does not certify the migration for independent replay over the current production baseline; the curated forward replay rules still apply.
