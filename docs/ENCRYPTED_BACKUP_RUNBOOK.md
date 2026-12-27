# TIMOVO encrypted production backups

## Current state: candidate pipeline; live export remains disabled

This is a candidate backup pipeline, not a complete disaster-recovery solution. The workflow is manual-only and fail-closed: it requires both a manual confirmation checkbox and the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true`. Keep that variable unset.

The workflow pins Supabase CLI **3.6.0** and uses `--remote=<database-url>` for its three-file roles/schema/data export. Supabase CLI v3 deprecates `--db-url` and removes it in v4; `--remote=<url>` is the supported replacement. The current Supabase documentation distinguishes managed-schema definitions from managed-schema data:

- The CLI reference says the dump filters out Supabase-managed schemas such as `auth` and `storage`. This describes schema/DDL filtering.
- The platform restore guide explicitly says the database data dump includes records from `auth` and `storage`, including `auth.users`; it separately says Storage object bytes must be transferred outside the database dump.
- The same restore guide says custom policies and triggers on managed schemas need separate capture because managed-schema definitions are excluded.

Sources:
- https://supabase.com/docs/reference/cli/supabase-db-dump
- https://supabase.com/docs/guides/self-hosting/restore-from-platform

An initial disposable PostgreSQL probe using the exact CLI 3.6.0 command completed all three dump commands but failed its assertion because it did not find a `COPY auth.users` section. That is a concrete warning that the platform restore guide's general description cannot be assumed to match this filtered CLI invocation. The probe used a PostgreSQL service with synthetic table shapes, not a full Supabase local stack; it is an initial CLI behavior probe, not a full Auth compatibility test. The corrected follow-up pull-request run completed successfully and emitted all five expected synthetic data sections: `auth.users`, `auth.identities`, `auth.refresh_tokens`, `storage.buckets`, and `storage.objects`. The workflow now fails if any of these sections is absent. The fixture is generic PostgreSQL with synthetic table shapes, not a full Supabase stack, so this confirms the pinned CLI's behavior for those synthetic tables only; it does not establish the exact behavior, privileges, schema filtering, or restore compatibility of a managed Supabase project. The job prints table names only, never row contents.

The synthetic CLI job now performs a separate-target restore drill as well. A second PostgreSQL 17 service is provisioned independently from the source service. `scripts/verify_synthetic_restore.py` refuses non-loopback targets and non-empty public schemas, then replays the roles, schema, and data dumps in order. It creates only minimal synthetic Auth/Storage table fixtures because the CLI filters their managed-schema DDL, and checks that one synthetic public row plus synthetic user, identity, refresh-token, bucket, and object-metadata rows survive the round trip. The job uses no hosted credentials and prints only pass/fail labels.

**Scope boundary:** the generic PostgreSQL drill proves fixture-level SQL replay when managed-schema table shapes are pre-created. The full local Supabase drill now proves synthetic Auth data replay into a fresh local Auth schema, successful GoTrue password sign-in, successful challenge/verification with the restored TOTP factor (an `aal2` token), and refresh-token rotation from the restored session. It also proves synthetic Storage object-byte upload/download/hash verification. These results apply only to the matched disposable local stacks. They do not prove hosted-project restore compatibility, hosted data completeness, recovery-code behavior, hosted session continuity, custom RLS/private-access behavior, or hosted project configuration. The production verifier still rejects managed Auth/Storage data.

The backup validation workflow now has a second integration job that starts a disposable full local Supabase stack with the pinned CLI, creates a synthetic confirmed Auth user, signs in to create session/refresh-token state, enrolls and verifies a TOTP factor, creates a private Storage bucket, and uploads a synthetic object through the local APIs. It then runs the same roles/schema/data dump commands and checks the real local managed-schema table sections by name only. This exercises the real local Auth and Storage schemas and API-generated records, unlike the generic PostgreSQL probe. It remains a local export-coverage test, not a restore test or proof that hosted platform internals/configuration can be recovered. The job destroys its disposable local stack after the test.

The verifier currently checks all 25 TIMOVO public application tables in both schema and data exports and rejects managed Auth/Storage DDL and data sections. That managed-schema fail-closed rule remains in place: successful synthetic local Auth restore, password sign-in, TOTP challenge/verification, and refresh-token rotation do not establish hosted-project completeness, supported hosted restore privileges, or compatibility. The local full-stack integration test confirms export sections for synthetic Auth/Storage records; the isolated second-stack drill confirms password sign-in, restored TOTP producing `aal2`, and restored refresh-token rotation; the Storage drill confirms synthetic object-byte hash verification. These are local test results, not a hosted disaster-recovery proof. Reconcile the application-table inventory after every migration that adds or removes an application table.

## What this candidate captures

- Cluster roles and TIMOVO application schema/data through the pinned Supabase CLI.
- Auth account data: the disposable full local Supabase test confirmed export sections for `auth.users`, `auth.identities`, `auth.sessions`, `auth.refresh_tokens`, and `auth.mfa_factors`, including a synthetic verified TOTP factor. This is local export-coverage evidence only; hosted-project completeness, identity continuity, password/MFA restoration, constraints, privileges, and platform-specific restore behavior remain unverified.
- Storage metadata: the disposable full local Supabase test confirmed export sections for `storage.buckets` and `storage.objects` after creating a private bucket and uploading a synthetic object. This does not model or prove complete hosted Storage metadata, policy/trigger behavior, object-byte restoration, or private-access boundaries.
- Storage object bytes through the Storage API, with a manifest containing paths, byte sizes, and SHA-256 hashes.
- Storage bucket settings and custom Storage RLS policies through a separate data-free catalog capture.
- Three custom `auth.users` trigger attachments, while their trigger functions remain in the application schema export.
- Encrypted SQL and Storage archives using GnuPG AES-256 before Dropbox upload.

The Storage archive contains object bytes and a manifest. The pinned CLI synthetic tests confirm Storage metadata sections for the local fixture, while the separate bucket/policy capture covers configuration. The loopback restore utility recreates bucket settings and object bytes/MIME type in a prefixed bucket namespace, then downloads and hash-checks the bytes against synthetic content. Full hosted metadata, policy, ownership/timestamp, and private-access reconciliation remains outstanding.

## Restore rollback behavior and limits

The loopback-only Storage restore utility records each intended bucket before sending its create request and each intended object path before sending its upload request. This ordering is deliberate: the server may commit either operation even if the client loses the response. If a later operation fails, it attempts to delete the recorded object paths and then delete only the intended new buckets, in reverse creation order. DELETE requests for resources that were never created are harmless. It does not delete pre-existing buckets or objects.

A synthetic regression test now forces a download/verification failure after an object upload and confirms that the utility issues both the object cleanup and bucket deletion requests. This test passed in GitHub Actions run #285. It verifies the rollback request sequence against a mocked Storage API; it does not prove that a live Storage service will always accept the cleanup requests.

Rollback is best-effort, not transactional. If object or bucket cleanup itself fails, the utility reports that rollback was incomplete. Stop and inspect the target's newly created `restored-*` buckets before retrying; do not assume the target is clean. Never point this utility at a hosted or production project: it refuses non-loopback URLs.

## Managed-schema customizations

The previous read-only production catalog inspection found three custom triggers on `auth.users` and fourteen custom policies on `storage.objects`. The candidate captures those definitions separately. The Auth trigger inventory now includes every non-internal trigger attached to `auth.users`, records the trigger function schema, and fails closed if an unexpected trigger exists or an expected trigger no longer maps to its expected function in `public`. It does not copy Supabase's internal managed triggers or functions.

Supabase's platform restore documentation says customizations in managed schemas such as Auth triggers and Storage policies need separate handling. The candidate's SQL attachments are not proof that a compatible target project can restore and run them. A clean isolated restore must verify the trigger/function mapping, policy names, grants, bucket settings, and private-object access.

## What is not yet proven

- Whether the same Auth and Storage export coverage is complete for the hosted TIMOVO project; the local integration test uses a disposable local stack and synthetic records.
- Whether Auth users, identities, password hashes, MFA factors, refresh tokens, and related records can be safely and completely restored into another managed Supabase project.
- Whether Storage bucket/object metadata can be restored with supported privileges and reconciled with separately exported object bytes.
- Whether hosted project constraints, policies, triggers, grants, and platform-specific managed-schema behavior match the disposable local stack.
- Whether Auth data can be restored into another managed Supabase project without unsupported writes to managed schemas has not been proven.
- Auth provider configuration, redirect URLs, signing keys, SMTP settings, and project-level configuration require separate recovery.
- Edge Functions, secrets, Realtime publications, scheduled jobs, and other project configuration require separate recovery.
- A loopback-only Storage restore utility is now included in the recovery candidate. It verifies the archive before writing, refuses non-loopback targets, refuses pre-existing target bucket IDs, creates a separate prefixed bucket namespace, uploads each object, downloads it again, and compares byte counts and SHA-256 hashes. CI exercises this against a disposable local Supabase Storage service using synthetic content only. This is a same-local-project bucket-isolation drill, not a separate hosted-project restore. It does not yet prove full Storage metadata fidelity, object ownership/timestamps, custom policy restoration, or private-access boundary behavior.
- A full restore of application rows, Auth state, Storage metadata, Storage object bytes, and private access boundaries has not been proven on a separate hosted Supabase project.
- A successful encrypted upload would not prove that the project can be restored.

The Dropbox uploader checks that the API response reports the expected destination path and byte size. It does not download the uploaded archive or independently verify Dropbox's remote content hash. Treat this as upload-metadata confirmation, not remote read-back integrity verification.

Do not query or print password hashes, MFA secrets, refresh tokens, or other credential material into logs, issues, pull requests, or chat. Do not run a production export to validate the CLI. Resolve remaining uncertainties using synthetic data and then test restoration in an isolated target.

## Required GitHub Actions secrets

Configure these under repository Settings → Secrets and variables → Actions. Never paste values into source code, issues, pull requests, or chat.

| Secret | Purpose |
|---|---|
| `TIMOVO_BACKUP_DB_URL` | Direct PostgreSQL connection URI with SSL required |
| `TIMOVO_SUPABASE_URL` | Supabase project URL |
| `TIMOVO_SUPABASE_SERVICE_ROLE_KEY` | Service-role credential for Storage export; treat as root credential |
| `TIMOVO_BACKUP_PASSPHRASE` | Unique random passphrase of at least 32 characters |
| `TIMOVO_DROPBOX_ACCESS_TOKEN` | Dropbox token with minimum required `files.content.write` access |

Keep the encryption passphrase separately from Dropbox and GitHub. Losing it makes archives unrecoverable.

## Required validation before approval

1. Run code/unit tests without production credentials. Confirm the verifier's required application-table inventory matches the current migration state.
2. Keep the exact pinned CLI commands covered by the disposable local Supabase integration job. It creates a synthetic user, identity/session, verified TOTP factor, private Storage bucket, and object through local APIs. Inspect only table-section names/counts—never credential values. Add synthetic TIMOVO application rows when a full local application-schema replay is available.
3. Treat the seven local Auth/Storage section checks as export-coverage evidence only. Re-run them after CLI or local Supabase configuration changes, and investigate any missing section rather than assuming coverage.
4. Run the automated synthetic roles/schema/data restore drill into its separate disposable PostgreSQL target. This is fixture-level SQL replay evidence only; it is not a Supabase managed-service restore. Never restore over production.
5. Completed locally: verify synthetic Auth data replay into a fresh local stack, GoTrue password sign-in, restored TOTP challenge/verification to `aal2`, and refresh-token rotation. Still required separately: hosted account/identity continuity, recovery-code behavior, hosted session/signing-key expectations, and supported isolated hosted restore.
6. Restore application schema/functions, then apply separately captured Storage bucket/policy SQL and Auth trigger SQL. Verify bucket settings, the exact three trigger/function mappings, and fourteen Storage policy names.
7. Run the loopback-only synthetic Storage restore drill. Then separately validate a complete isolated-project restore of object bytes, bucket/object metadata, custom policies, and private-access boundaries before any hosted recovery claim.
8. Recreate Auth providers, redirect URLs, secrets, Edge Functions, Realtime publications, and other project configuration.
9. Test passenger/driver sign-in, profile persistence, booking history, driver workflow, and private file access against the isolated restore.
10. Produce a recovery report documenting gaps, rollback, and pass/fail evidence.

Never restore over the live TIMOVO project. No production export or restore is approved by this runbook. Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset until every recovery requirement has passed.

## Archive layout

- `01-DATABASE`: encrypted roles, application schema, and filtered CLI data SQL. Local synthetic Auth/Storage export sections are confirmed, but hosted completeness and restore compatibility remain unverified; the fail-closed verifier rejects these managed-schema data sections for now.
- `03-STORAGE-FILES`: encrypted Storage object archive, manifest, bucket settings, and Storage RLS policy SQL. Object-byte export is separate from metadata restoration, which remains unproven.
- `02-AUTHENTICATION`: custom Auth trigger attachments. Auth account data appears in local synthetic export coverage, but hosted completeness, identity continuity, and supported restore remain unverified.

A green CI run validates code and synthetic local restore fixtures only. Disaster recovery remains incomplete until hosted export completeness, supported hosted restore, project configuration, and application-level recovery are validated in an isolated target.


## Supabase managed restore option (future, paid-only)

Supabase currently documents a beta **Restore to a new project** feature. It can transfer database schema/data, roles, permissions, Auth user data (including hashed passwords and authentication records), and the encryption root key. It does not transfer Storage object bytes/settings, Edge Functions, Auth settings/API keys, Realtime settings, or integrations; those require manual reconfiguration.

This feature is restricted to paid-plan users with physical backups enabled on the source project. The restored project incurs additional monthly costs based on mirrored resources, and Supabase presents cost estimates before starting. It is therefore **not an available zero-cost recovery path for TIMOVO right now**. Do not start a clone, enable paid backups, upgrade the organization, or create a restored project without a separate explicit budget decision.

Official documentation: https://supabase.com/docs/guides/platform/clone-project

This is a potentially stronger future hosted recovery route than hand-replaying managed Auth tables. It does not replace the free synthetic CI work, and it must not be described as tested for TIMOVO until an isolated restore is actually performed and verified.


## Auth identity and session continuity: signing-key distinction

Supabase's Auth migration guidance confirms that Auth tables (including users and password hashes) can be migrated, but preserving existing access-token validity is a separate concern. Each project has its own token signing key:

- If the destination uses a different signing key, existing JWTs become invalid and users must sign in again. This is the normal safe expectation for a recovery target.
- Reusing a signing key can preserve token validity only in supported shared-secret signing-key configurations. Supabase says asymmetric private signing keys cannot be exported/reused in this way.
- Do not assume that copying Auth rows preserves active sessions. The destination's signing-key configuration must be independently understood and validated; this project must not attempt to export or print signing secrets into CI, logs, GitHub, or chat.

Official guidance: https://supabase.com/kb/troubleshooting/migrating-auth-users-between-projects

**TIMOVO recovery acceptance criterion:** account IDs and password sign-in should be verified in a safe isolated target; existing JWT/session continuity is not required for a successful recovery. If signing keys differ, plan for users to authenticate again. Do not change production signing keys or rotate production keys as part of this work.


## Isolated Auth restore and GoTrue sign-in drill

The local Supabase integration workflow now provisions a second, independently named local Supabase stack on separate loopback API, database, and shadow-database ports. It exports only synthetic auth-schema data from the source stack with pg_dump --data-only, leaving the destination's own Auth migration ledger intact. The export is replayed into the fresh destination's already-migrated Auth schema; no production project or credentials are involved.

The source fixture creates two synthetic users: one exercises session and TOTP-factor export coverage, and a separate confirmed email/password account is reserved for the restore acceptance check. After replay, the workflow calls the destination GoTrue password-token endpoint and requires a non-empty access token and the expected synthetic email. This is a real Auth-service sign-in check against the restored password hash, not merely a SQL row-count assertion.

The workflow prints no access tokens, password hashes, TOTP secrets, database URLs, service-role keys, or restored row values. Both disposable local Supabase stacks are stopped and erased by the always-run cleanup step.

**Verified in GitHub Actions run #51150544577:** synthetic Auth data exported from one local Supabase stack was replayed into the managed Auth schema of a fresh local stack running the same pinned CLI/platform image. GoTrue authenticated the restored synthetic password account; the restored verified TOTP factor completed a fresh challenge and issued an `aal2` token; and a refresh token from the restored source session rotated successfully on the destination. The same run passed the synthetic Storage object-byte restore/hash check and all other CI jobs. The test logs print only pass/fail messages, not credentials or token values.

**Verified in GitHub Actions run #51152181555:** the local Storage drill additionally fetched restored bucket metadata and asserted `public=false`, then attempted anonymous downloads of both the source and restored synthetic objects; both were denied. The same run passed all three jobs (validation, generic synthetic CLI dump/restore, and full local Supabase Auth/Storage integration). This confirms the tested local private-bucket boundary only; it is not evidence of hosted Storage policy fidelity or hosted project restore.

**What it still would not prove:** hosted TIMOVO export completeness; hosted-to-hosted restore compatibility; preservation of existing JWT validity; hosted refresh-token/session continuity; recovery-code behavior; hosted TOTP compatibility across projects; OAuth identities/provider settings; custom Auth trigger behavior; email/SMTP/provider configuration; or other hosted project settings. The synthetic fixture and local image versions are controlled test conditions, not a substitute for a hosted recovery rehearsal. Do not relax the production verifier's managed-schema fail-closed rule based solely on this test.


## Live project configuration inventory (read-only snapshot, 2026-12-22)

A read-only inventory of the active TIMOVO Supabase project found these installed PostgreSQL extensions:

| Extension | Installed version | Schema |
|---|---:|---|
| pg_cron | 1.6.4 | pg_catalog |
| pg_stat_statements | 1.11 | extensions |
| pgcrypto | 1.3 | extensions |
| plpgsql | 1.0 | pg_catalog |
| supabase_vault | 0.3.2 | vault |
| uuid-ossp | 1.1 | extensions |

This is an inventory, not a portable extension restore script. Extension availability, supported versions, schemas, dependencies, and managed-service ownership must be checked on a destination before recreation. Do not blindly issue CREATE EXTENSION for every extension advertised by a platform catalog.

The live project had four active deployed Edge Functions at this inspection:

| Function | Deployed version | JWT verification |
|---|---:|---|
| paystack-webhook | 18 | false (webhook performs provider-signature verification) |
| trip-payment-checkout | 17 | true |
| admin-submit-trip-refund | 7 | true |
| trip-payment-status | 6 | true |

Their deployed bundles include these local helper files: `helpers.ts`, `checkout_helpers.ts`, `refund_submission_helpers.ts`, and `payment_status_helpers.ts` respectively. The function source inventory reads source code but does not export or disclose secret values.

The function code references these environment-variable names (names only; values are never captured here): `PAYSTACK_SECRET_KEY`, `PAYSTACK_WEBHOOK_SECRET`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and `PAYSTACK_ALLOW_LIVE_PAYMENTS`. These are a code-derived reference list, not proof that every variable is currently configured in the hosted function environment. Secrets must be re-created through the secure dashboard/API path and must never enter Git, CI logs, or this runbook.

**Still not captured/validated by this candidate:** hosted Auth provider and URL settings, SMTP configuration, signing-key state, secret presence/rotation state, actual deployed function bundles and versions as a restorable artifact, function environment values, Realtime publications, Vault contents/keys, and project-level operational settings. The read-only inventory is not a backup. A later recovery phase must produce a secret-safe configuration manifest, a reproducible source bundle for each deployed function, and isolated-target validation without changing production settings.


## Deployed Edge Function source parity check (read-only, 2026-12-22)

The four active deployed function bundles were fetched from the live project and compared byte-for-byte (after trimming only trailing whitespace) with their tracked source files on the TIMOVO `main` branch. Every deployed file matched:

| Function | Live version | Tracked files compared | Result |
|---|---:|---|---|
| paystack-webhook | 18 | `index.ts`, `helpers.ts` | Exact match |
| trip-payment-checkout | 17 | `index.ts`, `checkout_helpers.ts` | Exact match |
| admin-submit-trip-refund | 7 | `index.ts`, `refund_submission_helpers.ts` | Exact match |
| trip-payment-status | 6 | `index.ts`, `payment_status_helpers.ts` | Exact match |

This is a useful recovery improvement: the currently deployed source bundles are reproducible from the tracked repository at the time of inspection. The check did not redeploy functions, capture secret values, or prove that a future destination has the same environment, platform runtime, network access, or provider configuration.

**Recovery acceptance still required:** deploy these tracked bundles into an isolated destination project, recreate required secrets there through a secure channel, verify the expected JWT settings, and run function-specific smoke tests with synthetic fixtures. Do not deploy or alter the live production functions as part of this recovery drill.


## Revalidation after configuration and source-parity inventory (2026-12-22)

GitHub Actions run **#51155881811** completed successfully after the live configuration inventory and Edge Function source-parity notes were added:

- validate: success; 51 Python unit tests passed.
- synthetic-cli-dump: success; the synthetic public marker, Auth user/identity/refresh-token rows, and private Storage bucket/object metadata were restored and matched in a separate empty PostgreSQL target.
- local-supabase-cli-dump: success; the previously documented isolated GoTrue password sign-in, verified TOTP-to-AAL2, refresh-token rotation, and private Storage anonymous-denial checks passed again.

The run emitted non-fatal dependency/runtime deprecation warnings. They did not fail the checks. The generic PostgreSQL fixture still explicitly does not validate managed Supabase Auth/Storage compatibility, sign-in, MFA, object bytes, RLS, or hosted project configuration; those are covered only to the extent described by the separate local Supabase integration job.

This run is a successful revalidation of the existing synthetic/local checks. It does not close the hosted recovery acceptance criteria or authorize production backup, restore, key changes, or deployment.


## Isolated hosted destination availability check (2026-12-22)

A read-only Supabase branch inventory returned one entry named `main`, marked as the default branch, with `project_ref` equal to the production project reference. It does not identify a separate hosted destination project reference suitable for an isolated Edge Function deployment or hosted restore rehearsal. The inventory is not evidence that a separate recovery target exists.

At the time of this initial check, the latest successful GitHub Actions run (#51158008559) had no retained workflow artifact. This gap was subsequently closed by the secret-free source-bundle workflow documented below; the new artifact is a repository-backed source package and does not itself prove hosted restore readiness.

**Gate:** do not deploy functions, replay data, change secrets, or merge a Supabase branch until a genuinely separate isolated destination with its own project reference and approved cost is available. Do not treat the production project's default `main` branch entry as an isolated target.


## Secret-free Edge Function source artifact (2026-12-22)

The recovery branch now includes the three payment helper files that had been omitted from its first source package. They were copied from tracked `main` source after confirming that the deployed helper modules returned by the Supabase read-only function API match those files byte-for-byte. The resulting source package includes all tracked files for the four active payment/webhook functions:

- `paystack-webhook`: `index.ts`, `helpers.ts`, `helpers_test.ts`.
- `trip-payment-checkout`: `index.ts`, `checkout_helpers.ts`.
- `admin-submit-trip-refund`: `index.ts`, `refund_submission_helpers.ts`.
- `trip-payment-status`: `index.ts`, `payment_status_helpers.ts`.

GitHub Actions source-bundle run **#51161420846** completed successfully and retained artifact **17590613808**, named `timovo-edge-function-recovery-89c7436f3e552c0e0f29d49af7de81adb026c72c`. The artifact is retained until 2027-03-22. The inner recovery ZIP SHA-256 is `e9893657897a5d09f86c52ff6ce4c61e5014e20b071e1b45b27a51ae9db9ea8e`; the GitHub artifact archive digest is `095b773f0d526428963a7ca7c2ecdc04c8d6ea0f030f1a71677c6a46da18ae43`. Its manifest is valid JSON, contains no secret values, and every listed file path and SHA-256 was independently checked against the ZIP contents (10 entries total including the manifest; nine source files checked; zero path/hash mismatches). The packaging workflow now runs this same manifest/path/hash verification automatically before retaining each artifact; GitHub Actions run **#51161259215** passed that integrity step.

The first packaging attempt exposed two manifest defects (paths included an extra directory prefix and the JSON ended with a literal escaped newline). Both were corrected before this retained artifact was accepted. The final artifact contains four function folders and all ten ZIP entries listed above.

This is a reproducible, secret-free copy of tracked repository source. It does not include provider secret values or prove that Edge Function environment variables, Auth configuration, project settings, database state, or a hosted recovery destination can be restored. The isolated hosted destination gate remains closed; no functions were deployed, no secrets changed, and no production data was replayed.

## Recovery release decision — 2026-12-27

**Decision: NO-GO for hosted disaster-recovery sign-off.** This is a release gate, not a statement that the local recovery code failed.

| Evidence | Acceptance status |
|---|---|
| Disposable PostgreSQL SQL replay | Passed previously |
| Disposable full Supabase Auth/Storage drill | Passed previously |
| Secret-free tracked Edge Function source bundle | Passed previously |
| Separate hosted destination identified | Not established |
| Hosted Auth and Storage completeness | Not established |
| Hosted private-object access and function configuration | Not established |
| Production export approval | Not granted |

The current production verifier's managed-schema rejection must remain intact. A successful local drill or source archive is not permission to relax it. The separate hosted destination, cost authorization, supported restore method and isolated acceptance evidence must be recorded before changing this decision.

### Required evidence before changing the decision

1. Record the separate destination's identity and isolation confirmation without exposing credentials.
2. Document the approved supported restore procedure and explicitly identify unsupported managed-schema writes.
3. Record synthetic-only hosted test results for application data, Auth sign-in/MFA where supported, Storage bytes and private access, and function configuration.
4. Record operator, date, rollback/cleanup outcome and evidence links. Record any failed or skipped test explicitly.
5. Define RPO and RTO as measured objectives only after a representative rehearsal; do not infer them from local CI duration.
6. Obtain explicit approval before any paid resource, production export, or live configuration change.

Until then, keep live export disabled, keep the approval variable unset, and retain the draft PR. This decision does not block continued local tests or passenger-car feature development; it does block claiming production disaster-recovery readiness.


## Pilot incident recovery decision sheet

Status: hosted recovery NOT PROVEN. This section defines operating targets and evidence requirements, not measured recovery capability.

### Severity and ownership

| Severity | Example | Immediate action |
| --- | --- | --- |
| SEV-1 | Wrong-account data exposure, unauthorized payments, widespread booking corruption | Pause affected booking/payment entry points; preserve evidence; appoint incident lead. |
| SEV-2 | Login, dispatch, profile or refund outage without confirmed data exposure | Pause affected service if safe operation is uncertain; preserve logs and timestamps. |
| SEV-3 | Isolated UI defect with safe workaround | Record reproduction and monitor; no restore without incident-lead approval. |

One incident lead coordinates; one operator executes approved technical steps; a second person independently verifies target, scope and outcome. Record UTC timestamps, commit, incident ID, affected component and redacted evidence. Never paste credentials, user data, MFA seeds or object contents into the incident log.

### Recovery objectives (proposed, not verified)

- RPO target: at most 24 hours for application data once a verified daily backup exists. No current hosted RPO guarantee.
- RTO target: four hours for essential pilot functions after a supported hosted recovery procedure and target exist. No current hosted RTO guarantee.
- Essential functions: passenger authentication, profile access, car booking, dispatch, cancellation, support visibility and payment reconciliation. Live charges/payouts remain separately gated.
- If either target cannot be demonstrated in an isolated drill, pilot sign-off remains blocked or must explicitly accept a revised target and mitigation.

### Recovery order and stop conditions

1. Contain incident; pause unsafe booking/payment paths without deleting evidence. Record last known good time and suspected data-loss window.
2. Verify incident lead approval and second-person review. Never run candidate export or restore against production; keep repository approval variable unset.
3. Identify last independently verified backup and source commit; check encryption/decryption access and manifest integrity in an approved isolated environment.
4. Establish separate supported hosted target only after explicit approval and budget. Confirm target ID independently; never reuse production. If target, supported managed-schema procedure or required privileges are unavailable, STOP.
5. Restore application schema/data using approved procedure; reconcile table counts and integrity constraints. Stop on missing or unexplained records.
6. Validate Auth using synthetic accounts only; test sign-in, recovery and session isolation. Do not assume local synthetic success proves hosted compatibility.
7. Restore Storage metadata/bytes through supported procedure; verify manifest counts, hashes, private-access denial and authorized access. Stop on missing bytes or unexpected public access.
8. Reapply approved configuration, functions and secrets through separate secure process. Verify no production endpoint or live payment key is connected to the target.
9. Run isolated booking, dispatch, cancellation and payment-reconciliation smoke tests with synthetic data; reconcile provider state separately without initiating real charges/refunds.
10. Second reviewer signs off evidence; record actual RPO/RTO, gaps and residual risk. Production cutover requires a separate explicit approval and rollback plan; this runbook does not authorize cutover.

### Minimum evidence before pilot sign-off

- [ ] Named incident lead, backup operator and independent verifier.
- [ ] Verified backup age and independently checked encrypted archive read-back/hash.
- [ ] Supported separate hosted recovery target and documented managed-schema compatibility.
- [ ] Synthetic Auth, private Storage, application data and booking smoke tests passed.
- [ ] Actual elapsed RTO and observed RPO recorded, not inferred from local tests.
- [ ] Payment reconciliation and live-mode lock verified; unresolved discrepancies assigned to an owner.
- [ ] Explicit decision: GO / NO-GO / conditional acceptance with expiry, owner and compensating controls.
