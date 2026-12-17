# TIMOVO encrypted production backups

## Critical restore-compatibility blocker — do not run

The current database export step uses raw `pg_dump` custom format. Supabase's current documentation warns that raw dumps include Supabase-managed internal schemas and can fail during restoration because of managed ownership and permissions. The read-only `pg_restore --list` check proves only that the archive is readable; it does not prove that it is safe or restorable on another Supabase project.

The documented Supabase CLI dump filters managed schemas, but its standard behavior also excludes managed `auth` and `storage` schemas. Therefore, a CLI-only dump is not by itself a complete TIMOVO recovery: account records and Storage bucket metadata/object bytes need a separately validated recovery path.

**Fail-closed control:** the GitHub Actions job now requires the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true` in addition to the manual confirmation checkbox. Leave this variable unset. Do not add it until all of the following are demonstrated on a disposable target:

1. The application database schema, rows, RLS policies, functions, triggers, and grants restore correctly.
2. Auth user records and related identity data can be recovered without copying unsafe Supabase-managed internals or losing account access.
3. Storage bucket definitions, policies, object bytes, and object metadata are restored and verified.
4. Required project settings, Auth providers, secrets, Edge Functions, and Realtime configuration are separately inventoried and reproducible.
5. Passenger/driver sign-in, profile access, booking history, and file access pass end-to-end checks.

No production export or restore is approved by this runbook. Do not run raw `pg_dump` against the production project as a recovery backup until the managed-schema issue is resolved.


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

- The database archive is PostgreSQL custom format, exported with pg_dump.
- The Storage archive includes all bucket object bytes and a manifest with bucket IDs, object paths, byte sizes, and SHA-256 hashes.
- The manifest and all user data are inside the encrypted archive.
- The Storage exporter avoids printing object names or API response bodies in workflow logs.


## Read-only archive validation

Before encryption, the workflow now runs two local checks on the runner:

- `scripts/verify_database_backup.py` checks the PostgreSQL custom-format header and asks `pg_restore --list` to parse the archive. It counts restorable entries and never connects to a database or executes a restore.
- `scripts/verify_storage_backup.py` compares every archived Storage object against its manifest path, byte count, and SHA-256 digest.

These checks detect damaged or incomplete archive files before upload. They do not prove that PostgreSQL extensions, roles, Auth configuration, secrets, edge functions, or application behavior can be reconstructed. A clean isolated restore remains mandatory before declaring disaster recovery complete.

## Restore gate

This is an export and transfer foundation, not a certified disaster-recovery system yet. A restore test to a separate, clean Supabase project is still required. Never test restoration over the live TIMOVO project.

Decrypt the .gpg files on a trusted computer using GnuPG and the separately stored passphrase. Do not upload decrypted files to GitHub, public links, or shared folders. Restore only into an isolated clean project after the restore procedure has been reviewed and validated.

The backup requirement remains incomplete until the isolated database restore succeeds and the restored Storage object counts and SHA-256 hashes match the encrypted manifest.
