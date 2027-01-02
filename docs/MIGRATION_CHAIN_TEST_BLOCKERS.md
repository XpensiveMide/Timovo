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


## Updated hosted registry comparison — 29 December 2026

The earlier 10 December inventory above is historical and must not be used as the current migration count. A fresh read-only call to the connected TIMOVO Supabase project returned **310 applied migration records**, with latest version `20261223065554`.

At development commit `60fd0dba96295333002f73608fba902c67ae75f9`, the repository had 212 SQL migration files, 194 unique version values and 14 duplicate-version groups. The safety-document serialization migration has since been assigned unique version `20261229200100`, leaving 212 files, 195 unique versions and 13 older duplicate-version groups.

Only 28 local version values match exactly with the remote registry; 166 local unique versions are not exact matches. Because local files and remote records often use different timestamps and migration names, this does **not** mean 166 code changes are definitely absent. Nor does the latest remote version imply that every local file with a later timestamp is safe to push. The migration set needs a reviewed mapping by SQL content/effect, dependency, and remote migration record before any migration operation.

### New regression found and repaired in development

The hosted `public.driver_set_availability(boolean)` function was inspected read-only. The branch's newer replacement had accidentally dropped the existing active-session check, admin-account rejection, partner-vehicle owner permission/contact checks, rental-provider requirement, and offline driver-presence cleanup. The branch migration now preserves those controls while adding current-document checks; disposable regression coverage was expanded. This repair has not been applied to hosted Supabase and its CI result must be checked before relying on it.

### Current safe decision

- Keep production migration operations blocked.
- Do not bulk-rename the 13 historical duplicate-version groups: their versions may correspond to changes already represented under different remote versions, and blind renumbering risks replaying schema changes.
- Build a per-migration mapping of local SQL content to remote migration names and inspect current schema/function/policy effects. Reconcile baseline and migration history in an isolated Supabase environment before preparing an ordered deployment batch.
- Do not use live production as the migration test environment.


### Normalized-name and live-object follow-up — 29 December 2026

The migration-name comparison was refined to strip a leading 14-digit timestamp from hosted migration names. On the inspected repository snapshot this yields **178 normalized name matches**, **34 local names unresolved**, and **132 hosted migration names with no matching local file**. The 178 are still name matches only, not SQL-equivalence proof. See `docs/MIGRATION_REGISTRY_RECONCILIATION.md` for the full map and unresolved lists.

A second read-only catalog/function-marker audit confirmed that several critical branch effects are not present in the hosted schema:

| Effect checked in hosted schema | Present |
|---|---|
| Expiry-aware compliance evidence helper | No |
| Compliance recheck trigger at trip start | No |
| Driver/vehicle safety-document submission serialization triggers | No |
| Superseded vehicle-document approval trigger | No |
| Append-only refund-request audit table | No |
| Disabled-by-default advanced feature-gate table | No |
| Payout recipient-code snapshot column | No |
| Complete trip-earnings payout snapshot constraint | Yes |
| Per-market launch-readiness output marker | No |
| Strict compliance evidence-expiry write validation marker | No |
| Atomic payout claim's exactly-one-successful-payment revalidation | No |
| Refund claim's booking/payment/request lock-order marker | No |

This confirms that the branch contains several safety and financial controls not yet represented in the hosted schema. The presence of a single constraint does not prove the whole migration containing it is applied; the absence of a marker is limited to the exact object/function marker queried. The earlier hosted migration registry remains unchanged.

The hosted `driver_set_availability` function was also compared with the branch replacement. Its pre-existing security and vehicle-arrangement controls have now been restored in the branch replacement and regression fixture. That repair remains pending CI and has not been deployed.

No production data, schema, function, trigger, policy, migration registry or deployment was changed.


### Correction to migration-name counts — 29 December 2026

The initial exact-name comparison counted hosted names with embedded timestamp prefixes as unmatched. The refined normalized comparison strips that optional prefix and supersedes those earlier counts: **178 normalized name matches, 34 unresolved local names, and 132 remote-only names**. The full current mapping is in `docs/MIGRATION_REGISTRY_RECONCILIATION.md`. This changes the name-match inventory only; it does not prove SQL equivalence or change the no-production-migration decision.


## Supabase advisor/security posture snapshot — 29 December 2026

A read-only advisor scan returned **zero critical-severity findings**. Warning-level findings included:

- One anonymous-executable SECURITY DEFINER RPC: `public.get_public_trip_share(text)`. Inspection confirms this is the intended public token-link endpoint: the token is generated from 32 cryptographically random bytes, only its SHA-256 hash is stored, links expire within a bounded 15–120 minute window, can be revoked, and only resolve while the trip is active. The passenger create/status/revoke RPCs have active-session checks. Keep this endpoint public by design, but retain token entropy, expiry, revocation and active-trip checks.
- Leaked-password protection is disabled in Supabase Auth. This is an account-level Auth setting and remains a security-hardening follow-up; no setting was changed.
- 13 RLS initialization-plan performance warnings, 2 multiple-permissive-policy warnings, and 80 authenticated SECURITY DEFINER function warnings. These advisor findings require contextual review; SECURITY DEFINER RPCs are intentionally exposed to authenticated clients where the function body independently enforces role/session/MFA. Do not blanket-revoke them without checking application call paths.
- The 13 RLS performance warnings include payout, compensation, FairFare and parcel read policies; the existing branch optimization migration and later policy definitions need to be reconciled and tested together.

This scan is advisory evidence, not a penetration test. No critical findings were returned; no Auth settings, function grants, policies or database objects were modified.


### Driver availability regression repair — CI verification complete

Core service-safety workflow run `52624912290` completed successfully with **40 steps and zero failures** on commit `4f1f2001fe54304687eda666caf16ef80a6dc29f`. The repaired driver availability replacement and expanded disposable PostgreSQL tests passed, including active-session, admin-role, partner/rental vehicle, current-document, service-area, active-trip and offline-presence checks. The same workflow passed safety-document dispatch concurrency and refund/payout concurrency checks.

This closes the branch-level regression test only. The hosted function remains unchanged; migration mapping, isolated Supabase integration and explicit production approval are still required.
