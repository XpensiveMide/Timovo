# TIMOVO historical migration reconciliation — 1 January 2027

**Scope:** feature branch `product/complete-workspace-structure`, production Supabase migration registry, and the current migration-effect ledger.  
**Method:** read-only GitHub tree inventory plus read-only `supabase_migrations.schema_migrations` query. No production mutation.

> **Current reconciled position (1 January 2027; supersedes earlier point-in-time counts and unresolved-gap statements retained in the chronological notes below):** The branch contains **387 SQL migration files** and the production registry contains **310 unique, non-empty SQL records**. All **119** production registry SQL sources that previously lacked same-named branch files have been recovered exactly from the registry's stored SQL text, with non-empty content, unique registry versions, no collision with the 268 pre-recovery branch prefixes, verified byte lengths and SHA-256 digests. The current inventory therefore has **310 normalized production-name matches**, **77 unmatched branch filenames** (these are branch-only files, not missing production sources), and **zero unresolved production-source gaps**. The 119 recovered files are explicitly classified baseline-present and excluded from forward replay. The current manifest and source-recovery CSV retain the row-by-row evidence. The fresh curated baseline-forward replay on code commit `2e03e5ae1f8bc678963507d5540d0c9568d2237f` passed, including the rollback-only held financial-policy test; it is not a from-zero replay of all history. Historical paragraphs below describe earlier review stages and must not be read as the current inventory.

## Reconciled inventory

| Measure | Verified result |
|---|---:|
| Branch SQL migration files | **387** |
| Production migration registry records | **310** |
| Normalized migration-name matches | **310** |
| Unmatched branch filenames | **77** |
| Unique branch version prefixes | **369** |
| Duplicate version groups | **13** |
| Files in duplicate groups | **31** |
| Malformed timestamp prefixes | **0** |

Normalization strips a leading 12- or 14-digit prefix and `.sql` from branch filenames, and strips the same optional timestamp prefix from production registry names. The production registry currently runs from `20261206080843` through `20261223065554`.

The 387-file inventory includes 119 recovered historical SQL sources from the production registry, in addition to the 268 pre-recovery branch files. The 77 unmatched branch filenames are branch-only candidates that require per-file disposition; they are not missing production registry sources.

**Important:** normalized-name matches establish a filename/registry mapping only. They do not prove byte-for-byte equality of the historical SQL source. The 119 production registry records that previously lacked same-named branch files have since been recovered exactly from `supabase_migrations.schema_migrations.statements[1]`. There are now zero unresolved production-source gaps. Their recovered SQL files are baseline-present and must remain excluded from forward replay.

## Duplicate-version collision disposition

All 13 duplicate groups and 31 files were checked against the production registry by normalized migration name.

### 28 files with exact normalized production registry-name matches

| Duplicate branch prefix | Branch migration | Production applied version |
|---|---|---|
| 20261214120000 | `harden_intercity_booking_routes` | 20261214103119 |
| 20261214120000 | `move_vehicle_storage_upload_guard_into_private_schema` | 20261214050349 |
| 20261214120000 | `prevent_duplicate_open_paystack_attempts` | 20261214073542 |
| 20261214130000 | `enforce_scheduled_dispatch_window_during_negotiation` | 20261214114430 |
| 20261214130000 | `fix_refund_selection_after_failed_retry` | 20261214073713 |
| 20261214130000 | `optimize_verified_driver_discovery_indexes` | 20261214060141 |
| 20261214133000 | `index_support_and_refund_foreign_keys` | 20261214123511 |
| 20261214133000 | `require_fresh_driver_presence_for_dispatch` | 20261214114607 |
| 20261214140000 | `remove_duplicate_driver_offer_notifications` | 20261214123622 |
| 20261214150000 | `prevent_approval_of_superseded_driver_documents` | 20261214125852 |
| 20261214150000 | `throttle_driver_trip_location_writes` | 20261214060515 |
| 20261214160000 | `harden_admin_safety_report_review_concurrency` | 20261214060632 |
| 20261214160000 | `queue_refund_for_payment_after_cancellation` | 20261214194327 |
| 20261214160000 | `revalidate_driver_eligibility_when_countering_fares` | 20261214133419 |
| 20261214170000 | `bound_driver_and_passenger_fares_to_supported_ngn_range` | 20261214061548 |
| 20261214170000 | `prefer_captured_payment_in_driver_trip_summary` | 20261214133558 |
| 20261215170000 | `add_transactional_dispatch_offer_notifications` | 20261214075532 |
| 20261215170000 | `notify_driver_offer_negotiation_changes` | 20261214075301 |
| 20261223031000 | `capture_assigned_driver_cancellation_when_assignment_cleared` | 20261223020018 |
| 20261223031000 | `classify_assigned_trip_cancellation_actor` | 20261223014753 |
| 20261223032000 | `normalize_driver_cancellation_actor_classification` | 20261223020559 |
| 20261223032000 | `require_admin_mfa_for_driver_protection_reviews` | 20261223014854 |
| 20261223040500 | `fairfare_readiness_fuel_coverage_gaps` | 20261223040605 |
| 20261223040500 | `fix_declined_compensation_amount` | 20261223023250 |
| 20261223043500 | `reconcile_reversed_driver_transfers` | 20261223023653 |
| 20261223043500 | `support_case_audit_and_admin_triage` | 20261223043319 |
| 20261223045500 | `driver_payout_transfer_initiation_claim` | 20261223024103 |
| 20261223045500 | `fairfare_motorcycle_parcel_cost_components` | 20261223030724 |

These 28 filename mappings are not permission to replay the files on top of a production schema snapshot: their effects are already represented in the snapshot/production history and must not be applied a second time.

### Three duplicate-group files without a normalized registry-name match

| Branch migration | Read-only production effect evidence | Baseline disposition |
|---|---|---|
| `20261214140000_enforce_one_active_trip_per_driver.sql` | Production has partial unique index `bookings_one_active_trip_per_driver_idx` covering accepted, arrived and in-progress bookings. | Effect already represented in the baseline; do not replay this duplicate file. |
| `20261214140000_restrict_internal_verification_helpers.sql` | Production privilege checks show anon and authenticated cannot execute `driver_has_current_license(uuid)` or `vehicle_has_current_documents(uuid)`. | Effect already represented in the baseline; do not replay this duplicate file. |
| `20261214150000_exclude_busy_drivers_from_nearby_matching.sql` | Production `customer_find_nearby_drivers` excludes drivers with accepted, arrived or in-progress bookings. | Effect already represented in the baseline; do not replay this duplicate file. |

**Collision conclusion:** all 31 files in the 13 duplicate groups are accounted for as baseline-present effects (28 normalized-name matches and three catalog/function verifications). This resolves their disposition for a schema-snapshot-based replay. It does **not** make the raw branch migration directory safe for a from-zero Supabase CLI replay.

## Nine new 1 January migrations — per-file disposition

The nine latest files were read individually and compared with the production findings already recorded in the security/effect review.

| Migration | Finding / intended correction | Disposition |
|---|---|---|
| `20270101000100_enforce_aal2_for_admin_driver_updates.sql` | Live driver UPDATE policies include permissive OR composition; a separate permissive AAL2 policy would not constrain the broad admin path. Branch adds a restrictive AAL2 + active-session guard while preserving driver self-update. | **Branch-only forward hardening; retain for controlled release.** |
| `20270101000200_enforce_financial_read_restrictions.sql` | Live financial owner-read policies do not consistently enforce active TIMOVO session; restrictive SELECT gates are needed so later permissive policies cannot bypass session/AAL2 boundaries. | **Branch-only forward hardening; retain for controlled release.** |
| `20270101000300_prevent_duplicate_active_driver_payment_disputes.sql` | Live intake lacked a unique active-dispute guard for concurrent duplicate submissions. Branch adds fail-safe duplicate detection, partial unique index and completed-booking row lock. | **Branch-only forward integrity correction; isolated regression included.** |
| `20270101000400_align_passenger_driver_verification_badges.sql` | Passenger-facing verification badge must not remain true after current driver-licence evidence expires. | **Branch-only privacy/accuracy correction; retain for controlled release.** |
| `20270101000500_minimize_route_and_demand_aggregate_disclosure.sql` | Exact FairFare route counts and demand-pulse bucket counts can reveal small cohorts through direct values or differencing. Branch suppresses below-threshold values. | **Branch-only privacy correction; retain for controlled release.** |
| `20270101000600_gate_pending_booking_visibility_on_service_compliance.sql` | Live pending-booking visibility lacked exact city/service approval and service/vehicle pairing checks. Branch adds fail-closed visibility with current licence and vehicle-document checks. | **Branch-only dispatch/privacy security correction; retain for controlled release.** |
| `20270101000700_gate_passenger_offer_summary_on_service_compliance.sql` | Live passenger offer summary could report pending offers/dispatch readiness after compliance revocation. Branch hides offers unless exact service, licence, vehicle and city approval checks pass. | **Branch-only dispatch/privacy security correction; retain for controlled release.** |
| `20270101000800_rate_limit_customer_support_case_intake.sql` | Live customer case intake lacked an atomic per-user case-creation throttle. Branch limits customer-originated new cases to three per hour using a private counter and trigger. | **Branch-only abuse-control correction; isolated SQL regression included.** |
| `20270101000900_audit_and_lock_trip_safety_report_review_states.sql` | Live safety-report review did not have the branch's private immutable status-transition audit and one-way terminal-state guard. | **Branch-only audit/state-machine correction; dedicated isolated SQL regression passed on code head 21e349a.** |

These nine migrations are not recorded as applied in the production registry. They must remain forward-only and un-deployed until the complete release gates are satisfied.

## Disposition of all 77 unmatched filenames

- The earlier 67 unmatched branch filenames have individual effect dispositions in `docs/MIGRATION_EFFECT_LEDGER_20261231.md`. The ledger's final batch states 67/67 classified. Those dispositions include already represented, partially represented, missing, superseded, redundant and do-not-apply-as-written cases; **classification does not mean all 67 should be applied**.
- The nine new 1 January migrations are classified individually above.
- Therefore all 77 unmatched filenames now have a documented disposition. Remaining work is to validate the dependency graph, resolve any source/effect ambiguities, and produce an executable, reviewed replay manifest. Do not batch-apply all 77.

## Safe historical replay plan

1. **Preserve history.** Do not rename, rewrite, delete or re-prefix historical migrations to silence the 13 collisions. Do not use `supabase db push` against production.
2. **Use the schema-only production baseline.** The baseline must contain the exact current schema objects, policies, grants, functions, triggers and Storage configuration, but no production rows, secrets or Storage objects.
3. **Treat all 31 collision-group files as baseline-present.** Their effects are accounted for above. Exclude them from a baseline-forward replay so no duplicate version or duplicate effect is introduced.
4. **Apply only unmatched files whose ledger disposition is explicitly missing/required**, in dependency order, after reviewing the exact current source and tests. Exclude effects already represented, superseded, redundant or marked do-not-apply-as-written. Keep intentionally unlaunched feature migrations disabled.
5. **Historical source recovery is complete.** All 119 formerly missing production registry SQL sources have been recovered exactly from the registry's stored statements and verified. Keep them classified baseline-present and exclude them from curated forward replay. A full from-zero replay is still not the chosen validation path: preserve the production schema snapshot as the immutable baseline and replay only the reviewed forward set.
6. **Build a machine-readable manifest** with each branch file's version, name, source SHA-256, registry match/version, effect evidence, dependency predecessors, disposition and replay action. Fail closed on unknown files, collisions, source hash changes or an unreviewed disposition.
7. **Validate in disposable Supabase only.** Run the baseline and approved forward set against a clean local Supabase stack, then Auth/TOTP, Storage, RLS, function grants, triggers, concurrency and full application acceptance tests. Save logs, schema diff, manifest hash and exact commit.
8. **Keep release separate.** No production migration, Edge Function deployment, merge, Pages deployment, dispatch activation or live money movement is authorized by this reconciliation.

## CI result — fresh PR cycle completed

On PR head `dc439625da5dbfb8605738a43180562e884d9237`, all **28/28 PR checks completed successfully; zero failed and none remain queued or in progress**. The PR-triggered disposable schema replay was run **53087212188** and completed successfully. Its job passed read-only schema and Storage capture, disposable Supabase startup, schema-only baseline restore, curated feature-migration replay, single-active-session security, all configured Auth/TOTP, Storage, RLS, passenger/driver, FairFare, trip-share, motorcycle-parcel and compliance assertions, and clean stack shutdown.

This green check closes the CI execution gate for the **curated baseline-forward replay only**. It is not a from-zero replay of all 387 branch files or the 310 production registry records. The 119 formerly missing registry sources have been recovered, but remain baseline-present and excluded from forward replay. The 13 duplicate-version groups have documented dispositions, but a complete historical source archive or formally approved immutable baseline/forward-chain manifest is still needed before claiming canonical historical replay. No production mutation occurred.

**Release decision remains NOT READY FOR PUBLIC OPERATIONS.** Physical Android acceptance, staging end-to-end acceptance, CAC/legal approvals, operational supply, Paystack acceptance and independent production security/release review remain external gates.


## Machine-readable migration inventories

Created two CSV inventories on this branch:

- `docs/MIGRATION_BRANCH_INVENTORY_20270101.csv`: one row for each of the 387 branch SQL files, with timestamp prefix, normalized name, Git blob SHA-1, normalized production-registry name match/version, duplicate-group flag and a fail-closed replay disposition.
- `docs/MIGRATION_PRODUCTION_SOURCE_GAP_20270101.csv`: one row for each of the 119 formerly missing production registry sources, now recovered from registry SQL and classified baseline-present; this is a historical recovery evidence ledger, not an unresolved-gap list.

The inventory deliberately leaves `source_sha256` blank. The Git blob SHA-1 is not represented as SHA-256; exact raw source bytes still need hashing before an executable manifest can be approved. The replay disposition is HOLD/skip unless a separately reviewed source/effect/dependency decision authorizes it. These files are inventory aids, not instructions to apply migrations.


## Final cross-check of the 67 older unmatched branch files

A filename-set comparison against the machine-readable branch inventory found three older unmatched files that were not explicitly named in the prior effect ledger. They have now been read and compared with production catalog evidence, and their dispositions were added to `docs/MIGRATION_EFFECT_LEDGER_20261231.md`:

- Legacy `driver_submit_fare_offer` replacement: **do not apply as written**; production intentionally fails closed on the old no-quote RPC and uses a session-checked, server-issued FairFare-quote flow.
- Booking pickup coordinates: **already represented**; both columns, range/pair CHECK and pending-booking partial index exist.
- Trip chat message length: **already represented**; production has the matching trimmed 1–1000 character CHECK.

The cross-check now accounts for all **67 older unmatched branch filenames** in the effect ledger. The nine 1 January migrations are separately classified in this reconciliation. Classification is not permission to apply; HOLD/skip rules remain.


## Latest verification update — 1 January 2027

The latest PR head `a1a4d17c71f62a52514eee22ed89f2195ad138f9` completed **28/28 pull-request checks successfully**. The custom schema replay restored a read-only production schema-only baseline in a disposable local Supabase stack, replayed the selected feature migrations, passed its Auth/TOTP, Storage, RLS, booking, fare, trip-share, parcel, compliance and dispatch checks, and stopped the disposable stack successfully. This is a curated baseline-forward replay, not a from-zero replay of all 267 branch files or all 310 production registry entries.

A machine-readable forward replay manifest is recorded in [`MIGRATION_FORWARD_REPLAY_MANIFEST_20270101.json`](./MIGRATION_FORWARD_REPLAY_MANIFEST_20270101.json). It preserves Git blob SHA-1 values as Git object identifiers; it does not mislabel them as SHA-256 content digests. Production records without matching branch source remain on hold pending source recovery or formal immutable-baseline approval.



## Dispatch vehicle-arrangement correction — 1 January 2027

A further branch-only migration, `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql`, was added after the nine-migration review above. It makes a driver's declared vehicle arrangement a database-level prerequisite for online dispatch presence: only `own_vehicle`, `partner_vehicle` or `rented_leased` are accepted. `no_vehicle` remains valid for application intake but cannot be combined with `is_available = true`. A one-time cleanup takes inconsistent approved drivers offline while preserving drivers with an active booking in accepted, arrived or in-progress state. The cleanup is scoped to approved drivers because the existing production `protect_driver_status` trigger rejects availability changes for unapproved drivers; the new guard still blocks any subsequent attempt to set an invalid arrangement online.

The migration and static regression assertions are recorded in the branch inventory and forward replay manifest. The migration is a new unmatched branch filename, so the inventory is now **268 branch files / 77 unmatched branch filenames**; the 119 formerly missing production registry sources have now been recovered exactly and remain baseline-present. The migration has **not** been applied to production, and no fresh isolated schema replay or CI run has validated it yet. Its disposition is `BRANCH_ONLY_FORWARD_HARDENING_PENDING_ISOLATED_REPLAY`.


## Dispatch guard replay coverage correction — 1 January 2027

Review found the custom curated replay did not yet explicitly execute the newly added `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql`. The replay workflow now applies it after the trip-safety migration and adds a disposable PostgreSQL behavior check. The check confirms the trigger is installed on `public.drivers`, is not directly executable by client roles, rejects invalid online inserts and arrangement changes, and still permits the `no_vehicle` application-intake state while offline. The new workflow run is pending; no pass is claimed until the replay completes. This is still a curated schema-baseline replay, not a from-zero replay of all historical migrations.


## Corrected dispatch-guard replay completed — 1 January 2027

Fresh PR workflow run `53093097751` (job `164409054780`) completed successfully on tested code head `3afdf8edde69c4248333ff1229970de7359e4876`. The replay restored the read-only production schema-only baseline into disposable local Supabase, replayed the curated forward migration set, explicitly applied `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql`, and passed its catalog/ACL/behavior assertions: invalid online insert and invalid online arrangement update were rejected; offline `no_vehicle` application-intake state remained valid. The remaining Auth/TOTP, Storage, RLS, fare, booking, trip-share, motorcycle-parcel and service-compliance checks passed, and disposable-stack shutdown succeeded.

All 28/28 PR workflows for this tested code head completed successfully with zero failures. This closes the CI gate for this curated baseline-forward replay and current PR checks. It does **not** reconstruct or replay every historical migration from zero: the 119 formerly missing production registry sources have been recovered and remain baseline-present, 13 duplicate-version groups remain governed by the documented baseline-present policy, and the source SHA-256 values remain uncomputed. No production migration, merge or deployment occurred.


## Financial direct-read rollback validation completed — 1 January 2027

Fresh PR workflow run `53094283031` (job `164412653902`) completed successfully on branch head `9b83ce177902ddbdfbc004eea2d356752a822d9e`. The curated schema replay restored the read-only production schema-only baseline into disposable local Supabase, replayed its selected forward migrations, and then executed `scripts/test_financial_direct_read_policy_replay.sql`. That test temporarily included held migration `20261231004000_require_active_sessions_for_financial_direct_reads.sql`, checked the expected nine policy definitions, verified active-session predicates and administrator AAL2/admin-membership requirements, confirmed the restrictive refund policy remained present, and ended with an explicit `ROLLBACK`. The disposable Supabase stack then stopped successfully. This is isolated validation only: the held migration remains unapplied to production and is not approved for release by this test.

All **28/28 PR-triggered GitHub Actions workflows** for this exact head completed successfully (zero failed or pending PR workflow runs). The CI check-run set also contains the successful Cloudflare Pages preview check; it does not change the release/deployment boundary. The replay remains a curated production-schema-baseline-forward test, not a from-zero replay of every historical migration. The 119 formerly missing production registry sources have been recovered exactly and remain baseline-present; no original SQL was fabricated, no duplicate migration prefixes were rewritten, and no production database change, merge or production deployment occurred.


## Historical source recovery from the production migration registry — 1 January 2027

The 119 production registry records previously lacking same-named branch source files have now been recovered. Read-only inspection established that all 310 production migration registry rows have a populated `statements` array containing one complete SQL text element. A known migration already present in the branch, `202612100002_prevent_duplicate_open_payments.sql`, was compared with its production registry statement and matched byte-for-byte (828 bytes). The 119 missing records were retrieved from `supabase_migrations.schema_migrations.statements[1]` and restored as exact historical files under their registry version/name paths.

Recovery integrity checks: all 119 rows returned non-empty SQL; all 119 registry versions were unique; none collided with any of the 268 pre-existing branch version prefixes; every recovered Git tree file size matched PostgreSQL `octet_length`; and SHA-256 digests were calculated from each exact registry SQL text. A bounded scan found no common provider-key/private-key/JWT credential patterns, email addresses or phone-number patterns in these 119 sources; this is not a substitute for a full human security review. The branch now contains **387 migration files**, with **310 normalized production registry matches**, **77 unmatched branch filenames**, and **zero production registry records lacking a same-named branch source**.

All 119 recovered files are classified as `HISTORICAL_SOURCE_RECOVERED_BASELINE_PRESENT_EXCLUDE_FROM_FORWARD_REPLAY`. They are historical records already represented in the production database; restoring their source files does not authorize replaying them, running `db push`, or changing production. The curated replay remains a selected baseline-forward test. Fresh CI must validate the expanded branch before any further release decision.


## Fresh curated schema replay result — 1 January 2027

The expanded feature branch passed a fresh curated baseline-forward schema replay on commit `2e03e5ae1f8bc678963507d5540d0c9568d2237f`. GitHub Actions run `53095568482`, job `164417441839`, completed successfully. The workflow dumped the live TIMOVO public/private schema and Storage configuration read-only, restored them into a disposable local Supabase stack, replayed only feature migrations not already represented in the live schema, and passed all migration-specific and product security checks. The new rollback-only validation of held migration `20261231004000_require_active_sessions_for_financial_direct_reads.sql` passed all nine policy assertions, including active-session guards, administrator membership and AAL2 requirements, and preservation of the restrictive refund policy. The disposable stack shut down successfully.

All 28 pull-request workflow checks on this commit completed successfully (28 success, zero failures, zero pending). This result validates the selected baseline-forward replay only. It does not prove that every historical migration can or should be reapplied from an empty database, and it does not authorize applying the held financial migration or any migration to production. The 119 recovered historical sources remain baseline-present and excluded from forward replay. PR #136 remains open and draft; production is unchanged.


## Latest full PR validation and historical-source integrity follow-up — 1 January 2027

The latest branch head `5e3a1db028264c1b89e333e1d2519f9a5032d965` has now completed all **28/28 PR-triggered workflows successfully** (zero failed checks). The custom curated schema replay was run as workflow `53096632878`, job `164419990319`, on this exact head and completed successfully. It includes the rollback-only validation of the held financial direct-read migration. This remains a disposable schema-baseline-forward replay, not a complete from-zero historical replay.

A second integrity comparison was run against the 191 pre-existing branch migrations that share normalized names with production registry records. The comparison calculated the Git blob SHA-1 from each exact production registry SQL statement and compared it with the branch Git tree blob and byte length. **91/191 are byte-for-byte identical; 100/191 are not.** These 100 are source-drift cases requiring reconciliation; a filename/version-name match is not proof that the branch file is the exact historical production source. No existing branch migration was overwritten. Do not classify these 100 as harmless formatting changes without a complete token-aware comparison, and do not replay them merely because the registry already records their versions.

For the 119 recovered source-gap records, the separate exact integrity check remains **119/119 Git blob matches**, with no missing files or byte-length mismatches. They remain baseline-present and excluded from forward replay.

A bounded heuristic scan of all 310 production registry SQL texts found no common provider secret/private-key/JWT credential patterns, no email-address patterns, no quoted UUID literals, no IPv4 literals, and no hardcoded password/secret assignment patterns. Two phone-like matches were found: one is a sample trusted-contact number and the other is a numeric fare upper-bound literal. This scan is only a pattern screen, not a full secrets or privacy audit.

No production SQL, Auth configuration, grants, policies, keys, records, payment settings, or Cloudflare Pages deployment changed. PR #136 remains open, draft and unmerged. The 100 source-drift cases and the 119 source-gap recovery history remain separately classified; neither is authorization to run `supabase db push`, rewrite migration history, or apply migrations to production.

The 100 non-identical same-name cases are itemized in `docs/MIGRATION_SOURCE_DRIFT_20270101.csv`, with branch and production Git blob hashes, registry version, and byte lengths. This is a source-drift register only; it does not choose a winner or alter either source.

The exact production SQL texts for all 100 source-drift cases have now been preserved in `docs/MIGRATION_PRODUCTION_SOURCE_ARCHIVE_20270101.txt`. This is a documentation archive outside `supabase/migrations/`, includes a SHA-256 digest per original SQL text, and is explicitly marked archival-only/do-not-execute. The branch migration files were not replaced or renamed; the archive preserves the production registry originals for deliberate future reconciliation.


## Token-level review of the 100 byte-different migration sources — 1 January 2027

A lexical tokenizer compared the 100 archived production originals with their existing branch counterparts. It ignores whitespace, removes line/block comments, case-folds unquoted SQL words, and preserves string literals, quoted identifiers, dollar-quote delimiters and operators. **79/100 are token-equivalent; 21/100 have token differences and remain manual-review items.** This is not a PostgreSQL parser or proof of semantic equivalence. The 21 filenames and the specific reviewed cases are recorded in `docs/MIGRATION_SOURCE_TOKEN_REVIEW_20270101.md`; the audit CSV now has per-file token-equivalence and manual-review columns.

One production payout issue was confirmed during review: `driver_payout_ledger.driver_net` is generated always, but the current production `record_paystack_driver_transfer_event` function explicitly inserts that column and lacks the branch's status-transition guard. The branch migration corrects the insert and adds the guard. This is a release blocker for live payouts; no production change or payout was made.

## Corrected recursive SQL lexical reconciliation of the 100 source-drift cases — 1 January 2027

A second, stronger comparison was completed for all 100 same-name source-drift cases. The lexer removes SQL comments and whitespace, including inside dollar-quoted function and DO bodies, while preserving SQL string literals, quoted identifiers, operators, and token order. Result: **91/100 token-equivalent; 9/100 require explicit review.** This supersedes the earlier preliminary estimate of 58 formatting-equivalent / 42 substantive differences, which used an insufficient normalizer. The exact per-file result is recorded in `docs/MIGRATION_SOURCE_DRIFT_REVIEW_20270101.csv`; the hash/size inventory in `docs/MIGRATION_SOURCE_DRIFT_20270101.csv` has been corrected to the same 91/9 classification.

The nine flagged cases and current conclusions:

1. `202612100007_add_osun_towns.sql`: branch inserts Ikirun; registry source inserts Ikire. Read-only production data currently has Ikirun active and no Ikire row. The branch matches current data; preserve the evidence and do not replay.
2. `202612100014_paystack_refund_reconciliation.sql`: branch parameter is `p_observed_at`; historical registry source says `p_provider_updated_at`. Later migration `20261221131515_paystack_refund_observation_timestamp.sql` explicitly drops/recreates the RPC using `p_observed_at`; the live production function reports that same argument name. This is explained by a later deliberate rename, not a reason to restore the older source.
3. `20261214120000_prevent_duplicate_open_paystack_attempts.sql`: branch uses index key `(booking_id, provider)`; the same-name registry source uses `(booking_id, payer_id)`. Earlier production migration `20261211045646` created the provider-key index. Current production index definition is `(booking_id, provider)`. The later same-prefix record is classified baseline-present/duplicate-group skip; do not replay it.
4. `20261214133000_require_fresh_driver_presence_for_dispatch.sql`: branch file lacks the final semicolon after its dollar-quoted function body; the historical registry source includes it. This file is in a duplicate-version group and baseline-present/excluded. Do not replay this malformed collision file; review its canonical sibling/source separately.
5. `20261214180000_add_automatic_expiry_for_unassigned_bookings.sql`: difference is the outer BEGIN/COMMIT wrapper. The migration body is otherwise token-equivalent after comment/whitespace normalization; no behavioral change identified.
6. `20261215170000_notify_driver_offer_negotiation_changes.sql`: branch file drops the legacy notification trigger while the historical registry source creates it. Production later removes that legacy trigger in `20261214123622_remove_duplicate_driver_offer_notifications`; the branch sibling `20261215170000_add_transactional_dispatch_offer_notifications.sql` supplies the transactional dispatch notification trigger. Current production has `trg_notify_dispatch_offer_events`, not the legacy trigger. This collision file remains baseline-present/excluded.
7. `20261215190000_create_secure_support_case_center.sql`: branch adds explicit `USING errcode='42501'` to the administrator-account rejection path; the historical source omits that explicit SQLSTATE. This is a narrow authorization-error contract difference; retain it pending client/error-contract review.
8. `20261215193000_add_destination_coordinates.sql`: branch groups the two nullable coordinate-column additions into one ALTER TABLE; it still drops and recreates the same coordinate-range constraint. No logical schema difference identified.
9. `20261221000100_enforce_live_auth_session_for_rls.sql`: branch resolves optional `storage.objects` once with `to_regclass` and uses the resolved regclass. Historical source repeats the existence check and then directly casts `storage.objects` to regclass, which can fail if Storage is absent. Preserve the safer branch implementation.

The 91 token-equivalent cases are lexical matches after comment/whitespace removal, not proof that a migration is safe to replay in isolation. All 100 remain source-drift records because their exact production registry text differs from the branch file. Version collisions, baseline presence, dependencies, order, and execution evidence continue to govern replay eligibility.

Production reads also confirm the current Osun city row, Paystack index key, refund RPC argument name, and transactional dispatch notification trigger align with the later branch-side evolution described above. No production SQL, migration registry, schema object, Auth setting, payment setting, user data, or Cloudflare deployment was changed during this review.


## Correction to the 91/9 recursive token result — 1 January 2027

A later 91/9 token-equivalence pass was found to be incorrect: it classified `20261223062000_reconcile_trip_earnings_payouts.sql` as token-equivalent even though the production source explicitly inserts `driver_net` while the branch source omits that generated column. The stateful lexer was corrected to preserve the surrounding dollar-quoted function-body context after strings and comments, then all 100 pairs were rechecked. The corrected result is **79 token-equivalent and 21 token-different**. The per-file audit CSV is restored to the 21-item manual-review set; the 91/9 result is superseded and must not be used. This remains lexical comparison, not semantic equivalence proof.
