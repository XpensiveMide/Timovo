# TIMOVO encrypted production backups

## Critical restore-compatibility blocker — do not run

The current workflow uses the Supabase CLI `supabase db dump` for filtered application role/schema/data exports; it does not invoke raw `pg_dump` custom format directly. The CLI export still excludes Supabase-managed Auth and Storage data, so the workflow remains **not approved for production export** until a supported Auth recovery path and complete isolated restore are proven.

The official Supabase CLI `supabase db dump` command runs `pg_dump` with additional flags that exclude Supabase-managed schemas, explicitly including `auth` and `storage`. Its `--data-only` and `--role-only` modes do not override that managed-schema exclusion. Therefore this CLI logical dump must **not** be treated as proof that `auth.users`, password hashes, MFA factors, refresh tokens, or Storage metadata are backed up. Supabase's separate platform “Restore to a new project” feature may preserve Auth records under its eligibility conditions, but it is not the same as the CLI dump and is not currently an approved TIMOVO recovery path.

Application schema/data and Storage object bytes must be handled separately. TIMOVO needs an explicitly supported Auth recovery strategy that preserves existing account identity and password continuity. Do not query password hashes through ad hoc SQL or use an undocumented Auth import path. Supabase's Auth migration guidance supports SQL export/import of the Auth schema data, but the exact target-version restore must be validated before production use.

For custom objects inside managed schemas, current Supabase CLI documentation says the pg-delta `supabase db pull` flow can capture triggers on managed tables whose trigger functions live outside managed schemas, plus RLS policies on `storage.objects`, `storage.buckets`, and related managed tables. This should be used as a schema-diff/migration capture mechanism—not confused with a complete managed-schema data backup. Pin and verify the CLI version and engine before relying on this behavior.

**Production catalog inspection (read-only, Dec 17, 2026):**
- TIMOVO has three custom triggers on `auth.users`: `on_auth_user_created` → `public.handle_new_user()` (creates the profile), `timovo_create_communication_preferences`, and `timovo_record_signup_consent`.
- These trigger functions live in `public`, so their function definitions are part of the application schema export, but the trigger attachments on managed `auth.users` must be separately captured and recreated.
- TIMOVO has 14 custom RLS policies on `storage.objects`, covering profile photos, driver/vehicle documents, and trip voice notes. The standard schema dump does not preserve these managed-schema customizations automatically.
- The production Storage inventory previously checked contains 4 buckets and 11 profile-photo objects; the remaining private buckets were empty at that check. Inventory must be refreshed before a real backup.

Supabase documents a separate schema-diff/export procedure for custom policies and triggers on managed `auth`/`storage` tables. TIMOVO must capture only its own custom objects—not copy Supabase's internal managed triggers/functions wholesale. The database data export should include Auth records and Storage metadata; the object bytes and bucket configuration still need separate verification/recovery. Raw `pg_dump` must not be substituted for the CLI-filtered commands.

The separate Supabase “Restore to a new project” capability may be an alternative recovery route only if the project is eligible and the exact restoration behavior is verified. Do not assume it is included in the CLI logical export or that it preserves every Auth/session detail. Regardless of method, Auth provider settings/API keys, Storage object bytes/settings, Edge Functions, Realtime settings, and other project configuration require separate recovery steps.

**Correct conclusion:** the standard Supabase CLI application dump excludes managed Auth and Storage schema definitions. Supabase's Auth migration guidance separately confirms that Auth users and password hashes can be migrated using a full dashboard backup or SQL export/import through the CLI. The current repository workflow does **not** add a dedicated data-only dump of the `auth` schema and does not verify `auth.users` or `auth.identities`. A future implementation may evaluate a supported Auth export, but no Auth data export or restore is currently proven for TIMOVO. It must be validated in a disposable Supabase project with a compatible Auth schema version before any production export is approved. Existing sessions are preserved only if signing-key requirements are met; otherwise users must sign in again. The application database, custom managed-schema objects, Storage metadata, and Storage bytes each need separately validated restore steps.

**Fail-closed control:** the GitHub Actions job requires the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true` in addition to the manual confirmation checkbox. Leave this variable unset. The workflow already uses filtered Supabase CLI exports for application roles/schema/data. Before approving a live export, validate all of the following on a disposable target:

1. Replace raw `pg_dump` with the documented Supabase CLI role/schema/data export for application database objects; verify the exact output against TIMOVO's schema and migrations.
2. Validate the dedicated data-only `auth` schema dump against an isolated project with a compatible Auth schema version. Confirm users, identities, password sign-in, MFA factors, and sessions; verify signing-key/session behavior. Never print sensitive row contents or query password hashes ad hoc.
3. Use a pinned Supabase CLI version with the documented pg-delta `supabase db pull` workflow to capture TIMOVO's custom managed-schema triggers and Storage policies. Review the generated migration carefully against the production catalog before using it in an isolated restore.
4. Restore the SQL files into a genuinely isolated target and verify schema, RLS, functions, triggers, grants, Auth records, and application data.
5. Restore Storage object bytes and verify object counts and SHA-256 hashes; verify bucket metadata and settings separately.
6. Recreate and verify project settings, Auth providers, secrets, Edge Functions, Realtime publications, and other configuration not included in the logical dump.
7. Run end-to-end passenger/driver sign-in, profile access, booking history, and file-access checks.

No production export or restore is approved by this runbook. Keep the workflow fail-closed until the existing CLI application export is validated end-to-end, a supported Auth recovery path is proven, custom managed-schema objects are captured and restored, and the complete isolated restore passes.

## Safety model

- The workflow is manual only. It never runs on pushes, pull requests, or a schedule.
- Starting a run requires an explicit confirmation checkbox for exporting live production records and files.
- PostgreSQL and all Supabase Storage object bytes are encrypted with GnuPG AES-256 before leaving the ephemeral GitHub runner.
- The TIMOVO repository is public. Never commit production exports, decrypted archives, passphrases, service-role keys, or Dropbox tokens. This workflow does not create GitHub artifacts; it sends only encrypted archives directly to the existing Dropbox backup folders.
- The workflow reads production data and writes six encrypted archives to Dropbox: role, schema, application data, Storage object bytes, Storage policy baseline, and Auth trigger baseline. It does not modify Supabase.
- Uploads larger than 140 MiB fail safely rather than using an unverified chunked-upload flow.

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
2. This workflow is not available for manual dispatch until its workflow file is present on the repository default branch. Keep this PR draft and unmerged until code review and an isolated restore plan are approved.
3. After the PR is reviewed and merged to the default branch, open GitHub Actions and select “TIMOVO encrypted production backup (manual only)”.
4. Select “Run workflow” and tick confirm_live_backup only when ready to export live production data.
5. A future approved run may create encrypted archives in the documented folders. The Storage exporter, Storage archive verifier, CLI-export structural verifier, and Dropbox uploader are present. Offline tests exercise valid/tampered Storage archives and filtered SQL export acceptance/rejection; the Dropbox uploader is syntax-compiled but has not been tested against a live Dropbox upload. The workflow still does not create an Auth account-data archive, and no complete Auth/Storage restore has been proven; therefore it must not be approved or run against production.
6. Check the workflow result and Dropbox file metadata. A green run confirms encrypted files were uploaded and byte sizes matched. It does not prove a complete project restore.

## Archive contents

- The workflow requests Supabase CLI filtered SQL dumps and includes Storage export/verification and Dropbox transfer helpers, but its complete restore path is unverified. A separate Auth account-data archive is not created; the Auth trigger baseline is not an Auth users/identities/password/MFA/session backup. This remains a production blocker.
- There is currently no Auth account-data archive produced by this workflow. Do not assume that user identities, password sign-in continuity, MFA or sessions are backed up.
- The Storage archive includes all bucket object bytes and a manifest with bucket IDs, object paths, byte sizes, and SHA-256 hashes.
- The manifest and all user data are inside the encrypted archive.
- The Storage exporter avoids printing object names or API response bodies in workflow logs.


## Read-only archive validation

Before encryption, the workflow now runs three local checks on the runner:

- `scripts/verify_supabase_cli_backup.py` checks that the filtered role, schema, and application data exports are present and rejects unexpected `auth.users` or `storage.objects` rows. It does not verify Auth recovery.
- `scripts/verify_storage_backup.py` compares every archived Storage object against its manifest path, byte count, and SHA-256 digest.
- The workflow decrypts each encrypted SQL archive and compares it byte-for-byte with its plaintext source before deleting the plaintext. It decrypts the Storage archive and verifies the tar manifest can be read. These checks prove encryption round-trip and archive integrity, not a successful project restore.

These checks detect damaged or incomplete archive files before upload. They do not prove that PostgreSQL extensions, roles, Auth configuration, secrets, edge functions, or application behavior can be reconstructed. A clean isolated restore remains mandatory before declaring disaster recovery complete.

## Restore gate

This is an export and transfer foundation, not a certified disaster-recovery system yet. A restore test to a separate, clean Supabase project is still required. Never test restoration over the live TIMOVO project.

Decrypt the .gpg files on a trusted computer using GnuPG and the separately stored passphrase. Do not upload decrypted files to GitHub, public links, or shared folders. Restore only into an isolated clean project after the restore procedure has been reviewed and validated.

The backup requirement remains incomplete until the isolated database restore succeeds and the restored Storage object counts and SHA-256 hashes match the encrypted manifest.


## Backup implementation status — 18 December 2026

The encrypted-backup workflow is deliberately **not approved to run**. The current candidate branch contains the Supabase CLI dump verifier, Storage exporter/verifier, and Dropbox uploader helpers, but they do not provide a supported Auth account-data archive or a complete restore procedure. The remaining blocker is recovery completeness and restore evidence, not missing helper files.

- Keep repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED` unset.
- Do not run the workflow against production.
- Do not describe backups as complete or restorable.
- Implement and test a supported Auth recovery path, restore custom Storage policies/bucket settings and object bytes on an isolated target, and prove the complete recovery before approving any live export.
- Storage export and verification helpers now have offline tests for valid archives, tampered object bytes, filtered SQL exports, and rejection of unexpected Auth rows. These tests do not constitute a live backup or restore.
