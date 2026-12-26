# TIMOVO release integrity audit — 26 December 2026

**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `fix/compliance-evidence-lifecycle`  
**Environment:** source review only; no production deployment, database mutation, Auth setting change, payment action, or customer-data change was performed for this audit.

## 1. Verification record

- Confirmed that commit `c5d88c083e5e5f317a143b6be78c23852e773804` exists. Its only changed file is `docs/TIMOVO_UNIFIED_MOBILITY_OPERATING_MODEL.md`; it adds the 20-year Nigerian prosperity compact and feature acceptance standard.
- Confirmed the working branch exists.
- Confirmed the Pages configuration in `wrangler.toml` names the project `timovo`, publishes the repository root, and binds Cloudflare Workers AI as `AI`.
- Confirmed the current branch contains the unified operating model, product roadmap, Security Command Centre, AI chat function, public trip-share Edge Function, trip-share page, payout finalization Edge Function, and staged SQL migrations.
- A GitHub combined-status query for the prosperity-compact commit returned no status records, and no push workflow runs were returned for that commit. **This is not a passing CI result.** CI must be triggered or located and its actual jobs inspected before the branch is called validated.
- Source review is not a live penetration test, authenticated integration test, production configuration check, or proof that a staged migration has been applied.

## 2. Findings requiring controlled follow-up

### P0 — Driver payout finalization integrity

The protected file `supabase/functions/admin-finalize-driver-payout/index.ts` still performs the provider OTP finalization call before an atomic durable OTP claim. The handler also permits a missing Paystack transaction domain during verification and does not persist a durable finalizing/unknown state before the provider call. A timeout can therefore leave an ambiguous provider outcome that needs reconciliation.

**Safety rule:** do not edit this protected handler without the owner's explicit authorization. Do not run a live transfer. Keep payouts disabled or in the existing approved test-only state until a reviewed idempotency/claim design, provider-state reconciliation, strict test/live separation, and isolated tests are complete.

### P0 — Public trip-share cutover ordering

The staged Edge Function `supabase/functions/public-trip-share/index.ts` calls `consume_public_trip_share_rate_limit` before it calls `get_public_trip_share`. The rate-limit RPC and private table are created by `supabase/migrations/20261226190000_public_trip_share_rate_limit.sql`. The later migration `20261226191000_retire_direct_public_trip_share_rpc.sql` revokes direct anonymous/authenticated execution of the old RPC.

Required safe sequence:
1. Recheck the live schema, grants, function definitions, and migration history.
2. Apply only the additive rate-limit migration (190000) after its SQL and privilege review; verify the function/table and service-role-only grant.
3. Deploy the Edge Function and the matching `trip-share.html` page.
4. Verify valid, invalid, expired, revoked, ended-trip, rate-limited, malformed, oversized, unauthorized-origin, and database-error cases using isolated test links and test accounts.
5. Only after the new route is proven, apply the RPC retirement migration (191000), then re-test the public page and confirm the old direct RPC is no longer executable by anon/authenticated.

Do not apply 191000 before the replacement page and function are live and verified. Do not assume the Edge Function can be verified before its rate-limit RPC exists.

### P1 — AI endpoint rate-limit scope

`functions/api/ai/chat.js` uses an isolate-local in-memory `Map` for rate limits. This is bounded and useful as a per-isolate guard, but it is not a globally consistent limit across Cloudflare isolates, deployments, or restarts. It must not be described as comprehensive abuse protection. Add a shared durable rate-limit mechanism and monitor provider usage before increasing public exposure. The current hostname restriction intentionally serves only `timovo.pages.dev`; preview testing must use a separately approved staging design rather than weakening the production-origin check.

### P1 — Authentication hardening status

The Security Command Centre records leaked/compromised-password protection as disabled at the last live inspection. Recheck the current Supabase Auth setting before launch, enable it through an authorized settings change, and verify the resulting state. Do not infer that a historical audit result is still current.

### P1 — Branch CI evidence

The current commit has no status records returned by the checked GitHub status endpoint, and no push workflow run was returned for that commit. Locate the actual workflow definitions and relevant recent run IDs, inspect job steps/logs, and run the relevant test suite before accepting code changes. A missing status is unknown, not success.

## 3. Existing protections to preserve

- Do not alter existing passenger, driver, admin, verification, booking, messaging, or payment records to make tests pass.
- Preserve role boundaries and active-session checks in SECURITY DEFINER RPCs; do not blanket-revoke authenticated execution.
- Preserve the private driver minimum-fare floor and driver-set-fare marketplace model.
- Keep rewards disabled until funding, accounting, reversal, redemption, fraud and appeal controls pass.
- Keep Paystack in test mode and do not initiate production charges or transfers without explicit release authorization.
- Keep car rides and motorcycle parcel delivery separately gated by city-specific legal, insurance, driver/rider, vehicle, safety, support and operational readiness.
- Do not claim 24/7 emergency response, live coverage, guaranteed driver earnings, guaranteed network uptime, zero traffic, or zero cyber risk.
- Keep production deployment, production migrations, Auth settings, provider transfers and permissions changes behind their release gates.

## 4. Mandatory failure-test matrix

Every relevant release candidate must include tests for:

- **Connectivity:** offline before submit, connection loss during submit, reconnect, stale cache, slow response, retry, app background/foreground, and device restart.
- **Duplicate and interrupted actions:** double tap, request replay, webhook replay, duplicate provider event, client timeout after server commit, and uncertain provider response. Each financial or booking action must be idempotent.
- **Booking lifecycle:** simultaneous offers, offer expiry, driver going offline, driver/vehicle/document becoming ineligible, cancellation races, rescheduling, stale location, and dispatch recovery.
- **Traffic and route safety:** route changes, road closures, poor-road reports, flooding, ETA uncertainty, vehicle-route incompatibility, and safe cancellation/re-routing. Never promise traffic-free journeys.
- **Payments:** test/live key separation, signature verification, amount/currency/reference/recipient match, pending/success/failed/reversed states, refunds, reconciliation, duplicate events, timeout and manual recovery.
- **Security:** cross-account access, passenger/driver/admin role confusion, expired/revoked sessions, MFA, object path traversal, upload spoofing, replay, rate-limit bypass, prompt injection, secret leakage and audit-log privacy.
- **Trip sharing:** invalid/expired/revoked token, trip completion, stale location, rate limit, CORS, no-store headers, and direct-RPC retirement.
- **Parcel custody:** pickup and recipient PIN attempts, lockout persistence, wrong recipient, photo evidence integrity, claims, lost/damaged parcel, rider/vehicle eligibility and market activation gate.
- **Recovery:** backup restore, migration rollback/forward recovery, provider reconciliation, incident escalation, support case ownership and status communication.

## 5. Release-state vocabulary

Every feature and market must be labelled with one of these states:

- **Documented:** described in a product or technical document.
- **Implemented:** code/schema exists in the working branch.
- **Automated-tested:** relevant automated checks pass.
- **Integration-tested:** tested with separate authorized test identities and connected services.
- **Production-verified:** verified against the live environment without relying on source assumptions.
- **Enabled:** intentionally activated after all legal, safety, funding, operational and technical gates pass.

A feature must never be promoted to a stronger state merely because its screen, database object, migration file, or documentation exists.

## 6. Audit boundary

This audit is a source-level checkpoint. It does not certify that the application is secure, resilient, compliant, fully tested, or ready to launch. Before any implementation change, inspect the current target file and dependencies again; after the change, inspect the complete diff, rerun the relevant tests, and verify the resulting branch state. Production changes remain separately gated.


### P1 — Booking creation idempotency and weak-network recovery

The passenger booking form currently has a page-local `bookingSubmissionInProgress` guard, but no durable request idempotency key in the inspected create path. Car rides are inserted directly into `public.bookings`; motorcycle parcel requests use `customer_create_motorcycle_parcel_booking`, whose inspected signature accepts no request key and inserts a new booking and parcel records. A timeout after the database commits can therefore leave the client uncertain whether a request exists. The UI correctly tells the passenger to refresh booking history before retrying, but that message is not a server-side duplicate-prevention guarantee.

**Required follow-up before calling booking recovery complete:**
1. Design a server-enforced, passenger-scoped idempotency key for both ride and parcel creation. Preserve existing bookings and parcel records; use additive nullable columns/constraints or an equally safe mechanism.
2. Ensure reuse of the same key returns the original booking result and never creates a second booking or duplicate parcel-spec/recipient records. Reject reuse of a key with a materially different payload.
3. Keep the existing passenger-role, active-session, service-area, parcel validation, RLS and audit controls intact. Do not weaken direct-table permissions or move privileged validation into the browser.
4. Keep a request key across retry/reload without persisting raw phone numbers, addresses or parcel recipient details in browser storage. Do not queue an offline booking as confirmed; require server reconciliation before showing success.
5. Test double taps, slow responses, timeout after commit, reload, reconnect, same-key replay, different-payload key reuse, concurrent submissions, passenger account switching, and both ride and parcel flows against disposable test data.

**Weak-network boundary:** the service worker caches the public app shell and static assets but deliberately excludes authenticated Supabase API paths from caching. Keep that privacy boundary. An offline shell is not offline booking capability; show an honest connection state and reconcile server state before inviting a retry.


### P0/P1 — Live database and feature-branch schema drift blocks safe booking implementation

A read-only inspection of the connected Supabase project `xgtqeoeuxlvqwyqyolki` on 2026-12-26 confirmed:
- Production project status is `ACTIVE_HEALTHY`, PostgreSQL 17.12.
- Production migration history currently ends at `20261223065554` (`improve_scheduled_reminder_reliability`).
- Both GitHub `main` and the feature branch contain migrations newer than the inspected production database. GitHub `main` currently includes migrations through `20261223180000` (`optimize_auth_rls_initplans`) and additional December 23 readiness/dispute migrations, while production stops at `20261223065554`. The feature branch also contains December 26 trip-share migrations. Do not assume either branch's database schema is already deployed.
- Production `public.bookings` has no idempotency-key column or equivalent request-key constraint.
- The production parcel RPC `customer_create_motorcycle_parcel_booking(...)` accepts no idempotency key. It is SECURITY DEFINER, has a fixed empty search_path, and its inspected ACL grants execution to authenticated and service_role (not PUBLIC).
- Production bookings have strict column-level INSERT grants, RLS ownership checks, and numerous active validation, compliance, notification, pickup-code, assignment and record-preservation triggers. Any replacement create path must preserve all of these behaviors; a simplistic RPC rewrite could bypass or break important business controls.
- Production's migration history includes version `20261222102738` (`restrict_passenger_booking_insert_columns`), but a corresponding migration source file was not found in either inspected GitHub migration directory (`main` or the feature branch). Recover and reconcile this historical migration before creating a new migration that depends on its column-level grants.

**Test-environment gate:** the connected Supabase project exposes only a non-persistent `main` preview branch with `with_data=false`; no isolated, seeded development database was available in the branch listing. No production SQL was changed. Do not apply an idempotency migration or test booking writes against production. First establish a disposable, schema-matched test database at an approved cost, or another owner-approved isolated environment; reconcile migration history and missing migration source; then implement and run the full retry/concurrency test matrix there.

This finding supersedes any assumption that a feature-branch SQL migration can be considered safe merely because it is additive. The source code, migration history, live production schema, grants and triggers must be reconciled as one release unit.



### P1 — Live trip-share rollout dependency and abuse-control gap

A source review of the December 26 trip-share changes found a deployment dependency that must be corrected before release:

- `supabase/functions/public-trip-share/index.ts` calls `consume_public_trip_share_rate_limit(bytea)` before it calls `get_public_trip_share(text)`. If the Edge Function is deployed before the rate-limit migration exists in the target database, the first RPC returns an error and the endpoint deliberately responds with HTTP 503. The migration comment currently says to apply the rate-limit migration only after the Edge Function and page are deployed and verified, which reverses the actual dependency.
- The staged cutover migration correctly says the direct anonymous RPC should be retired only after the Edge Function and updated page are deployed and verified. Keep the old RPC available until that end-to-end verification is complete.
- The rate-limit table is keyed only by the hash of the supplied token. This limits refreshes for one valid token, but the inspected code does not establish a global or source/IP-level request limit. Random invalid tokens can therefore create distinct rate-limit rows; cleanup is bounded to 100 stale rows per request. Assess platform-level request limiting and bounded storage/cleanup under token-spray traffic before public release.
- The current security-contract test checks source patterns and configuration, but it does not exercise the actual deployment sequence, database RPC availability, CORS behavior, 429 handling, concurrent rate-limit updates, token-spray behavior, or a real expired/revoked trip-share lookup.

**Required release sequence after database migration history is reconciled:** (1) apply and verify the rate-limit database migration in an isolated test environment; (2) deploy the Edge Function and verify successful RPC calls, fail-closed behavior and rate limiting; (3) deploy the updated trip-share page and verify the full browser flow; (4) only then revoke anonymous execution on the legacy public lookup RPC. Repeat the same sequence in production only after the normal release gates and explicit authorization. Do not retire the legacy RPC early, and do not represent source-pattern tests as integration verification.



### P0/P1 — Production security-advisor findings require deliberate remediation

A fresh read-only Supabase security-issues check on 2026-12-26 reported:

- Leaked-password protection is disabled. Enable and verify Supabase Auth's compromised-password protection before public launch. This is an Auth configuration change and must be separately planned and tested; it was not changed during this audit.
- One anonymous-executable SECURITY DEFINER function is reported: `public.get_public_trip_share(text)`. Its current anonymous execution is part of the legacy public trip-link flow, but it exposes limited trip-route and recent location data to anyone holding a valid bearer token. Keep the token high entropy, private, revocable and short-lived; complete the staged Edge Function replacement before revoking anonymous execution. This finding remains open until the new flow is integration-tested and the old RPC is retired safely.
- The advisor reports 80 SECURITY DEFINER functions executable by the authenticated role. This is a review queue, not proof that all 80 are vulnerable. Representative inspection found several admin functions explicitly require an active TIMOVO session, administrator membership and MFA; passenger/driver functions use caller identity and resource ownership checks. Do not blanket-revoke authenticated execution. Review every flagged function's authorization, data scope, argument validation, search_path and caller role; add negative cross-account and non-admin tests, then remediate only confirmed gaps.
- The advisor also reports 13 RLS policies with per-row auth function re-evaluation, a performance concern rather than an authorization bypass. Address through reviewed policy rewrites and query-plan checks after correctness/security work.

**Verification boundary:** the security advisor is a useful detector, not a complete penetration test or proof of safety. No Auth settings, database grants, RLS policies or production data were changed in this check.



**Follow-up on the 80-function session review:** a read-only query found two authenticated-executable SECURITY DEFINER functions whose definitions do not call `private.timovo_session_is_active()`:

- `public.fairfare_consume_route_quota()` only checks that `auth.uid()` is non-null, then increments that account's per-minute route quota. The inspected FairFare Edge Function callers independently verify the user token and call `timovo_validate_active_session()` before invoking this RPC. This reduces the immediate exposure through the intended application path, but a caller with a stale yet otherwise accepted authenticated JWT may still invoke the RPC directly and consume their own quota. Review whether active-session validation should also be enforced inside the RPC. Do not alter it until migration history is reconciled and regression tests cover FairFare route and quote flows.
- `public.get_public_trip_share(text)` is intentionally public to support bearer-token trip sharing; its access should be removed only through the staged replacement cutover already documented above.

This focused check is not a complete review of all 80 functions. The remaining functions still require per-function authorization and data-scope verification.


### Follow-up — booking INSERT grant provenance and admin MFA review

A further read-only check on 2026-12-26 narrowed two earlier review items:

- The missing production-history migration source `20261222102738` (`restrict_passenger_booking_insert_columns`) remains absent from both the `main` and `fix/compliance-evidence-lifecycle` migration directories. A GitHub path-history lookup for that exact path returned no commits. Do not recreate it from its name or from the resulting ACL alone.
- The current production `information_schema.column_privileges` result confirms that `authenticated` has INSERT only on these `public.bookings` columns: `customer_id`, `service_type`, `pickup`, `destination`, `city`, `state`, `vehicle_type`, `customer_offer`, `currency`, `scheduled_at`, `pickup_latitude`, `pickup_longitude`, `journey_type`, `destination_city`, `destination_state`, `destination_latitude`, and `destination_longitude`. No anonymous INSERT grants were returned. This is a snapshot of the live grant state, not proof of the missing migration's exact historical SQL or rationale.
- The repository does contain an earlier broad-grant migration, `20261215080000_restore_authenticated_passenger_booking_insert.sql`, which grants table-level INSERT to authenticated. The live column-level result is therefore consistent with a later restriction having replaced/bounded that grant, but it does not establish the exact missing migration body. Preserve the current narrow grant state.
- A focused read-only review of all authenticated-executable `public.admin_*` SECURITY DEFINER functions found active-session and admin-membership checks throughout the set. Each also enforces MFA either by calling `public.assert_admin_mfa()` or by an inline AAL2 check. This resolves the earlier concern that a simple literal search for `aal2` could falsely flag functions using the shared helper. This was a definition-level review, not an authenticated negative integration test.

**Disposition:** no SQL, grants, RLS policies, Auth settings, production data, provider actions or deployments were changed. Migration reconciliation remains a hard gate before booking idempotency implementation.

### P0 — Full migration-lineage reconciliation is still blocked

A fresh read-only comparison on 2026-12-26 compared Supabase's production migration history with the repository's `supabase/migrations` directory on both `main` and `fix/compliance-evidence-lifecycle`.

- Production reports **310 applied migration versions** and ends at `20261223065554`.
- The `main` branch contains **207 migration files**; the feature branch contains **223**.
- Only **28** production version IDs have an exact matching filename prefix in the current `main` directory. **282** production history versions have no exact matching source filename in `main`.
- Conversely, **179** `main` migration file version IDs are not present in the production migration history. The feature branch adds 16 further files dated December 26; these are not evidence of production application.
- The current `main` directory contains **13 groups of duplicate migration version prefixes** (15 extra files sharing an already-used prefix). The feature branch has the same collisions. Supabase migration versions must be unique; these collisions need resolution in a clean, reproducible migration history before relying on a fresh branch or CLI migration replay.
- The exact production migration `20261222102738` (`restrict_passenger_booking_insert_columns`) still has no matching file in either branch, and its exact-path GitHub commit-history lookup returned no commits. The current narrow production booking INSERT column grants remain the observed live state; they do not reconstruct the missing SQL.

**Interpretation:** this is broader than one missing migration. The current repository migration directory and production migration history do not form a directly replayable, one-to-one lineage. The 28 exact matches do not prove the remaining schema is represented, and the 179 repository-only versions must not be blindly applied to production. A fresh Supabase development branch that replays `main` could fail or produce a schema different from production. Do not create/reset/rebase/merge a Supabase branch, apply migrations, repair migration history, or alter grants based on this comparison alone.

**Required next work:** establish a canonical migration baseline from verified production schema and recoverable migration source/commit history; map every production version to its original source or an explicitly documented baseline/squash boundary; resolve duplicate version prefixes without rewriting already-deployed history; then replay the canonical sequence in an isolated database and compare resulting schema, functions, triggers, grants, RLS policies and storage policies against production. Only after this is reproducible should booking idempotency and trip-share integration migrations be tested.

This comparison was read-only. No production SQL, grants, RLS policies, Auth settings, customer records, deployments, or payment/provider actions were changed.


### Correction — migration reconciliation must match migration names, not filename timestamps alone

A stricter follow-up compared the production history's `name` field with repository migration basenames after removing the filename timestamp prefix. This is the more appropriate first-pass comparison because applied migration versions and current filename timestamps can differ after migrations are renamed.

This corrects the timestamp-only counts in the preceding section:

- Production has **310** migration-history rows.
- **191** production migration names have a matching migration basename on `main`.
- **119** production migration names have no exact matching basename on `main`.
- Of the **207** files on `main`, **16** have no exact matching production migration name.
- The feature branch has 223 files, including 16 December 26 additions not present on `main`.
- The 13 duplicate filename timestamp-prefix groups (15 additional files sharing prefixes) remain a separate issue requiring review.

The earlier statement that only 28 production migrations matched and that 282 lacked source files was based on exact timestamp-prefix matching and is withdrawn. Likewise, the earlier figure of 179 repository-only migration versions is withdrawn. The corrected name-based comparison still shows substantial lineage gaps, but it is materially narrower.

**Important limitation:** matching names does not prove that the SQL contents are identical to what was originally applied, and a missing basename does not prove the SQL is absent from Git history under another name. The next step is to trace the 119 unmatched production names through repository history, prior branches, commits and deployment artifacts, then compare recovered SQL against live schema objects. Do not infer or recreate missing migration SQL from names alone.

This correction is based on read-only metadata comparisons. No database or production state was changed.


### Historical Git evidence recovery — migration filename alignment and booking grant

Further read-only Git history review on 2026-12-26 recovered examples of why timestamp-only and current-tree-only migration comparisons overstate missing source:

- Commit `57ca814d1f7e0160a21babd5a4efcb835178a217` added the launch-readiness migration using the version recorded by Supabase (`20261223044810`) after a prior file had been named `20261223110000`.
- Commit `9a82f0dc63fce3ceeb389460bb0514a8bfa4e8ab` aligned the FairFare readiness migration filename with the applied version (`20261223045056`) after it had previously been named `20261223111000`.
- Commits `eab4ae2918ba3ed2c555116e73fc53ffa993539c` and `6b090fad4cdfb45c66ff16c221bdd93c8c0e62d0` removed the old mismatched duplicate files after the corrected names were added.
- Additional earlier migration-path history contains other explicit alignment and duplicate-removal commits for FairFare, refunds, rewards and fare migrations. This confirms that migration renaming was a recurring repair practice, not an isolated anomaly.

The booking-grant migration remains unresolved:
- Production history includes version `20261222102738`, name `restrict_passenger_booking_insert_columns`.
- The exact-path GitHub history lookup for the expected filename returned no commits.
- GitHub commit-message searches did not recover a commit for that restriction.
- The current live booking INSERT column grants remain narrow and are recorded in the earlier audit section. The repository's earlier restore migration `20261215080000_restore_authenticated_passenger_booking_insert.sql` is not a substitute for the later restriction.
- A related historical commit `08f053418c30a661555f1782a17f177a7bde1bea` restores passenger booking creation privilege, but it does not establish the SQL body of the later column restriction.

**Updated recovery status:** historical evidence explains some migration-name mismatches and confirms intentional filename corrections. It does not yet recover all 119 production migration names that lack an exact current `main` basename, and it does not recover the missing booking restriction migration. These are lineage gaps, not proof that the corresponding production schema changes are absent.

Next: build a per-version reconciliation ledger with columns for production version/name, current filename match, historical rename/commit evidence, recovered SQL blob, and schema-object verification. Keep unresolved rows explicitly unresolved. Do not rewrite history or apply guessed SQL.

No production changes were made.


### Additional historical recovery — pull requests and branch history checked

A further read-only GitHub review checked the repository's visible branch inventory, all available pull-request pages, and the file changes in the adjacent security-grant pull requests:

- The repository has a substantial set of retained feature, security, hotfix and documentation branches. Their existence is useful recovery evidence, but a branch name or current head alone does not establish that a particular migration was applied.
- The adjacent grant-hardening pull requests #97–#100 contain distinct migrations for verification-document/safety-report grants, live-data grants, privacy/review grants, and editable profile-column grants. Their inspected file diffs do **not** contain the missing `restrict_passenger_booking_insert_columns` SQL.
- Commit-message searches for the missing migration version/name and booking INSERT column restriction did not recover a matching commit. The previously identified passenger-booking privilege restoration commit is not the later restriction and must not be substituted.
- This narrows the likely recovery route but does not prove that the missing SQL never existed: additional historical branches, deleted objects, deployment artifacts or database backups may still contain evidence.

**Disposition:** the `20261222102738_restrict_passenger_booking_insert_columns` migration remains unrecovered. Preserve the live narrow booking INSERT column grants. Do not invent replacement SQL, broaden grants, or mark the migration lineage reconciled. Next, seek a trustworthy original SQL artifact or establish an explicitly documented schema-baseline/squash boundary from a verified schema export, then replay and compare in an isolated database.

This review was read-only. No database, permissions, customer data, production settings, payment actions or deployments were changed.


### Duplicate migration-version groups — exact current `main` inventory

A fresh read-only listing of `main/supabase/migrations` confirms 207 SQL migration files and 13 duplicate 14-digit filename-version groups. The groups are:

- `20261214120000`: harden intercity booking routes; move vehicle storage upload guard; prevent duplicate open Paystack attempts (3 files).
- `20261214130000`: enforce scheduled dispatch window; fix refund selection after failed retry; optimize verified-driver discovery indexes (3).
- `20261214133000`: index support/refund foreign keys; require fresh driver presence for dispatch (2).
- `20261214140000`: enforce one active trip per driver; remove duplicate driver-offer notifications; restrict internal verification helpers (3).
- `20261214150000`: exclude busy drivers from nearby matching; prevent approval of superseded driver documents; throttle driver trip-location writes (3).
- `20261214160000`: harden admin safety-report review concurrency; queue refund after cancellation; revalidate driver eligibility when countering fares (3).
- `20261214170000`: bound supported NGN fares; prefer captured payment in driver trip summary (2).
- `20261215170000`: transactional dispatch-offer notifications; notify driver of offer negotiation changes (2).
- `20261223031000`: capture assigned-driver cancellation when assignment cleared; classify assigned-trip cancellation actor (2).
- `20261223032000`: normalize driver cancellation actor; require admin MFA for driver-protection reviews (2).
- `20261223040500`: FairFare fuel-coverage gaps; fix declined compensation amount (2).
- `20261223043500`: reconcile reversed driver transfers; support-case audit/admin triage (2).
- `20261223045500`: driver payout transfer initiation claim; FairFare motorcycle parcel cost components (2).

These are filename-version collisions, not evidence that any particular SQL was or was not applied. Because production records 310 migration versions and the repository's migration names/versions are not yet fully reconciled, do not mechanically rename files or reorder migration history. First map each colliding file to its production migration identity and deployment lineage; then choose unique, unapplied version identifiers or a verified baseline strategy and validate in an isolated database.

The production migration listing was also re-read and explicitly contains version `20261222102738` named `restrict_passenger_booking_insert_columns`; the corresponding SQL file remains absent from `main` and the inspected candidate branches. The database's recorded migration name confirms the identity, not the missing SQL body.

No migration files or database objects were changed in this review.


### Schema-replay workflow scope limitation

A read-only review of `.github/workflows/full-schema-replay.yml` on `main` found that its disposable schema replay is conditional on the GitHub Actions secret `TIMOVO_SCHEMA_SOURCE_DB_URL` being configured. If the secret is absent, the workflow explicitly skips schema dumping, local Supabase startup, baseline restore, replay and the associated database-backed checks. When enabled, the workflow restores a schema-only production snapshot and explicitly applies a selected list of feature migrations; it is not a generic replay of all 207 files in `main/supabase/migrations` and does not itself reconcile every one of the 310 production migration-history entries.

Therefore, a green run of the separate inline-JavaScript/contract workflow must not be described as proof of a full production-schema replay. Before treating database integration as complete, inspect the actual `full-schema-replay` run and confirm the source-secret branch executed, the intended baseline was captured, and all applicable migration/test steps completed. Preserve the read-only source connection and disposable local target boundary.


### Additional build-integrity defect — Python baseline capture syntax

A direct source inspection found that `main/scripts/prepare_auth_trigger_baseline.py` contains literal `\\n` character sequences in the `if output_path is None` block instead of actual line breaks. That makes the checked-in `main` version syntactically invalid Python and would prevent the Auth-trigger baseline capture helper from running. The current `fix/compliance-evidence-lifecycle` branch has the corrected two-line block. The schema replay workflow on that branch does not currently invoke this helper, so its corrected presence alone does not mean the Auth trigger baseline is being captured or restored.

To prevent this class of regression across the repository, commit `0706a06d647a321efac50fb03ad0b94968dead39` adds `python -m compileall -q scripts` to the inline-JavaScript workflow and includes all `scripts/**/*.py` files in the push path filter. This commit was verified to change only `.github/workflows/inline-js-syntax.yml`. At the time of this audit update, a workflow run for that commit was not yet returned by the available run lookup, so the compile-check is **added but not yet CI-verified**. Do not claim the Python suite passed until a completed run confirms it.

This finding does not justify running or applying any database migration. It is a source/build-integrity repair and validation gate only.


### Additional source-recovery pass — booking INSERT restriction migration

A further exact-path check was run against ten relevant repository refs: `main`, `release/launch-candidate`, `integrated-platform-baseline`, `hotfix/production-dispatch-validation`, `fix/booking-in-workspace`, `booking-workspace-hierarchy`, `fix/checkout-idempotency-input-validation`, `feature/ai-booking-conversation`, `test/launch-candidate-regression-hardening`, and `pre-hardening-backup-2026-12-07`. The file `supabase/migrations/20261222102738_restrict_passenger_booking_insert_columns.sql` was absent from all ten. Additional commit searches for the exact migration name, timestamp, and booking INSERT-column restriction wording returned no matching commits. This extends the earlier branch/path and history searches, but does not prove the SQL never existed in an inaccessible/deleted ref, external backup, or deployment artifact. Status remains **unrecovered**. Preserve the production column-level INSERT grants exactly as observed; do not recreate or broaden them from inference.

The latest repository-wide Python compile check is confirmed successful in GitHub Actions run `51987837896`; its `Compile-check every Python script` step completed with `success`. This is source syntax validation only, not a database schema replay.


### Newly recovered full schema-replay execution evidence

GitHub Actions run `51961648581` (`TIMOVO custom schema replay (feature branch only)`) completed successfully on 2026-12-26 against feature-branch commit `551a0ca24997c8374c932077b243ccd4db73c542`. Its job log confirms the `TIMOVO_SCHEMA_SOURCE_DB_URL` secret was present (value masked), a schema-only public/private dump was created from the live database, and Storage configuration only (5 buckets, 18 policies; no objects/file contents) was captured. A disposable local Supabase stack was started; the schema-only baseline was restored; the workflow replayed the selected feature migrations; and the job passed its expected-object, compliance/dispatch, passenger vehicle approval, profile persistence, no-show dispute, RLS/RPC privilege, driver-location privacy, driver-set fare, real local Auth/TOTP MFA/private Storage, advanced privacy/safe-off, RLS initplan, passenger booking/FairFare/chat, expiring/revocable trip-share, parcel PIN/evidence/claims, and launch-readiness checks. The log explicitly reports `Baseline restore and all pending release migrations succeeded.`

This is a genuine successful schema-baseline replay at that commit, correcting the earlier over-broad impression that no successful replay had been demonstrated. However, the later runs `51961732134` and `51961914726` for the same workflow were skipped, and the successful run was on commit `551a0ca...`, not the current branch head. Therefore the replay pipeline has demonstrated capability, but it is **not yet proven green on the latest branch head**. The workflow applies a selected set of pending feature migrations, not a complete replay/reconciliation of all production migration-history rows and all repository migration files. It does not recover the missing `20261222102738_restrict_passenger_booking_insert_columns.sql` source or prove its lineage.

The job log also records a synthetic logical backup/restore check: application/Auth/Storage metadata was restored into a separate local database and selected records matched; synthetic private Storage objects were byte-for-byte verified and access denial tested for a different authenticated user. The log explicitly limits this result: it excludes managed Realtime and other platform-owned schemas and does not prove restored GoTrue sign-in, encryption-root-key continuity, or recovery of actual production Storage object bytes. Treat this as synthetic restore validation, not a complete disaster-recovery certification.


### Current schema-replay workflow authorization gate

The current `full-schema-replay.yml` on `fix/compliance-evidence-lifecycle` is now `workflow_dispatch` only. It requires the boolean input `confirm_read_only_schema_snapshot=true`, whose description explicitly authorizes a read-only schema and Storage-policy snapshot from the hosted TIMOVO project. The job condition requires both a manual dispatch event and that confirmation. Ordinary pushes must not initiate a hosted snapshot, even when the secret exists. This explains why later push-triggered runs `51961732134` and `51961914726` were skipped. The successful earlier push-triggered run `51961648581` predates this stricter workflow gate. Do not bypass the manual confirmation by changing the workflow trigger or using a push as a substitute. A current-head replay needs the explicit manual confirmation and an authorized workflow-dispatch capability.
