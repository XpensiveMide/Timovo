# TIMOVO migration-chain validation blocker

**Status: release blocker — no production action authorised or performed.**

## What the current CI proves

The PostgreSQL 17 workflows exercise focused, disposable fixtures for scheduled bookings, vehicle document review, vehicle-detail editing, concurrency and Paystack refund reconciliation. They are useful regression tests, but each fixture creates a deliberately reduced schema and, where noted, simulates Supabase Auth helpers, existing triggers or readiness functions.

They do **not** prove that the complete set of TIMOVO SQL migrations applies cleanly to a fresh Supabase project, that every policy and trigger composes with the pre-existing production schema, or that real Supabase Auth and Storage behave as expected.

## Why a complete replay is not currently reproducible

The repository's current migration directory contains the new branch migration set, but does not contain a versioned baseline migration that creates the pre-existing TIMOVO application schema. The new migrations depend on existing objects, including (among others):

- `public.profiles`, `public.drivers`, `public.vehicles`, `public.bookings`, and `public.driver_offers`;
- `public.service_cities`, `public.admin_users`, `public.driver_verification_documents`, `public.trip_reviews`, `public.trip_safety_reports`, and `public.notifications`;
- existing booking/offer/driver triggers and RPCs that the new migrations replace, extend or rely on;
- Supabase-managed `auth` and `storage` schemas, roles, JWT helpers, and Storage buckets/policies.

A plain PostgreSQL service with hand-written minimal tables is not an adequate substitute for those dependencies. Applying the branch migrations to the live TIMOVO database as a way to discover missing dependencies is expressly not an acceptable test.

## Required no-production-data path

Before claiming full migration-chain validation:

1. Create a **schema-only** baseline for the existing TIMOVO application. It must include table definitions, constraints, indexes, functions, triggers, grants and RLS policies required by the branch migrations. It must contain no production customer, driver, booking, document, phone, payment or authentication rows.
2. Review and version that baseline in the repository as a reproducible initial migration or test-only schema fixture. Do not export or commit production secrets, Auth credentials, Storage object contents, or customer data.
3. Run the baseline plus every branch migration, in timestamp order, against an isolated Supabase local stack or a disposable Supabase project. The environment must provide Supabase Auth and Storage semantics; a bare PostgreSQL container alone is insufficient for the full integration claim.
4. Seed only synthetic passenger, driver, administrator, vehicle, document and booking records. Exercise RLS and RPC calls under separate authenticated roles/JWT claims, including administrator aal1 and aal2.
5. Run the existing two-session concurrency tests against the resulting integrated schema, not only their reduced fixtures.
6. Keep Paystack test credentials and webhook callbacks isolated to that test environment. No production provider keys or live callbacks.
7. Save the migration output, schema diff, test results and exact migration commit SHA as release evidence.

## Current safe boundary

- The focused PostgreSQL fixture workflows may be reported as passing only within their documented scope.
- No hosted Supabase staging branch/project has been created.
- Do not use the live TIMOVO project or EquipMarket as staging.
- Do not apply vehicle-verification, scheduled-booking, payment or admin-MFA migrations to production to compensate for the missing test environment.
- Production migration, Edge Function deployment, PR merge and website deployment each remain separate approval gates.

## Read-only live migration inventory (10 December 2026)

A read-only Supabase migration-registry query confirmed **43 migrations** recorded as applied on the live TIMOVO project, from version `20261206080843` through `20261210143459`. The live registry includes the original application security/dispatch/document/payment foundation plus the already-approved Ekiti/Ondo town, Osun town, driver-recruitment-follow-up and trip-lifecycle-guard changes.

This matters for test reconstruction: the branch filenames `202612100006` through `202612100010` are not the same version identifiers recorded in the live Supabase migration registry. A test baseline must preserve the actual applied migration history and account for the already-present effects; blindly replaying every file in the branch directory over a current-schema snapshot could duplicate existing changes or misrepresent the production starting point.

The live schema metadata was inspected read-only. No table rows, functions, policies, migration records, settings, or storage objects were changed. The metadata inspection is not a schema dump and is not sufficient to construct a faithful baseline by itself.

### Public-schema and Storage dependency inventory

A second read-only catalog inventory counted the current live baseline components without reading application rows: **16 public tables, 36 public RLS policies, 37 public functions, 19 public trigger events, 2 Storage buckets and 7 Storage RLS policies**. This confirms that the baseline is more than table DDL: it must also reconstruct function bodies and execution privileges, trigger bindings, RLS policies, Storage bucket metadata and Storage policies. Supabase-managed Auth/Storage internals should be supplied by the local Supabase stack rather than copied from production.

## Latest fixture CI evidence

The documentation commit `d2f3babc44450dc587623b2bd7b12b4d35910336` triggered four PR workflows; all four completed successfully:

- Scheduled booking and vehicle concurrency fixtures — run `48635296113`.
- Vehicle document review MFA fixtures — run `48635296315`.
- Paystack refund reconciliation fixtures — run `48635296298`.
- Vehicle edit RPC fixtures — run `48635296133`.

These results retain the scope limitations above; they are not full Supabase integration evidence.

## Exit criteria

This blocker can be closed only after a clean isolated Supabase environment successfully applies the complete baseline and branch migration sequence, and the integrated authorization, Storage, workflow and concurrency tests pass. Until then, describe the branch as **fixture-tested and awaiting full Supabase integration validation**, not production-ready.


## Replay mapping from the live registry to this feature branch (10 December 2026)

The live migration registry was fetched again directly from Supabase. It contains 43 exact version/name pairs; the final applied versions are:

- `20261210124816_add_ekiti_ondo_towns`
- `20261210124950_add_osun_towns`
- `20261210130532_driver_recruitment_followups`
- `20261210143459_trip_lifecycle_null_status_guard`

The feature branch uses different filenames for related work:

| Branch file | Live registry relationship | Baseline/replay treatment |
|---|---|---|
| `202612100001_vehicle_verification_foundation.sql` | Not applied | Apply after schema-only snapshot |
| `202612100002_prevent_duplicate_open_payments.sql` | Not applied | Apply after schema-only snapshot |
| `202612100003_scheduled_bookings_foundation.sql` | Not applied | Apply after schema-only snapshot |
| `202612100004_driver_offer_public_summary.sql` | Not applied | Apply after schema-only snapshot |
| `202612100005_document_expiry_enforcement.sql` | Not applied | Apply after schema-only snapshot |
| `202612100006_add_ekiti_ondo_towns.sql` | Equivalent town seed already recorded under live version `20261210124816` | Do not replay as a schema change; if the baseline omits rows, seed only the public directory data once |
| `202612100007_add_osun_towns.sql` | Equivalent town seed already recorded under live version `20261210124950` | Same treatment as 006 |
| `202612100008_driver_recruitment_followups.sql` | Already applied under live version `20261210130532` | Its schema effect belongs in the schema snapshot; do not replay |
| `202612100009_nationwide_university_town_recruitment.sql` | The live directory seed was inserted separately; no matching migration version appears in the registry | Reproduce the static directory seed once in test data, not production rows |
| `202612100010_trip_lifecycle_null_status_guard.sql` | Already applied under live version `20261210143459` | Its function effect belongs in the schema snapshot; do not replay |
| `202612100011_serialize_driver_document_review.sql` through `202612100015_serialize_vehicle_detail_edits.sql` | Feature migrations not recorded as applied | Apply after 001–005 in dependency order |

**Important replay distinction:** a schema-only snapshot of the current live database already contains the effects of the four approved live migrations listed above, but contains no application rows. Therefore the test harness must not blindly run all 15 branch migration files. It should restore the snapshot, apply only the unapplied feature migrations (001–005 and 011–015), then add the non-sensitive service-city directory seed exactly once as synthetic/static reference data. The service-city rows must not be copied from production.

## What the read-only catalog query established — and what it did not

The Supabase catalog query successfully retrieved public column definitions, constraints, indexes, policies, trigger definitions and public function definitions, plus Storage policy/bucket metadata. This is useful source material for a schema-only export. It is **not yet a validated, replayable SQL dump**: the connector response was too large to safely capture as a complete artifact in one response, and managed Auth/Storage platform internals, role ownership and every grant dependency still need to be supplied by the Supabase local stack and checked during restore.

Do not convert a partial/truncated catalog response into a baseline migration. The next safe implementation step is to produce a complete schema-only dump with a supported PostgreSQL/Supabase dump tool, verify that it contains no table data or secrets, then restore it into a clean local Supabase stack before applying the feature migrations.

## Latest head validation

The four application/test workflows completed successfully for code head `f25b784c82416f2e06071171bde1b94019d06cf0`. This documentation-only update is commit `6397c22dcc94b0efa86bce11f7ddb43f5369a04e`; it changes no application or SQL code, and the workflows do not rerun for documentation-only paths:

- Scheduled booking and vehicle concurrency fixtures — run `48635951254`.
- Vehicle edit RPC fixtures — run `48635951176`.
- Paystack refund reconciliation SQL fixtures — run `48635951160`.
- Vehicle document review MFA fixtures — run `48635951385`.

These remain focused disposable PostgreSQL fixture results, not full Supabase migration-chain/Auth/Storage integration evidence. The PR remains draft/open/unmerged; no production migration, data write, Edge Function deployment, website deployment, or merge was performed during this update.


## Automated disposable custom-schema replay workflow

A GitHub Actions workflow now exists at `.github/workflows/full-schema-replay.yml`. It runs only on pushes to the feature branch on a disposable GitHub-hosted runner. If the required secret is absent, the job safely skips the export/replay steps instead of failing. It does not deploy, write to, or change the live Supabase project.

The workflow:

1. Uses the official Supabase CLI to dump only the live `public` schema. The CLI's default schema dump excludes row data and custom roles.
2. Reads only `storage.buckets` configuration and `storage` RLS policy definitions. It does not query `storage.objects`, download files, or copy user data.
3. Starts a local Supabase stack on the GitHub runner, restores the custom schema and Storage metadata, then applies only branch migrations `001–005` and `011–015`.
4. Checks that the expected vehicle, document, recruitment, and trip RPC objects exist.
5. Stops the local stack. It creates no downloadable schema artifact and commits no schema dump.

The local managed Auth/Storage services are supplied by the Supabase local stack. This is a migration replay and DDL compatibility check, **not** a complete real-user Auth, MFA, RLS role matrix, Storage upload, or Edge Function integration test. Existing application rows, Auth identities, Storage objects, credentials, and Paystack secrets are not copied. The service-city directory is intentionally not copied because the replay validates schema, not live dispatch data.

### One-time GitHub secret needed to run it

The workflow requires the existing TIMOVO Postgres connection URI as a GitHub Actions secret named `TIMOVO_SCHEMA_SOURCE_DB_URL`. This value is not present in the repository and cannot be retrieved from the Supabase connector. The dump helper passes a password-free connection URI to the Supabase CLI and supplies the password through `PGPASSWORD`, keeping it out of process arguments.

On a phone:

1. Open the TIMOVO Supabase project dashboard and go to **Connect** / **Database connection string**. Use the direct connection URI, or the session pooler URI if the direct endpoint is not reachable from GitHub Actions.
2. In GitHub, open **XpensiveMide/Timovo → Settings → Secrets and variables → Actions → New repository secret**.
3. Set the name to exactly `TIMOVO_SCHEMA_SOURCE_DB_URL` and paste the URI as its value. Save it as a secret; do not put it in a file, issue, commit, or chat.
4. After saving the secret, the next push to `feat/vehicle-verification-foundation` automatically runs the replay. A documentation-only push is sufficient to trigger it; no production branch push is needed.

The source connection is used only for read-only `pg_dump` and SELECT queries. If the existing database password is not available, **do not reset it just for this test**; that would change a live credential and needs separate consideration. The initial feature-branch push runs the workflow with no secret and therefore skips the replay safely. Once the secret is saved, the next feature-branch push performs the replay.

## Current implementation commits

- `5f7e312070c5eaf1b1a726896f509c3da18084c1` — Storage metadata-only snapshot helper.
- `15f62ee016a9a105379817c5a252fe9c31e26ef0` — manual custom-schema replay workflow.
- `973b60e99a8788f26e16682ea40ae1fa5afba70a` — local Supabase project ID.
- `c0488267c0d5269aea93e90a3d118f8bd9dc7765` — clarify workflow scope.
- `12e3a076d0bd3de72aab2da4dff0e4795517db07` — keep the source DB password out of the helper process arguments.
- `b6497381997f118587056d6660cac8ce50e4fa66` — expose the source secret only to read-only export steps.
- `3ab405a01649c2cd93e2cd6b8c18c8a49ba33469` — trigger the replay from the feature branch and safely skip if the secret is absent.
- `c9d6f6c925eae7c4eb608c42c4b99ca85146d3e7` — document the feature-branch trigger and no-production-touch setup.


The workflow file is intentionally kept off `main` to avoid any production-branch push or deployment side effects. GitHub's manual `workflow_dispatch` button is only exposed for workflow files present on the default branch, so the supported no-production-touch path is the feature-branch push trigger after the secret is configured. See the GitHub Actions manual-trigger requirements in the official documentation.


### Password handling hardening

The public-schema dump is now performed by `scripts/dump_public_schema.py`. It removes the password from the URI passed to the Supabase CLI and supplies the password through the libpq `PGPASSWORD` environment variable. The Storage metadata helper follows the same environment-variable approach. The workflow no longer advertises a manual trigger that GitHub would not expose for a workflow file absent from the default branch.


## Full-schema replay and real local Auth/MFA/Storage validation — 11 Dec 2026

The previously missing disposable integration check has now passed on feature-branch commit `8c2fafcc23421e82e640c277923594d8e574b824`: https://github.com/XpensiveMide/Timovo/actions/runs/48713390243.

- The runner exported the live `public` schema only, captured two Storage bucket definitions and seven Storage policies without reading Storage objects or file contents, and restored the baseline into a disposable local Supabase stack.
- All ten pending feature migrations (001–005 and 011–015) applied successfully after the baseline; expected objects were verified.
- Real local GoTrue/Auth tests passed with four synthetic users, including password sign-in, profile RLS, driver application and vehicle ownership, booking privacy/assignment checks, and denial of offers from unapproved drivers.
- A real AAL1 admin session was denied MFA-protected access. Local TOTP enrollment/challenge/verification produced AAL2 and the admin RPC accepted it.
- Private Storage access passed for the owner and AAL2 admin; unrelated access was denied. Synthetic users and the fake object were cleaned up, and the local stack shut down.

**Updated blocker status:** The clean schema replay plus local Auth/TOTP/Storage integration gap is closed for this tested commit. The overall release blocker remains open: focused concurrency suites have passed separately, but they have not yet been run as two-session races against this integrated replay schema; a hosted isolated staging project, authenticated end-to-end passenger/driver journeys, deployed staging Edge Functions, Paystack test-mode webhook/checkout, device/browser validation, security-advisor review and operational readiness are still outstanding. No production migration, merge, Edge Function deployment or website deployment is implied by this CI success.


## Current replay workflow scope correction — 18 December 2026

The replay workflow trigger has been corrected on `feature/role-private-ai`: pull requests targeting `release/launch-candidate` now match the workflow, and pushes to this feature branch can also trigger it. This corrects the earlier mismatch where the PR targeted `release/launch-candidate` but the workflow listened only for pull requests targeting `main`.

**Important scope clarification:** despite its historical filename `.github/workflows/full-schema-replay.yml`, the current workflow is a **targeted schema replay**, not a complete replay of every SQL file on the feature branch. It restores a schema-only snapshot of the current live custom schema and applies only this explicitly reconciled subset:

- `20261216190000_dual_workspace_passenger_capabilities.sql`
- `20261217010000_revoke_legacy_counteroffer_rpc_grants.sql`
- `20261217020000_reapply_strict_driver_set_fares_after_workspace_migration.sql`
- `20261217030000_normalize_vehicle_categories_for_driver_notifications.sql`
- `20261217040000_correct_cancellation_notification_attribution.sql`
- `20261218010000_add_express_logistics_delivery_tracking.sql`

It does **not** currently replay the later branch migrations, including the growth/contact pipeline, partnership support, admin analytics, approved passenger workspace, profile system-field restrictions, security-event feeds, document audit/integrity, vehicle notification fixes, booking-expiry enforcement, partnership RPC correction, or NULL vehicle-arrangement guard. Those require individual ledger and live-object reconciliation before they can be added to the replay list.

The workflow still requires the GitHub Actions secret `TIMOVO_SCHEMA_SOURCE_DB_URL`. If it is absent, source export and replay steps are skipped safely. No secret was created, requested from the live database, or added during this update. Therefore a passing workflow that skips those steps is not evidence of a successful schema replay.

The workflow now labels its success output as a targeted subset replay and explicitly warns maintainers not to add unreconciled migrations. Full branch-chain replay remains blocked until every migration is reconciled and an isolated integrated test environment covers the complete intended sequence.


### Duplicate-run cancellation fix — 18 December 2026

The first replay attempt after the trigger correction was cancelled because the workflow listened to both `pull_request` and `push`, while both events shared the same concurrency group with `cancel-in-progress: true`. The PR and push runs therefore superseded one another before the schema export began.

The push trigger has now been removed. The workflow runs once per pull-request revision targeting `release/launch-candidate` (or `main`), avoiding duplicate PR/push jobs. A newer PR revision may still supersede an older replay, which is intentional. The cancelled runs did not reach the source-schema export or migration replay steps.

The latest workflow run must now be observed from start to finish. A missing `TIMOVO_SCHEMA_SOURCE_DB_URL` secret will still cause the export/replay steps to skip safely; a skipped replay is not a pass.


### Additional read-only live-object comparison — 18 December 2026

The production migration ledger was refreshed. Its latest recorded version remains `20261216044008`; none of the later `20261218*` branch migrations is recorded as applied. A read-only `pg_get_functiondef` inspection also confirmed that the following branch fixes are not yet present in the current live function definitions:

- `driver_save_vehicle_access_details(text,text,text,boolean,text,text)`: production definition does not contain the explicit NULL/blank arrangement rejection from `20261218150000_reject_null_driver_vehicle_arrangement.sql`.
- `driver_submit_fare_offer(uuid,numeric,numeric,uuid)` and `customer_accept_driver_offer(uuid)`: neither production definition contains the immediate-booking-expiry guard added by `20261218120000_enforce_booking_expiry_in_dispatch_rpcs.sql`.
- `notify_dispatch_ready_drivers_of_new_booking()`: production definition does not contain the passenger-label normalization (e.g. Economy car / Comfort car / Executive car) from `20261218100000_fix_dispatch_vehicle_category_notifications.sql`.
- `customer_open_support_case(uuid,text,text,text)`: production definition does not yet accept the `partnership` category from `20261218130000_fix_partnership_support_case_rpc.sql`.

These are confirmed production gaps, not merely ledger-name mismatches. Keep them staged until the isolated replay and complete release validation pass; do not manually patch production or replay individual migrations out of order. The checks above were SELECT/catalog reads only.


### Private document-object integrity comparison — 18 December 2026

A further read-only comparison of live production definitions confirmed that the following protections from `20261218090100_enforce_private_document_object_integrity.sql` are also absent from production:

- `admin_review_driver_document` currently checks latest-submission and expiry rules, but does not verify that an approved document's object exists in the private `driver-documents` bucket under the owning driver's path.
- `admin_review_vehicle_document` currently checks ownership, latest submission and expiry, but does not verify the object exists in `vehicle-documents` under the matching driver/vehicle path.
- `vehicle_has_current_documents` checks approval and expiry but does not verify the underlying private object still exists and remains correctly scoped.
- `driver_has_current_driver_documents` checks approval and expiry but does not verify the identity/licence objects still exist in the driver's private folder.
- The current `private.disable_ineligible_online_drivers()` does not withdraw pending, unassigned offers when a required document becomes invalid or disappears. The staged replacement adds that cleanup while explicitly preserving accepted/arrived/in-progress trips.

The required table columns and Storage object metadata columns were confirmed in read-only catalog queries. These are verified production gaps; the replacement migration remains staged pending isolated replay and review.


## Latest isolated Supabase replay evidence — 18 December 2026

The feature branch now has a successful targeted replay run on GitHub Actions: [run 50246328433](https://github.com/XpensiveMide/Timovo/actions/runs/50246328433), for code head `e842a0ebb6a748aad6eb6a7800b821d19f282221`. The job completed successfully.

The workflow exported a schema-only baseline from the live project using its read-only source credential, captured Storage bucket configuration and policies without copying Storage objects, started a disposable local Supabase stack, restored the baseline, and replayed the explicitly reconciled 13-migration subset. The following integrated checks passed in that disposable environment:

- Private driver-document integrity trigger and execution boundary.
- Passenger vehicle-label to canonical driver dispatch-category mapping, scheduled dispatch notification, NULL-safe vehicle-arrangement validation, and partnership support RPC/constraint.
- Express/Logistics delivery tracking security, proof storage and lifecycle transitions.
- Passenger/driver dual-workspace boundaries and passenger RPC grants.
- Driver location privacy and RPC permissions.
- Strict driver-set fare permissions, state and privacy invariants; legacy counteroffer RPCs remain disabled.
- Local Supabase Auth, TOTP MFA and private Storage access.

The separate dashboard UX, profile/passenger booking regression, inline JavaScript syntax, and Paystack refund reconciliation checks also completed successfully on the same head. All five required checks are green.

**Scope limitation remains:** this is a successful targeted replay of the explicitly reconciled subset against a schema-only production snapshot, not a clean replay of every migration file in the branch and not proof that the entire 120-file historical migration directory is chronologically reproducible. The six duplicate timestamp groups and production-ledger/name reconciliation described above remain release blockers for a full-chain migration claim. Backup/restore evidence, a complete migration mapping and a separately reviewed production migration plan are still required. No production migration, data write, deployment or merge was performed.


## Updated isolated replay evidence — 18 December 2026 (commit ea690c5)

The latest PR revision `ea690c5274d3397e95e7ab2d0280be58ce16f954` completed all five required CI workflows successfully:

- Targeted isolated Supabase schema replay — run [50253463487](https://github.com/XpensiveMide/Timovo/actions/runs/50253463487).
- Dashboard UX validation — run [50253463413](https://github.com/XpensiveMide/Timovo/actions/runs/50253463413).
- Inline JavaScript syntax — run [50253463419](https://github.com/XpensiveMide/Timovo/actions/runs/50253463419).
- Profile and passenger booking regression — run [50253463479](https://github.com/XpensiveMide/Timovo/actions/runs/50253463479).
- Paystack refund reconciliation SQL tests — run [50253463464](https://github.com/XpensiveMide/Timovo/actions/runs/50253463464).

The targeted replay completed every workflow step, including read-only schema export, Storage metadata capture, disposable local Supabase startup, schema-only baseline restore, ordered application of the 15 explicitly reconciled migration files, integrated security checks, local Auth/TOTP MFA/private Storage tests, and shutdown of the disposable stack.

The exact migration subset applied by this run was:

- `20261216190000_dual_workspace_passenger_capabilities.sql`
- `20261217010000_revoke_legacy_counteroffer_rpc_grants.sql`
- `20261217020000_reapply_strict_driver_set_fares_after_workspace_migration.sql`
- `20261218050000_add_approved_passenger_workspace_access.sql`
- `20261218120000_enforce_booking_expiry_in_dispatch_rpcs.sql`
- `20261217030000_normalize_vehicle_categories_for_driver_notifications.sql`
- `20261217040000_correct_cancellation_notification_attribution.sql`
- `20261218010000_add_express_logistics_delivery_tracking.sql`
- `20261218030000_add_partnership_support_category.sql`
- `20261218090000_add_driver_document_review_audit.sql`
- `20261218090100_enforce_private_document_object_integrity.sql`
- `20261218100000_fix_dispatch_vehicle_category_notifications.sql`
- `20261218110000_fix_scheduled_dispatch_vehicle_category_notifications.sql`
- `20261218130000_fix_partnership_support_case_rpc.sql`
- `20261218150000_reject_null_driver_vehicle_arrangement.sql`

**Scope remains limited:** this successful baseline restore and targeted replay is not a clean replay of all 120 migration files in the branch, nor does it resolve the six duplicate timestamp groups or complete the historical production-ledger mapping. It is not a verified encrypted backup archive restore or a full backup disaster-recovery exercise. Complete migration-chain reconciliation, backup archive/restore validation, integrated two-session concurrency tests, hosted isolated staging journeys, staging Edge Functions, Paystack test-mode checkout/webhooks, device/browser validation, security review, and operational readiness remain release gates.

No production schema, rows, migration ledger, credentials, payment settings, deployment, or live account was changed. PR #33 remains draft and unmerged.


## Fresh production migration-ledger and security-advisor snapshot — 18 December 2026

A read-only check against the active TIMOVO Supabase project (`xgtqeoeuxlvqwyqyolki`, PostgreSQL 17) confirmed the project is healthy and the migration registry currently contains **169 applied versions**, from `20261206080843` through `20261216044008`. The latest applied production migration remains `20261216044008_lock_accepted_booking_driver_vehicle_and_fare`. No `20261218*` branch migration is recorded as applied. This registry snapshot supersedes the older 43-migration count earlier in this document; it does not imply that the 120-file feature-branch directory is a clean, ordered migration chain.

A read-only Supabase security-advisor review returned these warning categories:

- One anonymous-executable `SECURITY DEFINER` RPC: `public.get_public_trip_share(text)`.
- 50 authenticated-executable `SECURITY DEFINER` RPCs.
- Leaked-password protection is disabled in Supabase Auth.

A read-only catalog inventory found 87 `SECURITY DEFINER` functions in `public`; all 87 have an explicit function-level `search_path` setting and are owned by `postgres`. Of these, 50 are executable by `authenticated`, and one is executable by `anon`. The three authenticated-executable functions whose configured search path includes `public` are `customer_find_nearby_drivers`, `customer_get_fair_fare_guide`, and `customer_get_fair_fare_guide_v2`; separate catalog checks confirmed that `anon`, `authenticated`, and `PUBLIC` cannot create objects in the `public` schema. This is useful hardening evidence, but it is not a substitute for reviewing every function's ownership, row-level authorization, role checks, and output fields.

### Anonymous trip-share RPC classification

The anonymous-executable `get_public_trip_share(text)` appears to be an intentional public share-link endpoint, not an anonymous admin/data-management RPC. Its current definition validates a 64-character lowercase hex token, hashes it for lookup, requires a non-revoked and unexpired token, and returns data only while the associated trip is accepted/arrived/in progress. It returns a limited trip summary and driver coordinates only when the location update is recent. Its paired authenticated `create_my_trip_share(uuid,integer)` function checks `auth.uid()` owns the assigned active booking, constrains link duration to 15–120 minutes, applies a daily creation limit, revokes prior links for the booking, generates 32 random bytes, and stores only the SHA-256 token hash.

This supports classifying the anonymous advisor finding as **intentional but security-sensitive**, not as a proven exploit. Keep it exposed only if public trip sharing remains a product requirement. Add dedicated tests for invalid/malformed tokens, expired/revoked tokens, ended trips, stale/future locations, and confirming that no passenger/driver identity, phone, plate, or private document data is returned. Review logging and caching so bearer tokens and live coordinates are not leaked.

### Remaining security work (no production changes made)

The 50 authenticated-executable `SECURITY DEFINER` findings must be reviewed one by one. The catalog check found that these functions are owned by `postgres` and that their bodies reference `auth.uid()` (apart from the token-authorized public share reader); this is only a useful screening signal, not proof that each function enforces the correct caller-to-row relationship or administrator/MFA boundary. Preserve the existing explicit grants needed by TIMOVO until each RPC has a verified authorization test; do not blanket-revoke function execution or switch all functions to `SECURITY INVOKER`.

Supabase reports leaked-password protection disabled. Supabase documentation says this feature is available on the Pro plan and above. Do not upgrade the project or change Auth settings as part of this no-cost, read-only review. Record it as a security-hardening item to revisit if the plan supports it.

Official guidance reviewed: [Supabase SECURITY DEFINER advisor 0028](https://supabase.com/docs/guides/observability/advisors?queryGroups=lint&lint=0028_anon_security_definer_function_executable), [advisor 0029](https://supabase.com/docs/guides/observability/advisors?queryGroups=lint&lint=0029_authenticated_security_definer_function_executable), and [Auth password security](https://supabase.com/docs/guides/auth/password-security).

All queries in this section were read-only. No production schema, grants, data, migration ledger, Auth configuration, payment configuration, or deployments were changed. The warning review is an additional release-review item, not evidence that the targeted replay failed.


## Duplicate migration timestamp dependency inventory — 18 December 2026

A fresh recursive Git-tree scan of commit `81a8110331d2a24762837540a2e52d2598f62263` counted **120 SQL migration files** and **six duplicate timestamp groups containing 17 files**. This corrects the earlier informal count of 18 files in the accompanying progress summary.

| Timestamp | Files sharing the timestamp | Initial dependency / review note |
|---|---|---|
| `20261214120000` | `harden_intercity_booking_routes`; `move_vehicle_storage_upload_guard_into_private_schema`; `prevent_duplicate_open_paystack_attempts` | Distinct areas (booking constraints, Storage policy/function relocation, payment-attempt index). Check referenced private schema and Storage policy prerequisites before choosing deterministic order. |
| `20261214130000` | `enforce_scheduled_dispatch_window_during_negotiation`; `fix_refund_selection_after_failed_retry`; `optimize_verified_driver_discovery_indexes` | Replaces negotiation RPCs, replaces refund RPC, and adds indexes. Later strict-fare migrations supersede the negotiation path; preserve chronological dependency semantics, not filename sort alone. |
| `20261214133000` | `index_support_and_refund_foreign_keys`; `require_fresh_driver_presence_for_dispatch` | Index-only changes versus dispatch RPC replacement. Verify all referenced tables/index columns exist in the replay baseline. |
| `20261214140000` | `enforce_one_active_trip_per_driver`; `remove_duplicate_driver_offer_notifications`; `restrict_internal_verification_helpers` | Unique active-trip index, trigger removal, and function grants. Confirm index preconditions and that notification replacement triggers already exist before applying trigger removal. |
| `20261214150000` | `exclude_busy_drivers_from_nearby_matching`; `prevent_approval_of_superseded_driver_documents`; `throttle_driver_trip_location_writes` | Replaces discovery/review functions and creates a private write-guard table/function. Verify private schema, grants, and trigger dependencies. |
| `20261214160000` | `harden_admin_safety_report_review_concurrency`; `queue_refund_for_payment_after_cancellation`; `revalidate_driver_eligibility_when_countering_fares` | Replaces admin review, Paystack success reconciliation, and legacy negotiation RPCs. Payment function lock ordering and service-role-only grant must be preserved; legacy negotiation replacement is later superseded/disabled by strict driver-set-fare policy. |

### Ordering and policy findings

- The duplicate groups are not safely resolved by simply adding one second to filenames or sorting alphabetically. Several files replace existing RPC definitions or alter grants/triggers; their order can change runtime security and behavior.
- The legacy negotiation migrations from 14 December must be interpreted with later policy migrations. The branch contains `20261216042651_enforce_driver_set_fares_only.sql`, `20261216043206_driver_quotes_are_single_final_fares.sql`, `20261217010000_revoke_legacy_counteroffer_rpc_grants.sql`, and `20261217020000_reapply_strict_driver_set_fares_after_workspace_migration.sql`. These later changes establish the intended final policy: one final driver-set fare, passenger accept/decline only. Do not restore counteroffers while resolving timestamps.
- The two files at `20261214133000` are functionally distinct, but the dispatch RPC replacement must be checked against the final driver-set fare implementation and acceptance RPC, not tested in isolation.
- The three `20261214160000` files include payment reconciliation and refund logic. Do not combine or reorder their function bodies without preserving booking/payment lock order, service-role-only execution for verified Paystack callbacks, and admin MFA requirements for review.
- The inventory is a source review, not a migration repair. No SQL filename, migration body, production ledger, or database object was changed by this documentation update.

### Required resolution procedure

1. Build an explicit dependency graph for each duplicate group using object creation/replacement, grants, triggers, indexes, and referenced schemas/tables.
2. Select unique version identifiers that sort after all prerequisites and preserve the intended final definitions; document the exact mapping from old filename to new version.
3. Check the live migration registry before proposing any version renumbering. Never rewrite already-applied production migration history or reuse an applied version.
4. Re-run the schema baseline plus the exact unapplied migration sequence on an isolated Supabase stack, then run policy/RPC/trigger tests against the final composed definitions.
5. Review the resulting SQL diff and migration ledger mapping before any production approval. Production remains out of scope for this branch validation.


## Latest isolated replay result — 18 December 2026

Commit `a90e8bb981eff5216a72e70a96ff4709e1978fb5` corrected the migration filename audit to accept both legacy 12-digit and current 14-digit version prefixes. The latest GitHub Actions run `50257558578` completed successfully:

- The audit scanned all 120 SQL migration files: 16 legacy 12-digit names and 104 current 14-digit names. It retained the six known duplicate timestamp groups (17 files) as explicit warnings; no files were renamed.
- The workflow captured a read-only application-schema and Storage baseline from the configured source, restored it into a disposable local Supabase stack, and replayed the explicitly reconciled subset listed in `.github/workflows/full-schema-replay.yml`.
- All workflow verification steps passed, including immediate/scheduled booking expiry, private driver-document object integrity, dispatch vehicle-category mapping, Express/Logistics transitions and access boundaries, dual-workspace passenger/driver authorization, driver-location privacy, strict driver-set fare permissions/state invariants, local Auth sign-in, profile RLS and photo persistence after a fresh read, TOTP MFA/AAL2 enforcement, and private Storage owner/admin access.
- Synthetic test users and the private test object were cleaned up; the disposable local Supabase stack was stopped.
- Paystack refund reconciliation SQL tests also passed on this commit. Dashboard UX, inline JavaScript syntax, profile/passenger regression and backup-code validation workflows passed.

**Scope limitation:** this is a successful schema-baseline plus explicitly selected migration-subset replay, not a clean replay of all 120 migration files or all 20 migration versions absent from the production registry. The six duplicate timestamp groups remain unresolved. The backup workflow has not demonstrated a complete project restore, and hosted end-to-end journeys, live Paystack test webhooks, and device/browser testing remain release gates. Do not treat this run as production migration approval.

No production schema, migration ledger, Auth configuration, payments, user records or deployment was changed by this validation.


## Additional migration preflight — growth pipeline, security feeds and profile ACL — 18 December 2026

A source review of the five migrations not included in the earlier targeted replay identified an important privilege interaction in `20261218060000_restrict_profile_system_field_updates.sql`.

The production catalog (read-only) showed that `authenticated` currently has a **table-level UPDATE grant** on `public.profiles`. A column-level `REVOKE UPDATE (role, id, created_at, updated_at)` does not override a table-level UPDATE grant in PostgreSQL. Therefore the original draft would not actually prevent authenticated clients from changing those protected columns.

The migration has been corrected to:
1. Revoke table-level UPDATE from `authenticated` and `anon`.
2. Revoke protected column-level UPDATE privileges.
3. Grant authenticated UPDATE only on `full_name`, `phone`, and `avatar_url`.
4. Preserve the existing row-level security policy, so users remain limited to their own profile rows.

The isolated replay workflow now includes the previously omitted migrations in dependency order:
- growth contact pipeline before growth analytics;
- approved passenger workspace access after the dual-workspace capability migration;
- profile field ACL hardening;
- MFA-protected authentication security event feed;
- private application security event capture and admin feed.

A new replay assertion checks that profile table-level UPDATE is absent, only the three intended profile columns are updateable by authenticated users, growth analytics has its MFA/admin gate, security feeds are not executable by anon, security feed outputs do not expose prohibited identifiers, and the four application event triggers/private trigger-function boundary exist.

**Validation status (updated 18 December 2026):** the expanded isolated replay and its new assertions completed successfully on commit `d956f544d5444584983189adaa79db5babe5dabc` in GitHub Actions run [50260645030](https://github.com/XpensiveMide/Timovo/actions/runs/50260645030). The growth pipeline, MFA/admin-gated analytics and security feeds, profile field ACLs, local Auth/TOTP MFA, and private Storage checks all passed. This is a targeted replay of the explicitly selected subset against a schema-only baseline, not a complete replay of every migration in the repository. No production migration, ACL, data, Auth setting, payment configuration or deployment was changed.


## Expanded targeted replay completion — 18 December 2026

The expanded targeted schema replay on feature-branch commit `d956f544d5444584983189adaa79db5babe5dabc` completed successfully: [GitHub Actions run 50260645030](https://github.com/XpensiveMide/Timovo/actions/runs/50260645030). The workflow successfully exported the schema-only source baseline and Storage metadata, started the disposable local Supabase stack, restored the baseline, replayed the explicitly selected migration subset, ran the integrated assertions, tested local Supabase Auth/TOTP MFA/private Storage, and stopped the disposable stack. The new checks for growth pipeline objects, analytics MFA/admin gates, authentication/application security feeds, event-trigger boundaries, and profile column-level UPDATE permissions passed. All six workflows on this commit passed, including dashboard UX, inline JavaScript syntax, profile/passenger booking regression, Paystack refund reconciliation SQL, and backup-code validation.

**Scope remains limited:** this does not establish a clean replay of all 120 SQL migration files, resolve all duplicate timestamp groups, validate every migration version absent from the live ledger, prove a full disaster-recovery restore, or complete hosted passenger/driver journeys, staging Edge Functions, Paystack test-mode checkout/webhooks, device/browser testing, security review, or operational readiness. PR #33 remains draft/open/unmerged. No Production schema, rows, migration ledger, Auth settings, payment settings, deployment, or live account was changed.
