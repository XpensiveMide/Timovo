# TIMOVO migration reconciliation — 31 December 2026

## Current read-only snapshot

Checked the connected production Supabase migration registry and the recursive Git tree for branch `product/complete-workspace-structure`.

- Production registry: **310 applied records**; latest is `20261223065554 improve_scheduled_reminder_reliability`.
- Development branch: **258 SQL migration files** (fresh recursive Git-tree count at commit `64020ba670ac8913fc9602ead0347e0aea732db2`).
- Normalized migration-name comparison: **191 exact matches, 67 unmatched branch filenames**.
- Development migration filename collision audit: **13 duplicate version prefixes affecting 31 files**.
- The 13 collision groups are unchanged from the known-debt register in `scripts/check_migration_version_collisions.mjs`; no new collision group or malformed prefix was found.
- No production migration, SQL, policy, function, grant, Auth setting, Storage object, payment, payout or customer data was changed during this inventory.

Normalization removes a leading 12- or 14-digit filename prefix and `.sql`, and applies the same prefix removal to production registry names that themselves contain a timestamp prefix. This is a name comparison only, not a schema diff.

## The 67 unmatched branch filenames

### Earlier unmatched set (16)

```text
202612100009_nationwide_university_town_recruitment.sql
202612100013_admin_mfa_aal2_enforcement.sql
202612100015_serialize_vehicle_detail_edits.sql
20261214015500_clear_driver_presence_when_unavailable.sql
20261214140000_enforce_one_active_trip_per_driver.sql
20261214140000_restrict_internal_verification_helpers.sql
20261214141000_withdraw_offers_when_driver_unavailable.sql
20261214150000_exclude_busy_drivers_from_nearby_matching.sql
20261215084000_align_driver_fare_offer_identity_with_registered_driver.sql
20261215150000_add_booking_pickup_coordinates.sql
20261215180000_validate_trip_chat_message_length.sql
20261223112000_allow_cleanup_of_unrecorded_parcel_evidence.sql
20261223150000_passenger_vehicle_approval_gate.sql
20261223160000_evidence_based_trip_no_show_disputes.sql
20261223170000_advanced_platform_foundations.sql
20261223180000_optimize_auth_rls_initplans.sql
```

The earlier read-only triage is documented in `MIGRATION_RECONCILIATION_20261230.md`. Some effects are represented by differently named migrations or live catalog definitions; passenger vehicle approval, evidence-based no-show reports and advanced platform foundations were previously identified as absent/unlaunched; campus seed and RLS equivalence still require exact comparison. Do not infer current status from the filename alone.

### Late-December unmatched set (44)

```text
20261228190000_per_market_operational_readiness_detail.sql
20261228193000_scope_motorcycle_pilot_readiness_to_first_market.sql
20261228200000_require_core_service_controls_approval.sql
20261229050400_block_expired_service_compliance_evidence.sql
20261229060000_validate_service_compliance_expiry_on_write.sql
20261229070000_require_mfa_for_direct_admin_payout_ledger_reads.sql
20261229080000_require_mfa_for_direct_payout_transfer_reads.sql
20261229090000_require_mfa_for_direct_payment_dispute_reads.sql
20261229100000_require_active_session_for_compensation_reads.sql
20261229110000_secure_refund_request_reads_and_audit.sql
20261229120000_guard_payout_transfer_status_transitions.sql
20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql
20261229140000_require_complete_trip_payout_snapshots.sql
20261229150000_require_active_session_mfa_for_payout_recipient_reads.sql
20261229160000_revalidate_payout_before_transfer_claim.sql
20261229170000_require_active_session_for_refund_rpcs.sql
20261229180000_serialize_refund_submission_with_payout_claim.sql
20261229190000_require_current_documents_before_driver_online.sql
20261229200000_require_current_service_area_compliance_before_trip_start.sql
20261229200100_serialize_safety_document_submission_with_dispatch.sql
20261229210000_prevent_superseded_vehicle_safety_document_approval.sql
20261230110000_require_active_session_for_payout_recipient_reads.sql
20261230120000_revoke_excess_payout_recipient_table_privileges.sql
20261230130000_restrict_scheduled_booking_reminder_function_execute.sql
20261230140000_require_active_session_for_route_quota.sql
20261230150000_require_compliance_before_motorcycle_parcel_booking.sql
20261230160000_gate_driver_online_status_on_service_compliance.sql
20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql
20261230180000_gate_driver_offers_on_service_compliance.sql
20261230190000_withdraw_offers_when_service_readiness_is_lost.sql
20261230200000_withdraw_offers_when_driver_documents_unready.sql
20261230210000_require_dispatch_readiness_for_passenger_offer_summary.sql
20261230220000_cleanup_stale_driver_presence.sql
20261230230000_fail_closed_existing_paystack_refund_identity.sql
20261230235000_serialize_trip_share_creation_quota.sql
20261231001000_gate_new_booking_notifications_on_service_compliance.sql
20261231002000_offline_drivers_when_service_compliance_is_revoked.sql
20261231003000_revalidate_parcel_rider_before_pickup.sql
20261231004000_require_active_sessions_for_financial_direct_reads.sql
20261231220000_require_exact_service_vehicle_pair_for_driver_offers.sql
20261231230000_reconcile_driver_cancellation_mfa_and_actor_role.sql
20261231240000_reconcile_declined_driver_compensation_amount.sql
20261231250000_reconcile_fairfare_readiness_rpc.sql
20261231260000_reconcile_driver_set_fare_payouts.sql
```

The seven Ekiti/evidence files added after the earlier 251-file inventory are new forward corrections. Their names are not present in the production registry because they are branch-only forward migrations; they have only been validated in development CI/disposable PostgreSQL so far. They have **not** been applied to production.

## Duplicate-version groups remain a release blocker

The collision guard currently verifies the same 13 known duplicate prefixes across 31 files. The 31 intended effects were previously checked against production: 28 have normalized migration-name matches under unique production versions and three are represented by live catalog/function checks. This does **not** make the development migration history replayable, nor does it prove every source file is byte-for-byte identical to the deployed migration.

Do not:
- run `supabase db push` or a complete CLI replay while duplicate versions remain;
- rename colliding migrations without mapping every source file to its production registry record and intended dependency order;
- replay the 31 duplicate-group effects just because filenames are unmatched;
- treat unmatched names as proof of missing production changes without comparing actual effects;
- apply any of the 44 late-December migrations to production without per-migration effect comparison, dependency review, isolated integration tests and explicit approval.

## Required reconciliation method

1. Build a per-file ledger with: branch filename, parsed version, normalized name, production registry version/name match, exact source/effect equivalence evidence, dependency order, and disposition (`already represented`, `branch-only/unlaunched`, `superseded`, or `needs investigation`).
2. For the 31 collision-group files, map each to the exact production migration record or catalog-equivalence evidence. Preserve historical source files; do not silently rewrite already-applied history.
3. For the 67 unmatched files, compare SQL effects and current production catalog definitions. Mark the five newest forward corrections as branch-only until separately reviewed and approved.
4. Create a versioned schema-only baseline in an isolated Supabase environment. Do not use the live production database as a replay target.
5. Repair the branch's migration history with a reviewed unique-version strategy and explicit baseline/registry mapping. A simple timestamp rename is not sufficient.
6. Run a complete isolated migration replay plus integrated Auth, Storage, RLS, concurrency, Edge Function and application tests. The existing selected-migration schema workflow is not a complete replay.
7. Only after the ledger and isolated replay are independently reviewed should any production migration plan be proposed. No production execution is authorized by this document.

## Release posture

This inventory does not certify production launch readiness. Prior read-only operational snapshot remains: zero approved drivers, zero approved vehicles, zero city/service compliance approvals, zero compliance-ready city/service modes and zero live driver presence. Recruitment may continue; live dispatch must remain blocked until legal, safety, supply, support and server-side controls are verified market by market.


## Production verification — driver-set fare enforcement (read-only, 31 December 2026)

A direct read-only PostgreSQL catalog check verified the live driver-offer fare controls:

- The four legacy counteroffer RPCs still exist for compatibility, but anon, authenticated and service_role have no EXECUTE privilege on any of them: customer_counter_driver_offer, customer_decline_driver_counteroffer, driver_counter_customer_offer and driver_respond_to_counteroffer.
- The driver_offers table has its timovo_driver_set_fares_only trigger enabled, backed by timovo_enforce_driver_set_fares_only.
- The service-area, driver-offer and vehicle validation triggers are also enabled; transactional dispatch-offer notifications are enabled through trg_notify_dispatch_offer_events.
- The legacy notify_driver_offer_changes trigger is not present in the active trigger set. The old migration source still contains obsolete counteroffer notification branches, but that trigger is explicitly dropped there and the four legacy RPCs are not executable by client/service roles.

This verifies the production database's driver-sets-fare rule at the catalog/permission/trigger level. It does not replace end-to-end passenger/driver UI tests or the branch payout regression, and it does not authorize any production change. The query was read-only.


## Live launch-readiness verification — 31 December 2026 (read-only)

A fresh read-only query against the connected production Supabase catalog/data confirmed the current readiness gate:

- Approved drivers: 0; approved drivers with current licence: 0.
- Approved vehicles: 0; fully documented approved vehicles with a currently licensed approved driver: 0.
- Active confirmed NGN driver payout recipients: 0.
- Fresh verified fuel-price records across the four target markets (Ado-Ekiti, Akure, Abuja, Lagos): 0.
- Service-area compliance reviews: 0; compliance audit events: 0.
- Active Nigerian service-directory cities: 31. Directory activation is not operating authorization.
- For each target market, both car_ride and motorcycle_parcel readiness are false. Each currently lacks all eight required compliance categories: customer_support, driver_verification, emergency_response, insurance_liability, legal_authority, local_permits, safety_plan, vehicle_roadworthiness.

The query used the production service-area compliance snapshot function and read-only aggregate counts. No records were inserted or updated. Live dispatch and parcel operations must remain disabled until the applicable city/service gates and driver/vehicle/payment/fuel requirements are independently satisfied and reviewed.


### Ekiti vehicle inspection certificate gate — development branch

- Added forward migration `20261231280000_require_ekiti_vehicle_inspection_certificate.sql` after the rider-permit migration. It extends `vehicle_has_current_documents(uuid)` so vehicles attached to drivers operating in Ekiti require a latest approved, unexpired `ekiti_vehicle_inspection` record in addition to the existing registration and insurance requirements. Roadworthiness remains required when submitted, matching the pre-existing rule.
- The administrator vehicle-document review RPC retains active-session, AAL2/MFA and parent-row locking, rejects superseded or expired evidence, and returns a vehicle to pending plus takes its driver offline when Ekiti inspection evidence is rejected.
- Driver UI now accepts the Ekiti VIO certificate, requires a future expiry, checks the driver's operating state before upload, and includes the evidence in the local vehicle-readiness display. The server-side helper is authoritative.
- Disposable PostgreSQL fixture expanded to cover missing/pending/current/expired evidence, non-Ekiti exemption and administrator rejection. Core-service workflow now applies the migration in the fixture.
- This migration is branch-only and is not applied to production. It is not proof that any vehicle has passed inspection; genuine documents still require human verification and current state-authority confirmation.


### Ekiti vehicle inspection document-type constraint

- Production catalog inspection found `vehicle_verification_documents_document_type_check` explicitly limited to `vehicle_registration`, `insurance`, and `roadworthiness`. Without a forward constraint migration, the new UI upload would fail at INSERT.
- Added `20261231290000_allow_ekiti_vehicle_inspection_document_type.sql` to replace that named CHECK constraint with the same existing values plus `ekiti_vehicle_inspection`. Existing records remain valid. The isolated driver-online PostgreSQL workflow now applies this migration before running the expanded fixture, and the static activation guard asserts that the new type is explicitly allowed.
- This is a verified schema dependency discovered from production catalog metadata, not a production change. Migration remains branch-only and is not approved for production execution.


### Ekiti inspection write and supersession guards

- A further read-only production trigger inspection found `guard_vehicle_document_review_fields()` also needed the new document type in its mandatory-expiry checks. The existing superseded-document trigger function likewise listed only registration, insurance and roadworthiness.
- Added forward migration `20261231300000_enforce_ekiti_vehicle_inspection_write_guards.sql` to require a future expiry on insert and approval, and to extend the latest-document approval guard to `ekiti_vehicle_inspection`. Existing trigger names/attachments remain intact; the private trigger function remains non-executable by client roles.
- The core-service regression workflow applies this migration after the existing superseded-document trigger migration. Static checks cover both guards. This remains branch-only pending CI and migration reconciliation.


### Ekiti rider-permit database and upload guard

- Read-only production catalog inspection found `driver_verification_documents_document_type_check` limited to identity, driver licence, vehicle registration and insurance. The driver-document trigger also required future expiry only for `drivers_license`, and the post-upload offline trigger only handled identity/licence.
- Added `20261231310000_enforce_ekiti_riding_permit_write_guards.sql` to add `ekiti_riding_permit` to the driver-document CHECK constraint, require a future expiry at insert and approval, and include permit uploads in the existing offline-after-core-document-upload behavior while preserving the active-trip exception.
- The isolated PostgreSQL workflow applies this migration immediately after the Ekiti permit readiness migration; static activation checks assert all three safeguards. Branch-only; not applied to production.


### Non-waivable motorcycle-parcel market compliance approvals

- The existing privileged compliance writer allowed a not_required status for legal_authority and local_permits across both service modes. That is too permissive for a third-party courier marketplace: TIMOVO must obtain explicit CLRD/operator-scope and applicable local-permit determinations before motorcycle parcel service can be marked ready.
- Added forward migration 20261231320000_require_explicit_parcel_compliance_approvals.sql. For motorcycle_parcel, the privileged admin writer now rejects not_required for both legal authority and local permits. Both must be explicitly approved with documented notes; the existing active-session, AAL2 and administrator checks, expiry validation, audit insert and dispatch snapshot remain in place.
- Expanded service_compliance_expiry_test.sql to verify both waiver attempts fail. The disposable PostgreSQL regression workflow applies the new migration before running that test, and the driver-activation static guard checks the service-specific restriction.
- Car-ride exemptions remain possible only for the two designated categories and still require a documented reason; no readiness state is inferred from a directory entry. This migration is branch-only and must not be applied to production before the migration-history audit is complete.


### Private evidence register and independent verification for city/service approvals

- A review of the admin compliance console showed that the previous workflow accepted a free-text note as sufficient basis for an approved or exempt check. This was not adequate evidence control.
- Added forward migration 20261231330000_require_verified_service_area_evidence.sql. It creates a private, restricted evidence bucket and metadata register, requires an active MFA administrator to register uploaded PDF/JPEG/PNG files, and requires a different MFA administrator to verify or reject each item. Evidence is bound to one city, service mode and one of the eight check categories.
- The privileged city/service approval writer now requires a verified, current evidence record for every approved or formally exempt check. Insurance and roadworthiness expiry dates must be present on both the compliance record and uploaded evidence; the compliance date cannot extend beyond the document expiry. The dispatch snapshot checks the linked evidence record again and fails closed when missing, rejected, expired or mismatched.
- Admin console now uploads documents to private storage, lists evidence, opens a short-lived signed view for review, supports independent verification, and attaches a verified evidence record to the corresponding check. The uploader cannot verify their own file.
- Added an isolated PostgreSQL regression for private upload registration, pending-by-default status, self-review rejection, independent reviewer approval and fail-closed city readiness while other checks remain pending. Static activation checks cover the new safeguards.
- This is development-branch work only. No production schema, storage bucket or document was changed. Existing production records do not become verified by this migration; any production adoption requires full migration-history reconciliation and a separate reviewed rollout.


### Evidence-gate follow-up review (latest branch hardening)

A deeper source review caught and corrected two defects before release: the evidence-registration RPC grant used the wrong argument type, and the readiness snapshot's coalesce expression was malformed. The registration ACL now matches the text object-name signature used by the UI. The snapshot now returns false for malformed evidence identifiers rather than throwing, and independently rechecks insurance and roadworthiness expiry against both the current date and the uploaded evidence expiry. Evidence registration also rejects future issue dates and expiry dates preceding issue dates; independent review rejects whitespace-only notes. The regression workflow had a duplicated evidence-test step, which has been removed. These corrections are branch-only and await CI execution.


## Inventory refresh — after the 31 December Ekiti and evidence additions

A fresh recursive Git-tree comparison against the live read-only `supabase_migrations.schema_migrations` registry found **258 branch SQL migration files**, **310 production records**, **191 normalized-name matches**, and **67 unmatched branch filenames**. The 13 duplicate version groups still affect 31 files; no new duplicate prefix was introduced. The increase from the earlier 251/60 inventory is exactly seven newly added branch files:

```text
20261231270000_require_ekiti_motorcycle_riding_permit.sql
20261231280000_require_ekiti_vehicle_inspection_certificate.sql
20261231290000_allow_ekiti_vehicle_inspection_document_type.sql
20261231300000_enforce_ekiti_vehicle_inspection_write_guards.sql
20261231310000_enforce_ekiti_riding_permit_write_guards.sql
20261231320000_require_explicit_parcel_compliance_approvals.sql
20261231330000_require_verified_service_area_evidence.sql
```

These seven are branch-only forward migrations and remain unapplied to production. Their absence from the production migration registry is expected until an approved release plan exists; it is not evidence of a production defect by itself. The 67 unmatched filenames still require the per-file effect/dependency disposition described above. This refresh was read-only: it queried the production migration registry and Git tree only; no schema, data, migration history, Storage, payment or dispatch state was changed.

## Evidence-backed effect ledger — first four unmatched migrations

The first four late-December unmatched files have now been compared against live production function definitions, policy predicates and trigger inventory. See [`MIGRATION_EFFECT_LEDGER_20261231.md`](./MIGRATION_EFFECT_LEDGER_20261231.md) for exact evidence and disposition. Three migrations (310010, 310020, 310030) add behavior not present in the live notification, compliance-revocation/offline, and parcel pre-pickup paths. Migration 310040 adds active-session protections missing from five driver financial table policies; the refund table already has a separate restrictive active-session policy and must not be misreported as unprotected. This classifies four of 67 unmatched filenames; the remaining 58 still require individual effect comparison. This is a read-only assessment, not deployment authorization.

## Second effect-ledger batch — five fare, compensation and readiness migrations

A second production-to-branch comparison classified five additional unmatched files in `MIGRATION_EFFECT_LEDGER_20261231.md`. Results: 3122's effect is already enforced by an existing live trigger, while its new helper is unattached; 3123 is partially represented (column and RPC MFA exist, proposed direct-admin policies do not); 3124 is already represented; 3125 must not be applied as written because it would weaken the stricter live FairFare readiness RPC; 3126 closes a confirmed payout fare/snapshot revalidation gap and needs full isolated payout regression. Combined with batch A, **9 of 67 unmatched files are classified and 58 remain**. No production objects were changed.

## Third effect-ledger batch — Ekiti and parcel compliance

Seven more unmatched files have been compared against live driver/vehicle document helpers, CHECK constraints, attached triggers, admin review RPCs, compliance writer and Storage bucket inventory. The live database does not yet require Ekiti riding permits or VIO certificates, does not prohibit waiving motorcycle-parcel legal-authority/local-permit checks, and has no private service-area evidence table or bucket. The Ekiti write-guard migrations are coupled; one new supersession helper in 3130 is not attached to a trigger and must not be assumed effective. Full findings and test cautions are in `MIGRATION_EFFECT_LEDGER_20261231.md`. **16 of 67 unmatched migrations are now classified; 51 remain.** No production changes were made.

## Fourth effect-ledger batch — service expiry and trip boundaries

Six more unmatched files have been compared against live compliance snapshot/write RPCs, driver availability, booking triggers and document-review functions. The live compliance snapshot and writer do not enforce evidence expiry; the dedicated arrived-to-in-progress service-area recheck and serialized safety-document submission triggers are absent. Driver availability already enforces most of the eligibility intent in 2919, so that migration is mostly represented rather than wholly missing. Vehicle supersession is already checked by the admin review RPC but lacks the proposed direct-update trigger. See `MIGRATION_EFFECT_LEDGER_20261231.md` for evidence and caveats. **22 of 67 unmatched files classified; 45 remain.** No production changes were made.

## Fifth effect-ledger batch — parcel lifecycle and booking compliance

Five more unmatched files have been compared against live parcel lifecycle functions, private state/event tables, PIN attempt handling, Storage policies and the motorcycle parcel booking RPC. Parcel tracking, cryptographic PIN generation, five-attempt lockout and narrowly scoped unrecorded-evidence cleanup are already represented in production; do not replay the older random-PIN migration or duplicate the cleanup policy. The remaining gap is that motorcycle parcel booking creation checks only whether the city is active, not whether the motorcycle-parcel compliance snapshot is approved. See `MIGRATION_EFFECT_LEDGER_20261231.md` for evidence. **27 of 67 unmatched files classified; 40 remain.** No production changes were made.

## Sixth effect-ledger batch — refund and payout integrity

Seven more unmatched files were compared with live refund/payout RPC definitions, table columns, CHECK constraints, triggers and RLS policies. Refund read access and active-session RPC gates are already present, but append-only refund audit is absent. Payout transfer status-transition trigger and recipient snapshot are absent; payout snapshot CHECK exists but is incomplete because required snapshot columns remain nullable; payout claim lacks transactional payment/refund/offer/quote/compensation revalidation. Refund submission currently locks request before payment rather than the consistent booking → payment → refund order. Full evidence and tests are in `MIGRATION_EFFECT_LEDGER_20261231.md`. **34 of 67 unmatched files classified; 33 remain.** No production changes were made.

## Seventh effect-ledger batch — dispatch, session and refund replay

Eight more unmatched files were compared with live function definitions, trigger inventory and PostgreSQL EXECUTE privileges. Confirmed gaps: scheduled reminder SECURITY DEFINER function remains executable by PUBLIC/anon/authenticated; route quota lacks active-session validation; driver online, passenger discovery and booking notifications lack service-compliance gates; service revocation and driver-document invalidation do not withdraw pending offers/offline drivers; Paystack refund claim lacks fail-closed existing-provider-identity handling. The driver-offer compliance guard is already represented by a stronger live trigger and should not be duplicated. Full evidence: `MIGRATION_EFFECT_LEDGER_20261231.md`. **42 of 67 unmatched files classified; 25 remain.** No production changes were made.

## Eighth effect-ledger batch — recruitment, admin MFA and availability

Eight further unmatched files were checked against live market rows, function definitions, RLS policies, role grants, triggers and indexes. The live vehicle-detail RPC/direct-update restriction, active-trip unique index, internal verification helper revocations, busy-driver exclusion and combined driver-offline trigger are already represented. Recruitment city rows exist (233 total, 31 active), but counts alone do not prove exact seed parity; retain inactive-by-default and compare rows before replay. A material admin policy gap was identified: two permissive driver UPDATE policies combine with OR, so the separate AAL2 policy does not constrain the broader admin membership policy. The direct-update path needs a restrictive AAL2 gate or corrected permissive predicate. Full evidence: `MIGRATION_EFFECT_LEDGER_20261231.md`. **50 of 67 unmatched files classified; 17 remain.** No production changes were made.

## Ninth effect-ledger batch — passenger approval, dispute and readiness controls

Eight further files were compared with live tables, RPCs, policies and the launch-readiness function. Passenger vehicle approval, no-show dispute reports and advanced platform foundation tables are not deployed and must remain disabled. The first-market motorcycle readiness flag is already scoped to Ado-Ekiti. Per-market operational detail fields are absent. A significant compliance gap remains: the live service-area snapshot and admin writer allow `not_required` for all eight controls, including core safety controls. Direct payout-ledger admin reads also remain membership-only without AAL2 or active-session filtering. See `MIGRATION_EFFECT_LEDGER_20261231.md` for evidence. **58 of 67 unmatched files classified; 9 remain.** No production changes were made.

## Tenth effect-ledger batch — financial access, dispatch summary and quotas

The final nine unmatched migration files have now been checked against live RLS policies, PostgreSQL table privileges, RPC definitions, cron inventory and the passenger offer-summary function. Confirmed gaps include missing active-session/MFA controls on direct payout-transfer, dispute, compensation and payout-recipient reads; excess authenticated TRUNCATE/REFERENCES/TRIGGER grants on payout recipients; passenger offer summaries that do not recheck service compliance; absent stale-presence cleanup job; and trip-share quota creation without per-passenger serialization. **All 67/67 unmatched branch migration files are now classified in the effect ledger.** This is classification, not approval to replay: some effects are already represented, some are partial, some are missing, and some are intentionally deferred features. No production changes were made.

## Follow-up correction for the admin driver-update policy composition

The live policy audit identified that two permissive UPDATE policies on `public.drivers` combine with OR, so a separate permissive AAL2 policy does not constrain the broader admin-membership policy. Added branch-only migration `20270101000100_enforce_aal2_for_admin_driver_updates.sql` using a restrictive policy that requires admin AAL2 and an active TIMOVO session while preserving ordinary driver self-updates. Added a PostgreSQL fixture covering admin AAL1 denial, admin AAL2 success, ordinary driver AAL1 self-update and inactive-session denial. Wired the fixture into the core service-controls workflow and the migration into the curated schema-replay sequence. **CI pending; production untouched.**

## Follow-up financial direct-read policy composition correction

The live policy audit confirmed that direct owner-read policies on the financial tables did not themselves require an active TIMOVO session. The existing branch migration replaces several named policies, but relying only on permissive policies leaves future or overlooked broad policies able to OR around a new MFA policy. Added branch-only migration `20270101000200_enforce_financial_read_restrictions.sql` with restrictive SELECT policies on payout ledger, payout transfers, payout recipients, payment disputes, cancellation compensation and trip refunds. The restrictive predicate requires an active session and requires AAL2 for admin users; existing permissive policies continue to determine which rows each caller may access. Added a six-table PostgreSQL regression fixture that deliberately creates broad permissive admin policies to prove AAL1 admins remain blocked. The fixture is wired into core service-controls CI, and the migration is included in the curated schema replay. **CI pending; production untouched.**


## Curated isolated schema replay passed — 1 January 2027

GitHub Actions run **53062250616** completed successfully on feature-branch commit `c1d8eb25833614281acf5e4d6cfc9f1e24f4abd1`. It confirmed the read-only production schema snapshot and Storage policy capture, started a disposable local Supabase stack, restored the schema-only baseline, replayed the curated feature migrations not already present in the live schema, applied the single-active-session controls, and passed the configured Auth/TOTP MFA/private Storage, passenger/driver booking, FairFare, trip-chat, public trip-share, motorcycle parcel PIN/evidence, safety-compliance and launch-readiness checks. The stack was stopped successfully.

Scope limitation: this is the custom curated feature replay, **not** a replay of every historical branch migration or proof that all 258 branch migration files can be replayed in canonical order. The run did not apply migrations to production. Later branch-only payout Edge Function live-lock changes are covered by their separate payout safety CI, which remains pending.
