# TIMOVO encrypted production backups

## Current branch validation status — 26 December 2026

**NOT APPROVED FOR LIVE EXPORT OR DISASTER-RECOVERY SIGN-OFF.** Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset. Do not dispatch this workflow with the confirmation checkbox enabled.

The current `.github/workflows/encrypted-production-backup.yml` uses Supabase CLI `supabase db dump` for roles, schema, and data; it does not use raw `pg_dump` custom format. The older statements below that describe the current workflow as raw `pg_dump` are historical and must not be read as an accurate description of the checked-in workflow.

The current workflow on `fix/compliance-evidence-lifecycle` now has all called helper scripts present and their synthetic component tests passing:
- Present: `scripts/verify_supabase_cli_backup.py` (checks application tables, Auth account records and Storage metadata in the CLI data dump; synthetic tests pass).
- Present: `scripts/verify_storage_backup.py` (archive integrity verifier; synthetic tests pass).
- Present: `scripts/prepare_storage_schema_baseline.py` and `scripts/prepare_auth_trigger_baseline.py` (Storage policy SQL is replayable and idempotent; both baseline generators have isolated tests).
- Present: `scripts/backup_supabase_storage.py` (read-only Storage object exporter; synthetic integration tests pass, including nested folders and streaming response lifecycle).
- Present: `scripts/upload_encrypted_backup_to_dropbox.py` (chunked Dropbox upload-session helper; synthetic tests cover multi-chunk ordering, offsets, encrypted-file-only input, safe paths and returned metadata).
- Auth account data: included in the CLI `data.sql` export and checked by `scripts/verify_supabase_cli_backup.py`; independent restore proof remains outstanding.

The separate `feature/encrypted-production-backups` branch is heavily diverged (168 commits ahead and 935 behind at the last comparison). Do not merge it wholesale. Its successful component tests do not validate this branch's workflow or prove a complete restore.

The current Supabase CLI `--data-only` export includes data from managed Auth and Storage schemas, even though the schema export omits their managed schema definitions. Supabase's current backup documentation explicitly says `data.sql` includes user password hashes, MFA factor secrets and active refresh tokens. TIMOVO's verifier now requires core Auth records (`auth.users`, `auth.identities`, MFA factors, sessions and refresh tokens) plus Storage bucket/object metadata. Custom Auth/Storage triggers and policies still require separate capture, Auth provider settings and signing keys require separate configuration, and Storage object bytes still require the Storage archive exporter. Independent restore proof remains mandatory.

Official references reviewed for this decision (26 Dec 2026): [Supabase Backup and Restore using the CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore), [Restore a Platform Project to Self-Hosted](https://supabase.com/docs/guides/self-hosting/restore-from-platform), and [Migrating Auth Users Between Supabase Projects](https://supabase.com/kb/troubleshooting/migrating-auth-users-between-projects). These explain the distinction between managed schema definitions and the Auth/Storage data included in the CLI data dump, and the signing-key conditions for preserving sessions. The preflight now checks for all currently required exporters and uploaders before any production database or Storage read.

The current workflow also creates separate Storage policy and custom Auth trigger snapshots. These complement the Auth account and Storage metadata records in `data.sql`; they do not replace the Storage object-byte archive or independent restore. Component tests do not prove project-level recovery, credential continuity, or full passenger/driver application behavior.

**Additional component audit — 26 December 2026:** the separately maintained `feature/encrypted-production-backups` branch is not a safe source for a wholesale merge. Its Storage exporter/verifier and Dropbox uploader were reviewed individually. The Dropbox helper deliberately rejects encrypted files larger than 140 MiB and has no chunked-upload path; large archives therefore remain unsupported. Its Auth-trigger baseline helper also contained malformed source text in the inspected branch version. These findings reinforce the requirement to port and test components individually.

The current working branch's own `scripts/prepare_auth_trigger_baseline.py` had the same malformed newline escape in its `capture()` function. This was corrected in commit `5804c6a36b88121a9be2254cc01db26014fe44cb`. Two isolated tests and a branch-scoped compile/test workflow were then added in commits `81d7a10174ea0f4b55b986468aa9198915d38b17` and `7510270aff7db04f70f5c472f7a0d12fdaf990a6`. GitHub Actions run **51951811136** completed successfully: Python compilation and both isolated tests passed. This validates syntax and deterministic SQL generation/inventory rejection only; it does not validate a live database capture, Auth account export, or restore.

An earlier version of `scripts/verify_supabase_cli_backup.py` checked only application tables and incorrectly rejected Auth/Storage data. After reviewing Supabase's current official CLI backup documentation, the verifier was corrected: it now requires application tables, Auth account records (`auth.users`, `auth.identities`, `auth.mfa_factors`, `auth.sessions`, `auth.refresh_tokens`) and Storage metadata (`storage.buckets`, `storage.objects`) in `data.sql`, while still rejecting managed Auth/Storage schema DDL in `schema.sql` and the specifically excluded vector/analytics Storage tables. The corresponding synthetic fixtures now cover missing Auth records and excluded vector data. The corrected verifier and expanded tests passed GitHub Actions runs **51953113359** and **51953165587**; the latter reran the final verifier source and all checks successfully. The run compiled all helpers, parsed the encrypted-backup workflow YAML, and passed 21 synthetic tests: 2 Auth-trigger, 6 application/Auth/Storage-dump, 5 Storage archive verifier, 4 Storage exporter, and 4 Dropbox uploader tests. This validates the updated CLI data contract against synthetic fixtures, not a real Supabase export or restore.

The Storage archive verifier in `scripts/verify_storage_backup.py` checks manifest paths, byte counts and SHA-256 hashes without extracting files. Its five synthetic tests cover valid archives, hash mismatch, missing manifest, duplicate members and path traversal. The first run exposed test-fixture path errors; the fixture was corrected before successful run 51952361413.

A read-only exporter has been added at `scripts/backup_supabase_storage.py`. The first combined run (51952555502) caught a malformed manifest newline; that was corrected. The HTTP response lifecycle was also fixed so response bodies remain open during streaming reads, with a regression test. GitHub Actions run **51952643393** passed the exporter tests, and run **51952699529** passed the expanded validation including YAML parsing of the encrypted-backup workflow. The exporter is validated against synthetic API fixtures only; no live Storage export or independent restore has been performed. The Dropbox uploader is also validated against synthetic responses only; no real Dropbox upload has been performed. GitHub Actions run **51952920111** compiled the helper set, parsed the encrypted-backup workflow YAML, and passed all 20 synthetic tests (2 Auth-trigger, 5 application dump, 5 Storage archive verifier, 4 Storage exporter, and 4 Dropbox uploader tests). This validates code contracts only, not real Supabase or Dropbox connectivity.

A chunked Dropbox uploader was added at `scripts/upload_encrypted_backup_to_dropbox.py`. It accepts only `.gpg` files, streams them in bounded chunks through Dropbox upload sessions, and checks the final returned path and byte size. The first test run exposed a header-casing issue in the synthetic test harness; the test was corrected. GitHub Actions run **51952920111** passed the four Dropbox uploader tests. No Dropbox token was used and no file was uploaded.


**Required next engineering work:** use the existing schema-replay harness to verify the hardened Storage baseline against a disposable local Supabase stack; build a separate restore-validation workflow that consumes encrypted synthetic archives and proves database, Auth, Storage metadata, policies, triggers and object-byte recovery end to end; then document manual project settings, keys, extensions, Edge Functions, Realtime publications and provider configuration. Do not enable live export until every required component has a successful isolated restore and the complete evidence is reviewed.

---

## Critical restore-compatibility blocker — do not run

The current workflow uses Supabase CLI `supabase db dump` for roles, schema, and data; it does **not** use raw `pg_dump` custom format. This is the correct direction for excluding Supabase-managed internals, but the resulting application dump alone is not a complete TIMOVO backup and is not approved for production export.

The Supabase CLI filters managed Auth and Storage schema definitions from the schema export, but its data-only export includes data from those schemas. Current Supabase documentation explicitly confirms that `data.sql` includes `auth.users`, password hashes, MFA factor secrets, active refresh tokens, and Storage metadata. Therefore TIMOVO should verify these records in the actual generated data dump rather than exporting them through an ad hoc API or unsupported helper. This still does not recreate managed schema definitions, custom policies/triggers, Auth provider settings, signing keys, Storage object bytes, or other project configuration.

Application schema/data and Storage object bytes must be handled separately. TIMOVO needs an explicitly supported Auth recovery strategy that preserves existing account identity and password continuity. Do not query password hashes through ad hoc SQL or use an undocumented Auth import path. Supabase's Auth migration guidance supports SQL export/import of the Auth schema data, but the exact target-version restore must be validated before production use.

For custom objects inside managed schemas, current Supabase CLI documentation says the pg-delta `supabase db pull` flow can capture triggers on managed tables whose trigger functions live outside managed schemas, plus RLS policies on `storage.objects`, `storage.buckets`, and related managed tables. This should be used as a schema-diff/migration capture mechanism—not confused with a complete managed-schema data backup. Pin and verify the CLI version and engine before relying on this behavior.

**Production catalog inspection (read-only, Dec 17, 2026):**
- TIMOVO has three custom triggers on `auth.users`: `on_auth_user_created` → `public.handle_new_user()` (creates the profile), `timovo_create_communication_preferences`, and `timovo_record_signup_consent`.
- These trigger functions live in `public`, so their function definitions are part of the application schema export, but the trigger attachments on managed `auth.users` must be separately captured and recreated.
- TIMOVO has 14 custom RLS policies on `storage.objects`, covering profile photos, driver/vehicle documents, and trip voice notes. The standard schema dump does not preserve these managed-schema customizations automatically.
- The production Storage inventory previously checked contains 4 buckets and 11 profile-photo objects; the remaining private buckets were empty at that check. Inventory must be refreshed before a real backup.

Supabase documents a separate schema-diff/export procedure for custom policies and triggers on managed `auth`/`storage` tables. TIMOVO must capture only its own custom objects—not copy Supabase's internal managed triggers/functions wholesale. The database data export should include Auth records and Storage metadata; the object bytes and bucket configuration still need separate verification/recovery. Raw `pg_dump` must not be substituted for the CLI-filtered commands.

The separate “Restore to a new project” beta is another database cloning option, but it has not been approved as TIMOVO's recovery method. Regardless of method, Auth provider settings/API keys, Storage object bytes/settings, Edge Functions, Realtime settings, and other project configuration require separate recovery steps.

**Correct conclusion:** the current Supabase CLI data-only export is the supported path for TIMOVO's Auth account records and Storage metadata. The schema export still omits managed Auth/Storage schema definitions, and the custom trigger/policy snapshots must be restored separately. The separate-branch verifier inspected during this audit incorrectly expected Auth data to be absent from the normal CLI data dump; do not port or rely on that verifier. TIMOVO's current verifier now requires the Auth and Storage metadata table entries in `data.sql`. A compatible independent restore must confirm account IDs, password sign-in, identities, MFA factors, sessions, refresh tokens and custom triggers. Session continuity depends on signing-key compatibility; otherwise fresh sign-in may be required. Storage object bytes, provider settings, project secrets and other project configuration each need separate validated recovery steps.

**Fail-closed control:** the GitHub Actions job requires the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true` in addition to the manual confirmation checkbox. Leave this variable unset. Before changing the workflow from raw `pg_dump` to the documented CLI flow or approving a live export, validate all of the following on a disposable target:

1. Keep the documented Supabase CLI role/schema/data export for application database objects; verify the exact output against TIMOVO's schema and migrations. Do not expect this dump to contain managed Auth or Storage records.
2. Validate the dedicated data-only `auth` schema dump against an isolated project with a compatible Auth schema version. Confirm users, identities, password sign-in, MFA factors, and sessions; verify signing-key/session behavior. Never print sensitive row contents or query password hashes ad hoc.
3. Use a pinned Supabase CLI version with the documented pg-delta `supabase db pull` workflow to capture TIMOVO's custom managed-schema triggers and Storage policies. Review the generated migration carefully against the production catalog before using it in an isolated restore.
4. Restore the SQL files into a genuinely isolated target and verify schema, RLS, functions, triggers, grants, Auth records, and application data.
5. Restore Storage object bytes and verify object counts and SHA-256 hashes; verify bucket metadata and settings separately.
6. Recreate and verify project settings, Auth providers, secrets, Edge Functions, Realtime publications, and other configuration not included in the logical dump.
7. Run end-to-end passenger/driver sign-in, profile access, booking history, and file-access checks.

No production export or restore is approved by this runbook. Keep the workflow fail-closed until the supported Supabase CLI export and Storage transfer are exercised against real services in a controlled test, and the complete independent restore passes.

## Safety model

- The workflow is manual only. It never runs on pushes, pull requests, or a schedule.
- Starting a run requires an explicit confirmation checkbox for exporting live production records and files.
- PostgreSQL and all Supabase Storage object bytes are encrypted with GnuPG AES-256 before leaving the ephemeral GitHub runner.
- The TIMOVO repository is public. Never commit production exports, decrypted archives, passphrases, service-role keys, or Dropbox tokens. This workflow does not create GitHub artifacts; it sends only encrypted archives directly to the existing Dropbox backup folders.
- If the approval variable and manual confirmation were enabled, the workflow would read production data and upload encrypted archives to Dropbox without modifying Supabase. All called helper scripts now exist and pass synthetic component tests, but no real production export, Dropbox upload, or independent restore has been proven. Keep the approval variable unset.
- The current Dropbox helper uses bounded chunked upload sessions and is designed for archives larger than the single-upload limit; real Dropbox connectivity and recovery have not been tested. The 140 MiB limit applied only to the old uploader on the divergent feature branch.

## Required GitHub Actions secrets

Add these under repository Settings → Secrets and variables → Actions. Never put their values in source code, issues, pull requests, or chat.

| Secret | Value |
|---|---|
| TIMOVO_BACKUP_DB_URL | Supabase direct PostgreSQL connection URI with SSL required |
| TIMOVO_SUPABASE_URL | Supabase project URL, for example https://PROJECT_REF.supabase.co |
| TIMOVO_SUPABASE_SERVICE_ROLE_KEY | Supabase service-role key; treat as a root credential |
| TIMOVO_BACKUP_PASSPHRASE | Unique randomly generated passphrase of at least 32 characters |
| TIMOVO_DROPBOX_ACCESS_TOKEN | Dropbox OAuth access token with files.content.write scope and access to the TIMOVO backup folder |

Use a dedicated Dropbox app/token with the minimum available scope. Keep the encryption passphrase separately from Dropbox and GitHub. Losing the passphrase makes the archives unrecoverable. Rotate any token if it is exposed.

## Run

1. Add all five secrets.
2. This workflow is currently on the working branch, not the repository default branch. Do not merge it or enable its approval variable until a complete independent restore has passed and the release gates are reviewed.
3. Only after the independent restore and release gates pass, merge the validated workflow to the default branch and make it available for controlled manual execution.
4. Select “Run workflow” and tick confirm_live_backup only when ready to export live production data.
5. A successful run uploads encrypted roles, schema and data SQL files (including Auth account data and Storage metadata), the Storage object-byte archive, Storage policy snapshot and Auth trigger snapshot to their designated Dropbox folders.
6. Check the workflow result and Dropbox file metadata. A green run confirms encrypted files were uploaded and byte sizes matched. It does not prove a complete project restore.

## Backup contents and evidence status

- Application roles/schema/data: the Supabase CLI exports roles, application schema, and data. The data-only export also includes managed Auth account data and Storage metadata. The verifier checks selected required tables; it does not prove every TIMOVO table, extension, grant, policy or function is recoverable.
- Auth account records: included in data.sql, including users, identities, password hashes, MFA factor secrets and active refresh-token/session data as documented by Supabase. The custom Auth trigger attachments are captured separately. Restore compatibility and password/MFA sign-in are not yet proven.
- Storage metadata: storage.buckets and storage.objects metadata are included in data.sql; bucket settings and Storage RLS policies are also captured by the separate baseline helper.
- Storage object bytes: exported by scripts/backup_supabase_storage.py, packed with a manifest and verified by scripts/verify_storage_backup.py for object paths, byte counts and SHA-256 hashes. The exporter has passed synthetic API fixtures only.
- Dropbox transfer: scripts/upload_encrypted_backup_to_dropbox.py uploads only .gpg files through chunked upload sessions and verifies the returned path and byte size. It has passed synthetic API tests only.
- Custom Auth trigger attachments: the baseline helper captures only the three known TIMOVO trigger attachments; their functions are restored from the application schema dump.

The current workflow contains these steps and all helper files are present. It remains gated because synthetic tests do not prove real Supabase export, real Dropbox upload, or complete independent recovery.

## Read-only component validation

The Storage baseline generator was hardened after an initial test run caught an assertion that assumed the transaction statement was the first line (the generated SQL intentionally begins with a safety comment). The test was corrected to assert the transaction after the comment. GitHub Actions run **51953752553** passed all 27 synthetic tests, including six new Storage baseline cases for idempotent policy recreation, identifier/literal quoting, duplicate inventory, unexpected policy tables and invalid policy roles/commands. The Storage baseline now drops each captured custom policy before recreating it, and upserts bucket settings inside a transaction. This prevents duplicate-policy failures on replay; it does not prove the SQL against a hosted restore target. A separate disposable-local-Supabase integration workflow (`.github/workflows/storage-baseline-replay.yml`) applies a synthetic bucket/policy baseline twice against local Supabase. GitHub Actions run **51955097594** passed: bucket metadata and the custom policy replayed twice without duplicates, and the test confirmed transactional, idempotent behavior. The same run also passed the managed-catalog restore check described below.

A separate managed-catalog restore test was added in `scripts/test_managed_catalog_restore.py`. It creates synthetic custom objects, archives the relevant `public`, `auth`, and `storage` schemas, restores into a newly created separate local database, and compares the custom Auth trigger attachment, its function definition, and the Storage object policy. GitHub Actions run **51955061213** passed with explicit log evidence: “custom auth.users trigger attachment, trigger function definition, and storage.objects policy restored exactly into a separate local database.” The catalog test also passed in run **51955097594**. These tests use synthetic fixtures and a disposable local Supabase stack; they do not prove a hosted independent project restore or production snapshot compatibility.

The corrected Storage-service restore test completed successfully in full-schema replay run **51955935252**. The run passed the Auth/Storage integration step and the overall workflow. Logs confirm synthetic private objects were archived and restored into a separate private Storage bucket, downloaded byte-for-byte, and verified by SHA-256/size; a different authenticated user was denied; synthetic logical database/Auth/Storage metadata restored into a separate local database with the tested counts and records matching; and synthetic fixtures were cleaned up. The run also passed local GoTrue sign-in/session revocation, profile persistence, booking/fare/chat/location privacy, parcel PIN lockout, admin AAL2 and compliance-evidence access checks. This remains a synthetic local recovery rehearsal, not a complete production disaster-recovery certification.

A further hardening change verifies the unrelated user's GoTrue session is valid before testing denial against the restored private objects. Full-schema replay run **51956025292** completed successfully and confirmed this stricter check: `a valid different GoTrue-authenticated user was denied access to the restored private objects`. The full workflow also completed successfully, including cleanup. This confirms the synthetic local Storage-service restore and access-isolation test, while leaving hosted-project restore, provider configuration/key continuity, production Storage object recovery and operational disaster-recovery rehearsal outstanding.

The first execution of that expanded test (run **51955628483**) reached the new restore assertions and confirmed that synthetic private objects were restored and hash-verified, and that a different authenticated user was denied access. The run nevertheless **failed** because its cleanup used an unsupported Storage HTTP method. Cleanup was corrected to remove the restored objects with the Storage object-removal endpoint before deleting the temporary bucket. The corrected code is covered by run **51955935252**, which is in progress; no pass is claimed until it completes.

The local Auth/Storage integration test was extended to exercise a Storage-service restore rather than only archive extraction. It now creates a separate private bucket in the disposable local Supabase Storage service, uploads the recovered synthetic objects, downloads them again, checks byte-for-byte equality and SHA-256/size, and verifies that a different authenticated user is denied access. The temporary objects and bucket are removed in a cleanup step. The change is covered by the existing full-schema replay workflow; run **51955628483** is in progress and must not be counted as passed until the local Auth/Storage test step completes successfully. This still uses synthetic objects and a local disposable Storage service, not TIMOVO's production bucket data or a separate hosted recovery project.

The earlier full-schema replay run **51954018730** also completed successfully after the captured Storage baseline was applied twice. Together with the 27 synthetic helper tests (**51953752553**), the latest disposable checks strengthen confidence in replay mechanics, but the recovery gate remains open. In particular, the existing logical database round-trip verifies Auth records and token/session row counts but explicitly does not prove GoTrue password sign-in against the restored database, encryption-root-key continuity, or real Storage service object restoration. Existing GoTrue sign-in tests run against the source disposable stack, not the restored target.

The working branch now has synthetic coverage for:
- Supabase CLI roles/schema/data verification, including required application, Auth and Storage metadata table entries.
- Storage archive integrity checks for paths, object counts, sizes and SHA-256 hashes.
- Storage API export using nested folders, streaming reads and safe paths.
- Chunked Dropbox upload-session ordering, offsets, encrypted-file-only input and response metadata.
- Auth trigger baseline generation and encrypted-backup workflow YAML syntax.

GitHub Actions run 51953165587 compiled the helpers, parsed the encrypted-backup workflow YAML and passed all 21 synthetic tests (2 Auth-trigger, 6 CLI dump, 5 Storage archive verifier, 4 Storage exporter and 4 Dropbox uploader tests). These tests use fabricated fixtures only and no production credentials.

They do not prove a real Supabase CLI export, live Storage API pagination over TIMOVO's buckets, a real Dropbox upload, or a complete independent restore. Auth provider configuration, signing keys, custom Auth/Storage triggers and policies, project secrets, Edge Functions, Realtime configuration and application behavior must still be verified on an isolated target.

## Restore gate

This is an export and transfer foundation, not a certified disaster-recovery system yet. A restore test to a separate, clean Supabase project is still required. Never test restoration over the live TIMOVO project.

Decrypt the .gpg files on a trusted computer using GnuPG and the separately stored passphrase. Do not upload decrypted files to GitHub, public links, or shared folders. Restore only into an isolated clean project after the restore procedure has been reviewed and validated.

The backup requirement remains incomplete until the isolated database restore succeeds and the restored Storage object counts and SHA-256 hashes match the encrypted manifest.

## Independent recovery acceptance record

Use a dedicated disposable Supabase project with synthetic accounts and files first. Record the target project reference in a private operational record, not in this public repository. Confirm the target is not TIMOVO production before every restore command. Do not enable the production backup pipeline for this exercise.

| Evidence | Pass criterion |
|---|---|
| Target isolation | Independent project; synthetic fixtures only for the first drill; no production endpoint or credential used as destination. |
| Version compatibility | Record CLI, PostgreSQL, GoTrue and Storage versions; incompatible versions are a stop condition. |
| Application restore | Apply reviewed schema, grants, policies and synthetic application rows; verify passenger and driver booking ownership. |
| Managed customizations | Verify all three TIMOVO Auth trigger attachments and expected Storage policies on the target; do not replace managed internal objects. |
| Authentication | Synthetic passenger and driver can sign in with their test credentials; verify identities and MFA enrollment/sign-in behavior where supported. Never log credentials or token values. |
| Session behavior | Test restored sessions only when compatible signing and encryption configuration has been explicitly established. Otherwise document forced reauthentication and test fresh sign-in. |
| Storage | Restore synthetic object bytes and bucket configuration; compare count, size and SHA-256; verify authorized access and cross-user denial. |
| Project configuration | Record separate recovery procedures for Auth providers, secrets, Edge Functions and Realtime. Do not assume SQL restores them. |
| Failure drill | Document a failed restore and clean restart procedure; never retry against production. |
| Sign-off | Record operator, date, target versions, pass/fail evidence, unresolved blockers and follow-up issue links. |

A pass requires evidence for every applicable row. Mark untested or incompatible controls as blockers, not successes. Store screenshots, manifests and logs containing operational identifiers in a private evidence store with restricted access. This checklist is not a substitute for the documented supported export/restore method or an actual independent restore.

**Recovery harness cleanup and pagination regression — 26 December 2026:** the Storage byte-recovery rehearsal now records each intended object key before issuing its upload request. This ensures the disposable test bucket cleanup still attempts removal if Storage commits an upload but the client loses the response. The change is covered by the feature-branch full-schema replay workflow; result pending at time of this note. Separately, the production Storage archive exporter has a synthetic 101-object/two-page pagination test; backup code validation run **51961521783** and component validation run **51961521788** both passed. No hosted project was read and no Dropbox upload was made.

**Hosted schema-read permission gate:**  the full-schema replay workflow previously allowed a push to start a read-only hosted schema/Storage-policy snapshot whenever the source secret existed. That could initiate a production read without a fresh user confirmation. The workflow now requires a manually dispatched run with the explicit boolean `confirm_read_only_schema_snapshot=true`; its default is false, and ordinary pushes cannot start the hosted snapshot. The already-running earlier run **51961648581** began before this guard was committed; it only has read-only schema/Storage-policy snapshot steps before disposable local validation, and is being tracked separately. This guard does not authorize or enable the encrypted production data backup.

**Disposable recovery-harness cleanup hardening — 26 December 2026:** the synthetic Auth/Storage recovery rehearsal now attempts removal of the temporary private bucket even if object-prefix cleanup fails, and records each intended restored key before upload so an upload whose response is lost is still included in cleanup. The backup validation workflow now compiles this recovery harness as part of CI. Run **51961928580** passed Python compilation (including the recovery harness), all isolated backup unit tests, and workflow YAML validation. This validates syntax and the separate backup unit tests; it does not by itself execute the live local Supabase Auth/Storage rehearsal.

**Independent synthetic full-database restore rehearsal — 26 December 2026:** GitHub Actions run **51961648581** completed successfully. Against a schema-only hosted TIMOVO snapshot restored into a disposable local Supabase stack, the recovery harness created synthetic Auth users, profiles, bookings, MFA factors, sessions, refresh tokens, and private Storage metadata; produced a logical PostgreSQL backup; restored it into a separate empty local database; and compared the synthetic Auth/application/Storage metadata rows. The same run passed local GoTrue Auth/TOTP and private Storage access tests, including synthetic Storage object-byte archive/restore and cross-user denial. This is an end-to-end synthetic local restore rehearsal, not a production data backup or restore. It does **not** prove GoTrue sign-in against the restored database, Auth encryption-root-key continuity, production signing-key continuity, or hosted project configuration recovery.

**Recovery workflow permission hardening — 26 December 2026:** .github/workflows/full-schema-replay.yml is now manual-only; push and pull-request triggers were removed. Its dispatch input confirm_read_only_schema_snapshot remains explicitly required and defaults to false, and the job runs only for a manually dispatched run with that input set to true. tests/test_recovery_workflow_guards.py asserts that the hosted schema snapshot workflow has no automatic push/PR trigger and that both the schema-read and encrypted-production-backup workflows retain separate opt-in gates. Backup code validation run **51962201015** passed compilation, all isolated backup tests (including the new workflow guard tests), and YAML parsing of all three recovery/backup workflows. No production data export, Dropbox upload, database write, or deployment was performed.
