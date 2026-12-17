# TIMOVO encrypted production backups

## Critical restore-compatibility blocker — do not run

The current workflow still uses raw `pg_dump` custom format. Supabase explicitly warns that raw `pg_dump` includes Supabase-managed internals and can cause permission errors during restore. This implementation is therefore **not approved for production export**.

The official Supabase CLI logical-backup flow uses separate role, schema, and data SQL dumps via `supabase db dump`. The schema dump excludes managed `auth` and `storage` schemas, but the documented data-only dump includes Auth data such as user password hashes, MFA factor secrets, and active refresh tokens. The current Supabase self-hosting restore guide explicitly confirms `auth.users` and related data are included. Storage object metadata is included in the database data dump; Storage object bytes must be transferred separately.

Important nuance: custom policies and triggers added to managed `auth`/`storage` tables are not automatically preserved by the standard schema dump. Supabase documents a separate schema-diff/export procedure for these customizations. TIMOVO must explicitly inventory and restore its custom Auth/Storage triggers and policies. The schema dump also excludes internal managed objects; raw `pg_dump` must not be substituted.

Supabase's separate “Restore to a new project” beta can clone the database and Auth data, but it is not required to preserve Auth users when using the documented CLI logical export. It is a separate platform feature and may have plan eligibility requirements. Regardless of method, Auth provider settings/API keys, Storage object bytes/settings, Edge Functions, Realtime settings, and other project configuration require separate recovery steps.

**Correct conclusion:** a Free-plan logical backup may preserve TIMOVO's existing Auth user records and password hashes, but this is not yet verified for this project's exact schema/version. The pipeline must use the official CLI method and prove Auth rows, custom Auth/Storage policies and triggers, Storage metadata, and application behavior in an isolated restore before approval.

**Fail-closed control:** the GitHub Actions job requires the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true` in addition to the manual confirmation checkbox. Leave this variable unset. Before changing the workflow from raw `pg_dump` to the documented CLI flow or approving a live export, validate all of the following on a disposable target:

1. Replace raw `pg_dump` with the documented Supabase CLI role/schema/data export for application database objects; verify the exact output against TIMOVO's schema and migrations.
2. Confirm the data-only export includes `auth.users`, `auth.identities`, MFA factor data, refresh-token/session data, and Storage metadata for this project's actual Supabase version; do not log sensitive values.
3. Separately export/recreate TIMOVO's custom policies and triggers on managed `auth` and `storage` tables, including any trigger that creates a profile after signup.
4. Restore the SQL files into a genuinely isolated target and verify schema, RLS, functions, triggers, grants, Auth records, and application data.
5. Restore Storage object bytes and verify object counts and SHA-256 hashes; verify bucket metadata and settings separately.
6. Recreate and verify project settings, Auth providers, secrets, Edge Functions, Realtime publications, and other configuration not included in the logical dump.
7. Run end-to-end passenger/driver sign-in, profile access, booking history, and file-access checks.

No production export or restore is approved by this runbook. Keep the workflow fail-closed until raw `pg_dump` is replaced by the documented Supabase CLI logical export, Auth/custom managed-schema recovery is proven, and the complete isolated restore passes.

## Safety model

- The workflow is manual only. It never runs on pushes, pull requests, or a schedule.
- Starting a run requires an explicit confirmation checkbox for exporting live production records and files.
- PostgreSQL and all Supabase Storage object bytes are encrypted with GnuPG AES-256 before leaving the ephemeral GitHub runner.
- The TIMOVO repository is public. Never commit production exports, decrypted archives, passphrases, service-role keys, or Dropbox tokens. This workflow does not create GitHub artifacts; it sends only encrypted archives directly to the existing Dropbox backup folders.
- The workflow reads production data and writes two encrypted files to Dropbox. It does not modify Supabase.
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
5. A successful run creates an encrypted database archive in 01-DATABASE and an encrypted Storage archive in 03-STORAGE-FILES.
6. Check the workflow result and Dropbox file metadata. A green run confirms encrypted files were uploaded and byte sizes matched. It does not prove a complete project restore.

## Archive contents

- The current implementation is PostgreSQL custom format from raw `pg_dump`; this is a known blocker and must be replaced before production use. The documented CLI method creates separate roles/schema/data SQL files; the schema dump excludes managed Auth/Storage definitions while the data dump includes Auth records and Storage metadata.
- The Storage archive includes all bucket object bytes and a manifest with bucket IDs, object paths, byte sizes, and SHA-256 hashes.
- The manifest and all user data are inside the encrypted archive.
- The Storage exporter avoids printing object names or API response bodies in workflow logs.


## Read-only archive validation

Before encryption, the workflow now runs two local checks on the runner:

- `scripts/verify_database_backup.py` currently checks the PostgreSQL custom-format header and asks `pg_restore --list` to parse the archive. This validator must be redesigned to validate the SQL dump bundle and required Auth/Storage data sections after the workflow switches to the Supabase CLI method.
- `scripts/verify_storage_backup.py` compares every archived Storage object against its manifest path, byte count, and SHA-256 digest.

These checks detect damaged or incomplete archive files before upload. They do not prove that PostgreSQL extensions, roles, Auth configuration, secrets, edge functions, or application behavior can be reconstructed. A clean isolated restore remains mandatory before declaring disaster recovery complete.

## Restore gate

This is an export and transfer foundation, not a certified disaster-recovery system yet. A restore test to a separate, clean Supabase project is still required. Never test restoration over the live TIMOVO project.

Decrypt the .gpg files on a trusted computer using GnuPG and the separately stored passphrase. Do not upload decrypted files to GitHub, public links, or shared folders. Restore only into an isolated clean project after the restore procedure has been reviewed and validated.

The backup requirement remains incomplete until the isolated database restore succeeds and the restored Storage object counts and SHA-256 hashes match the encrypted manifest.
