# TIMOVO production migration source token review — 1 January 2027

## Result

The 191 existing branch files whose normalized names match production registry entries were compared to the registry's exact stored SQL. 91 files are byte-identical; 100 are byte-different. All 100 production originals are preserved in `docs/MIGRATION_PRODUCTION_SOURCE_ARCHIVE_20270101.txt` and independently verified against the registry by SHA-256 and exact SQL text.

A lexical token comparison was then run over the 100 byte-different pairs. It removes line/block comments, ignores whitespace, case-folds unquoted SQL words, and preserves string literals, quoted identifiers, dollar-quote delimiters and operators. It found **79 token-equivalent pairs and 21 token differences**. This is a lexical comparison, not a PostgreSQL parser and not proof of semantic equivalence. All 21 token differences remain manual-review items; none are silently accepted for replay.

## The 21 token-different source pairs

- `202612100007_add_osun_towns.sql`
- `202612100014_paystack_refund_reconciliation.sql`
- `20261214120000_prevent_duplicate_open_paystack_attempts.sql`
- `20261214133000_require_fresh_driver_presence_for_dispatch.sql`
- `20261214180000_add_automatic_expiry_for_unassigned_bookings.sql`
- `20261215170000_notify_driver_offer_negotiation_changes.sql`
- `20261215190000_create_secure_support_case_center.sql`
- `20261215193000_add_destination_coordinates.sql`
- `20261221000100_enforce_live_auth_session_for_rls.sql`
- `20261223013804_fairfare_server_issued_quotes.sql`
- `20261223023000_driver_cancellation_protection_review_ledger.sql`
- `20261223025500_admin_mfa_driver_protection_review_workflow.sql`
- `20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql`
- `20261223031000_classify_assigned_trip_cancellation_actor.sql`
- `20261223043500_reconcile_reversed_driver_transfers.sql`
- `20261223043500_support_case_audit_and_admin_triage.sql`
- `20261223062000_reconcile_trip_earnings_payouts.sql`
- `20261223064000_admin_trip_earnings_payout_candidates.sql`
- `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`
- `20261223090000_safety_rate_limits_and_area_compliance_register.sql`
- `20261223141000_scheduled_trip_participant_reminders.sql`

## Specific reconciliation observations

- `202612100014_paystack_refund_reconciliation.sql`: the original registry parameter name differs from the later branch version. The current production RPC exposes `p_observed_at`, matching the current Paystack webhook caller, so a later production change reconciled this particular interface difference.
- `20261221000100_enforce_live_auth_session_for_rls.sql`: the branch version resolves `storage.objects` with `to_regclass` and uses the resolved relation, avoiding an unconditional regclass cast when Storage is absent. This is a forward hardening change; preserve both sources.
- `20261223025500_admin_mfa_driver_protection_review_workflow.sql`: the production source defines `admin_review_driver_payment_dispute`; the branch splits that function into the later `20261223030000_store_driver_payment_resolution_reference.sql`. The function exists in the branch's later migration and in the current production catalog; this is a migration-boundary change, not a missing final function.
- `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`: the production function explicitly inserts `driver_net` into `driver_payout_ledger`, while the current production column is `GENERATED ALWAYS`. The production function also lacks the branch's payout-transfer status-transition guard. The branch version omits the generated column and adds the guard (with its helper in `20261229120000_guard_payout_transfer_status_transitions.sql`). **This remains a production payout release blocker until the branch correction is approved, deployed, and verified in staging.** No payout was executed.
- `202612100007_add_osun_towns.sql`: a city-name literal differs (`Ikire` versus `Ikirun`); keep this as a data-quality review item rather than silently choosing one.

The remaining token-different pairs require individual object/function/policy and later-migration dependency review. The 79 token-equivalent pairs remain byte-different and are still archived; they are not overwritten or replayed.

## Safety and release disposition

- 310 production migration source texts are preserved: 119 recovered under `supabase/migrations/`, 91 byte-exact existing branch files, and 100 archived exact production originals.
- The 100-source archive is outside `supabase/migrations/` and is excluded from migration discovery and replay.
- Existing branch migration files were not overwritten. No historical migration was applied to production.
- The current branch's disposable schema replay passed, including the held financial direct-read migration's rollback-only test. This remains a curated baseline-forward replay, not a complete from-zero historical replay.
- PR #136 remains open and unmerged; production database, Cloudflare Pages and payment settings remain unchanged.

The complete per-file review of all 100 byte-different pairs, including the 21 token-different cases and their current evidence/dispositions, is recorded in `docs/MIGRATION_SOURCE_DRIFT_REVIEW_20270101.csv`. The companion `docs/MIGRATION_SOURCE_DRIFT_20270101.csv` retains the exact branch/production Git blob hashes and byte lengths. The corrected recursive comparison is 79 token-equivalent and 21 token-different.


## Additional payout state-machine contract review — 1 January 2027

A follow-up comparison of `20261223062000_reconcile_trip_earnings_payouts.sql`, `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`, `20261229120000_guard_payout_transfer_status_transitions.sql`, and `supabase/tests/payout_transfer_state_machine_test.sql` found a contract mismatch requiring resolution before live payouts:

- The webhook recorder accepts `rejected` as a provider status and attempts to persist it for any transfer state that is not already terminal.
- The transition helper permits `initiating → rejected`, but does not permit `pending → rejected` or `otp → rejected`.
- The current state-machine test asserts only `initiating → rejected`; it does not exercise a rejection event arriving after a transfer has reached `pending` or `otp`.

If Paystack can report rejection from either later state, the database trigger will reject the webhook update and leave the transfer state unreconciled. Confirm the provider's reachable status transitions, then align the helper and integration test with that contract. Do not simply widen transitions without provider evidence. This is a **release-blocking test gap / potential webhook reconciliation defect**, not a confirmed production incident. No migration or production state was changed.


## Paystack transfer-status contract correction — 1 January 2027

The earlier note about a possible `pending/otp → rejected` webhook transition has been refined against Paystack's current official transfer documentation:

- Paystack documents `pending` and `otp` as non-conclusive transfer states.
- `rejected` is specifically the result of the merchant's **URL approval** endpoint responding with HTTP 400 while the transfer is in the `received` approval state. It is not listed among the standard transfer webhook events.
- The documented standard transfer webhooks are `transfer.success`, `transfer.failed`, and `transfer.reversed`.
- TIMOVO's current webhook recorder accepts `rejected` as an input status, but its transition helper has no `received` state and only allows `initiating → rejected`. The current state-machine test asserts that same transition.

Therefore, the previously suggested `pending/otp → rejected` test is **not justified by the documented Paystack flow** and should not be added as an assumed valid transition. The concrete review question is instead whether TIMOVO actually configures Paystack URL approval. If it does not, remove or explicitly quarantine the unsupported `rejected` webhook input and keep the standard webhook status contract limited to the documented events/statuses. If URL approval is configured, model and test `received → pending/rejected/blocked` explicitly, including timeout and retry behavior. Confirm this from TIMOVO's actual Paystack configuration before changing the state machine. No production configuration or database was changed.

Official references checked: Paystack Developers, “How Transfers Work” (https://paystack.com/docs/transfers/how-transfers-work/) and “Single Transfers” (https://paystack.com/docs/transfers/single-transfers/). The docs distinguish the merchant URL-approval response from the standard transfer webhook event set.


## Cancellation-review migration boundary security review — 1 January 2027

Inspected the exact branch SQL for `20261223023000_driver_cancellation_protection_review_ledger.sql`, `20261223025500_admin_mfa_driver_protection_review_workflow.sql`, and `20261223030000_store_driver_payment_resolution_reference.sql`.

- The first migration grants authenticated users SELECT/INSERT/UPDATE/DELETE and installs an `admin_manage_cancellation_reviews FOR ALL` RLS policy based only on membership in `admin_users`; that policy does not check active session or AAL2.
- The immediately following migration revokes authenticated INSERT/UPDATE/DELETE, removes the broad admin policy, and replaces administrator review with SECURITY DEFINER RPCs that require an active TIMOVO session and AAL2.
- The subsequent migration adds the dispute resolution reference and defines the payment-dispute review RPC with the same active-session/AAL2 gate.

This confirms the recorded issue is a **migration-boundary exposure**, not a missing final-state control. Preserve the existing production final state. For any true from-empty rebuild, do not expose the intermediate broad DML policy to application traffic: use a reviewed, transactionally safe rebuild/maintenance sequence or a new forward-only hardening plan. Do not rewrite already-applied migration history or replay these baseline-present migrations over production. No live database was queried or changed in this follow-up inspection.


## Latest complete PR and curated replay cycle — 1 January 2027

The feature-branch head `f5497d0161ae910c1f9638cd4072902cb4768e00` completed all 28 GitHub Actions pull-request checks successfully (28 passed, 0 failed, 0 pending). The completed cycle includes Android debug APK build and packaged-APK smoke test (emulator install/launch was skipped), the custom schema replay, FairFare, single-session, driver activation, service safety, financial RLS, payout settlement, refund reconciliation, and trip lifecycle checks.

The custom schema replay was run as workflow `53104006842`, job `164443766083`. It restored a read-only production public/private schema and Storage settings into disposable local Supabase, replayed only feature migrations absent from the baseline, ran the session, dispatch-arrangement, scheduled-reminder, FairFare, financial rollback-only, and payout webhook integration checks, and shut down the disposable stack successfully. This is a curated baseline-forward replay; it is not a from-zero replay of every historical migration. No production migration was applied.

The forward replay manifest was refreshed at that earlier checkpoint. Its hash state has since advanced: the current manifest records SHA-256 digests for all 387 of 387 current branch migration SQL files. The earlier 268-unhashed statement below is historical and superseded by the latest manifest; it must not be used as the current hash status.

The branch remains open and unmerged. The historical token-difference review still has 21 cases requiring semantic/dependency review beyond lexical classification; the latest payout and cancellation-boundary notes are additional focused inspections, not a claim that all 21 are closed.


## Scheduled reminder cron migration — focused follow-up

Re-read branch migration `20261223141000_scheduled_trip_participant_reminders.sql`. Its job lookup uses an `EXISTS` test followed by a scalar `SELECT jobid ... LIMIT 1` without ordering. The historical registry source chooses the lowest job ID deterministically. The read-only production snapshot recorded exactly one job with the target name, so the branch query is unambiguous in the current production state. No duplicate job was observed, and no migration change is justified solely by this difference. For a future forward-only hardening migration, prefer deterministic ordering and explicitly detect/resolve duplicate named jobs rather than altering historical migration history.

## Remaining hash and semantic-review boundary

The current manifest contains 387 branch migration entries and non-empty SHA-256 values for all 387 exact current branch SQL texts. Git blob SHA-1 values are retained separately; post-inventory source edits preserve the original blob identity in initial_inventory_git_blob_sha1 and hash the current branch text independently. Hash completion does not close semantic review: the 21 token-different source pairs remain classified individually, and unresolved function/policy/dependency questions must be closed with object-level evidence and isolated tests before replay approval.


## Branch migration source changed after inventory — route quota ACL — 1 January 2027

The manifest's originally inventoried Git blob for `20261230140000_require_active_session_for_route_quota.sql` was `2296ba3e625740307c0b54e7a8b4f86cfd59f0bb`, but the current branch blob is `1f28c249b7dd254997c7eef846ed1cc199052022`. The mismatch was verified against the GitHub commit history, not treated as a hash-tool error.

- Original migration commit: `945c0c429e3419c7efef61ac54e6a7347af96c64`.
- Follow-up commit `07b62c551e8110cbbe3a0f7e28a50ad588392da3` added explicit revocation of the default PUBLIC/anon EXECUTE path and a grant to authenticated.
- Follow-up commit `62e67ee00d51884f3864ab976a6686374638bedf` clarified why revoking PUBLIC is necessary: otherwise anon inherits EXECUTE even without a direct anon grant.
- The current migration requires an active TIMOVO session inside the SECURITY DEFINER function, revokes EXECUTE from PUBLIC and anon, and grants it to authenticated. This is a security-relevant correction to the branch migration source.
- The migration has no production registry match in the manifest. Do not infer that the historical version was applied to production. Keep both original and current Git blob identities in the audit trail; hash the exact current branch text separately. Do not silently overwrite the original inventory evidence.

Disposition: current branch source is the candidate for disposable from-zero replay; confirm its effective function ACL and active-session behavior in the isolated replay. This is a branch-source revision, not permission to modify production or replay against production.


## Additional branch migration source revisions — passenger dispatch and vehicle arrangement — 1 January 2027

Two more branch migration files no longer match their originally inventoried Git blob identities. Both mismatches were confirmed against GitHub commit history and patch contents.

1. `20270101000700_gate_passenger_offer_summary_on_service_compliance.sql`
   - Original inventory blob: `3a6faa7a61bb027e633024bf8f11dc7cd0d8c0e7`.
   - Current branch blob: `cf4c67ec768f9c367e36a8da8423374a5a513c41`.
   - Commit `77f9e666444371723dd858ed831e0881365882f1` adds an explicit allow-list check for `vehicle_arrangement` to the passenger offer summary's `dispatch_ready` calculation. The prior commit `7e95159093bb942a22fd70d25bad6bca2e1b55ef` introduced the service-compliance-gated summary. The latest change aligns the read model with dispatch eligibility; verify in isolated replay that no valid approved driver/vehicle is incorrectly hidden.

2. `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql`
   - Original inventory blob: `7cef22543f13ce5f611ac7b916297673b39f97a1`.
   - Current branch blob: `87d322641f43656044b1a013d86ff77036ff3afa`.
   - Commit `16a1e21b2d827be476ba8af7f7b2fee37c5374a6` introduced a trigger preventing invalid vehicle arrangements from going online and cleaning up inconsistent presence while protecting active trips. Commit `96b242953a6299f324545087c3f03138f4e5313b` changed the allow-list check to a portable null/not-in expression. Commit `24406bc41c5f43c5bd94aefbfc524649494e25d4` narrowed the cleanup update to approved drivers, avoiding interference with the approval guard for unapproved drivers.

The original inventory blob IDs are retained separately in the manifest; the current exact branch SQL texts are hashed independently. These are branch-only source revisions with no production registry match in the manifest. Treat the current versions as replay candidates, and test trigger behavior, legacy cleanup, active-trip preservation, and offer-summary consistency in the disposable from-zero replay. Do not apply these historical files to production.


## Payout candidate eligibility — commission bounds and duplicate successful charges — 1 January 2027

Reviewed branch migration `20261223064000_admin_trip_earnings_payout_candidates.sql` against the exact historical registry source archived under `20261223033622_admin_trip_earnings_payout_candidates` (archive SHA-256 `d4a6f3ab25a4471331ab32997736cc5b1b4f71cf66aa90fc5dbe805b5f70edd4`) and the FairFare quote table definition in `20261223013804_fairfare_server_issued_quotes.sql`.

Two additional candidate filters are present in the branch function:

- `q.commission_rate IS NOT NULL AND q.commission_rate BETWEEN 0 AND 0.25`. This is redundant under the exact quote-table definition in both archived and branch source: `commission_rate` is `NOT NULL` and has a CHECK constraint enforcing 0 through 0.25. It does not change eligibility for rows that satisfy the declared schema constraints.
- A scalar count requires exactly one successful Paystack payment attempt for the booking. The historical function only requires at least one matching succeeded, fully unrefunded payment. The branch therefore excludes bookings with multiple successful attempts, including cases where one successful attempt was later refunded but remains in succeeded status. This is a meaningful conservative payout guard against ambiguous duplicate-charge histories, but its operational policy should be explicit.

The existing payout idempotency test covers the generated `driver_net` column and transfer-event idempotency; it does not exercise the candidate-list function's duplicate-success filter. Add isolated synthetic candidate-query coverage for: (1) one valid success, (2) two successful attempts, (3) one refunded success plus one valid success, and (4) the commission constraint boundary. The current table CHECK/NOT NULL constraints make invalid commission rows uninsertable in normal schema; test that condition at the schema layer rather than weakening the production constraint.

Disposition: retain the conservative exactly-one-successful-payment filter pending explicit payment/refund policy review; no payout or production schema change was made. This narrows candidate visibility and is not itself evidence that a transfer has been executed or that a booking has been paid twice.


## FairFare quote table object-name drift — 1 January 2027

Compared branch migration `20261223013804_fairfare_server_issued_quotes.sql` with its exact archived production registry source. Table columns, data types, defaults, nullability, foreign keys, CHECK expressions, RLS enablement and grants are equivalent. The only differences are the names of the expiry CHECK constraint and driver/booking/expiry index:

- Branch: `fairfare_quote_expiry_after_creation`, `fairfare_quotes_driver_booking_expiry_idx`.
- Historical production source: `airfare_quote_expiry_after_creation`, `airfare_quotes_driver_booking_expiry_idx`.

Disposition: no SQL behavior difference was found. The naming difference can still matter to catalog inspection and later DDL. In particular, `CREATE INDEX IF NOT EXISTS` checks the name: manually replaying the branch migration against a baseline containing the historical `airfare_*` index could create a redundant second index. The migration is baseline-present and excluded from forward replay, so preserve the existing production names; do not replay or rename solely to harmonize names. No production change was made.


## Support-case priority constraint dependency — 1 January 2027

Reviewed `20261223043500_support_case_audit_and_admin_triage.sql` together with its prerequisite `20261215190000_create_secure_support_case_center.sql`, the exact archived production source, and `supabase/tests/support_case_triage_test.sql`.

The prerequisite creates `support_cases_priority_check` allowing only `normal` and `urgent`. The triage RPC in the later historical source already accepts `normal`, `high`, and `urgent`; without expanding the table constraint, an admin request for `high` would pass RPC validation and then fail at the table constraint. The branch migration explicitly drops/recreates the constraint to include all three values, and the triage test asserts that `high` is present. The branch's priority ordering also places urgent first, high second, and normal last. The current production constraint was observed to allow all three.

Disposition: this is a required schema/function dependency alignment, not a cosmetic or unsafe relaxation. Preserve the three-tier constraint in a from-zero replay. Since this migration is baseline-present in production, do not replay it over the existing database. No production change was made.


## Service-area compliance upsert — unused local variable — 1 January 2027

Compared the branch function `admin_upsert_service_area_compliance` in `20261223090000_safety_rate_limits_and_area_compliance_register.sql` with the exact archived production registry source. The historical function declares `v_existing jsonb`, but never reads or assigns it. The branch removes only that unused declaration. The active-session/AAL2/admin checks, service-mode validation, Nigerian service-area validation, eight compliance-key checks, status/evidence-note validation, upsert, audit insert and return value remain the same.

Disposition: semantically neutral cleanup. No behavior change, test change or production migration is required for this difference.

## Payout candidate read-model consistency correction — 1 January 2027

A follow-up review found that 20261223064000_admin_trip_earnings_payout_candidates.sql still allowed agreed_fare to match any of offered_fare, passenger_counter_fare, or driver_counter_fare, while the later payout preparation and transfer-claim functions had been tightened to require the driver's original offered_fare. This could expose a passenger/driver counteroffer booking as an apparent payout candidate even though preparation would reject it.

The feature-branch migration 20261231260000_reconcile_driver_set_fare_payouts.sql now also replaces admin_list_trip_earnings_payout_candidates with the same exact b.agreed_fare = o.offered_fare condition, while retaining the commission-range and exactly-one-successful-Paystack-payment filters. Its SQL regression fixture now loads the original candidate-list migration and asserts:
- one valid driver-set fare with one successful payment is listed, including the 25% commission boundary;
- duplicate successful payment attempts are excluded;
- a refunded successful attempt plus another successful attempt is excluded;
- commission above 25% is excluded; and
- a passenger counteroffer is not exposed as a driver-set payout candidate.

The migration and test were committed to the feature branch; the manifest's current source hash for the modified migration was refreshed, retaining its original inventory blob separately. Fresh PR workflow run `53123030599` completed successfully: the `payout-safety` job ran “Verify driver payout and Paystack settlement safeguards” and passed. The associated migration-version collision guard and financial RLS integration jobs also passed (`53123030573` and `53123030536`). This closes the CI regression check for the candidate-list consistency change; it does not establish production deployment or live payout readiness. No production database, payout, payment configuration, Edge Function or deployment was changed. Live payouts remain disabled pending full staging and release approval.

## Support-case authorization SQLSTATE — client-consumer follow-up — 1 January 2027

Inspected the current branch support-case submit handler in index.html and the RPC definition in 20261215190000_create_secure_support_case_center.sql. The client does not branch on the error message or SQLSTATE: it displays the returned error.message with a generic fallback, and it performs a separate RLS-scoped booking lookup before invoking the RPC. The added SQLSTATE 42501 therefore changes structured error classification without changing the client control flow or its authorization decision. The database RPC remains the authoritative ownership/admin-account guard. This closes the client-compatibility question for the inspected call path; it is not a substitute for server-side authorization, which remains enforced in SQL.

## Paystack URL-approval reachability — branch Edge Function follow-up — 1 January 2027

Inspected the current branch sources for admin-initiate-driver-payout, admin-finalize-driver-payout and admin-reconcile-driver-payout. None contains an approval_url flow or a received/rejected transfer-approval state; the initiation/finalization path handles the normal transfer/OTP flow. This is evidence that the current branch application code does not implement merchant URL approval. It does not prove that URL approval is disabled in the Paystack merchant dashboard. Keep the rejected status input quarantined/held until the actual merchant configuration is confirmed; do not widen the transition helper to pending or otp based on assumption. No Paystack dashboard setting, transfer or production function was changed.

## Driver-dispute review RPC migration boundary — 1 January 2027

Reviewed the exact branch sequence `20261223023000_driver_cancellation_protection_review_ledger.sql`, `20261223025500_admin_mfa_driver_protection_review_workflow.sql`, and `20261223030000_store_driver_payment_resolution_reference.sql`.

The first migration creates the dispute/review tables and the cancellation trigger. Its initial broad admin policy is not safe as a standalone endpoint. The next migration revokes authenticated INSERT/UPDATE/DELETE on both review tables, removes the broad admin policies, and installs read/review RPCs guarded by active TIMOVO session, administrator membership and AAL2. It intentionally does not yet define the payment-dispute resolution RPC. The third migration adds the resolution-reference column and installs that RPC with the same active-session/admin/AAL2 checks, a restricted status set, a required reference for `resolved_driver_paid`, conditional updates from open states only, and public/anon EXECUTE revocation.

Disposition: this is a deliberate migration-boundary split, not a missing final RPC. During a from-zero replay, the intermediate state after 25500 is fail-closed for direct writes; dispute resolution becomes available after 30000. The replay must apply the sequence in order without exposing an application traffic window between these migrations. The new static admin-protection regression locks in the revocation-before-RPC sequence, the later function signature and authorization gates, required paid reference, conditional state claim and grants. This is not a substitute for disposable PostgreSQL replay of the complete historical chain. No production database or privileges were changed. The new static regression passed in GitHub Actions push run 53184611817, job 164695875655 (step: “Check administrator driver-protection and compensation controls”). The related PR custom schema replay run 53184617200 was still in progress at the time of this update; no replay result is claimed here.
