# TIMOVO encrypted production backups

> **Status: NOT OPERATIONAL — DO NOT DISPATCH OR APPROVE A PRODUCTION BACKUP.**

This document describes the verified state of the repository and the requirements for a future recovery system. It is not an instruction to run the current workflow.

## Verified implementation state

The workflow at `.github/workflows/encrypted-production-backup.yml` is manual-only and has two fail-closed conditions: the operator must tick `confirm_live_backup`, and repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED` must equal `true`. Keep that variable unset.

The workflow currently:
- Calls Supabase CLI `supabase db dump --remote="$DB_URL"` for role, schema, and application data exports.
- Calls `verify_supabase_cli_backup.py`, now implemented as a structural checker for non-empty roles/schema/data SQL files, expected SQL statement types, UTF-8 readability, and obvious connection-string/secret assignments. It does not prove completeness or restoreability.
- `backup_supabase_storage.py` now exports current bucket settings and current object bytes through the Storage API into a versioned manifest archive. `verify_storage_backup.py` validates archive paths, manifest structure, object sizes, and SHA-256 hashes without extracting untrusted paths. Both have offline unit tests using mocked API responses and synthetic archives. The exporter does not preserve historical object versions or prove a complete restore.
- `upload_encrypted_backup_to_dropbox.py` now supports small uploads and Dropbox upload sessions for large `.gpg` archives, validates safe TIMOVO backup paths, and checks Dropbox's returned path, size, and content hash. Its offline tests use mocked API responses; no live Dropbox upload has been performed.
- Captures custom Storage policy definitions and custom `auth.users` trigger attachments using the two existing baseline scripts. The Storage exporter separately captures current bucket settings and object bytes; the baseline scripts do not export Auth accounts.
- The workflow now has all referenced backup helper files, including Storage export/verification and encrypted Dropbox upload. It still cannot complete its required account-recovery scope because no Auth account-data archive is produced. No production backup or live Dropbox upload has been executed.

The file `scripts/backup_supabase_auth_data.py` exists as an unintegrated prototype that invokes a data-only `pg_dump` of the `auth` schema. It is not called by the workflow, has no committed offline tests, and has not been validated against a compatible isolated Supabase restore. Therefore no Auth account-data archive is currently produced by the workflow. No production Storage archive has been created. The Dropbox uploader is implemented but has not been exercised against the connected Dropbox account. The workflow's static test is not an operational test and cannot establish backup or restore capability. The SQL verifier has five passing offline unit tests. The Storage archive verifier has four passing offline tests, the Storage exporter has mocked-API tests, and the Dropbox uploader has mocked-API tests. These tests do not prove source completeness, provider-scale reliability, or restoreability.

## Supabase export boundaries

The Supabase CLI `supabase db dump` command excludes managed schemas including `auth` and `storage`. It must not be represented as an export of Auth users, password hashes, identities, MFA factors, sessions, Storage metadata, or Storage objects. The CLI also requires explicit modes for data-only and role-only output; the workflow uses these for the application database exports.

Supabase's current Auth migration guidance says the Auth schema, including users and hashed passwords, can be migrated using a full dashboard `.backup` or SQL export/import via `pg_dump` and `psql`. That guidance does not mean TIMOVO's current workflow performs such an export. The branch contains an unintegrated prototype, `scripts/backup_supabase_auth_data.py`, that invokes `pg_dump --data-only --schema=auth`; it has no committed offline tests, is not called by the workflow, and has not been validated by an isolated restore. Do not rely on it as operational Auth recovery, and do not improvise by querying password hashes or relying on undocumented import paths.

Auth continuity requires separate validation:
- Restore into a disposable Supabase project with a compatible Auth schema version.
- Verify user and identity IDs, password sign-in, MFA factors and encrypted MFA values, and session behavior.
- Determine signing-key compatibility. If the signing key changes, existing access tokens become invalid and users must sign in again. Asymmetric private signing keys cannot be exported and reused.
- Preserve the required Auth database encryption/decryption key configuration for encrypted Auth fields. Do not assume an Auth schema restore alone is sufficient.

The two existing scripts have narrow responsibilities:
- `prepare_auth_trigger_baseline.py` checks and emits TIMOVO's three custom trigger attachments on `auth.users`. It does not export Auth accounts.
- `prepare_storage_schema_baseline.py` snapshots bucket configuration and Storage RLS policy definitions. It does not export Storage object metadata or bytes.

## Storage recovery requirements

A complete Storage recovery path must separately capture and validate:
- Bucket identifiers and settings, including visibility, size limits, and allowed MIME types.
- Storage object metadata needed by the application and authorization model.
- Every object byte, with a manifest containing stable object identity/path, size, and SHA-256 digest.
- Private bucket access and RLS behavior after restore.
- Any versioning or other Storage features actually enabled on the source project.

The restore must recreate buckets safely, restore objects, and verify counts and hashes. Do not claim full fidelity for object IDs, owners, timestamps, custom metadata, or version history until those fields are explicitly captured and proven to restore.

## Required components before a backup can be considered operational

1. A verified application database export using the pinned Supabase CLI. The initial structural verifier exists and has five passing unit tests; stronger source-vs-export completeness checks and isolated restore proof are still required.
2. A documented and tested Auth account export/import method supported by Supabase for the source and target versions. It must preserve account identifiers and prove password sign-in and MFA behavior in isolation.
3. A Storage exporter and archive verifier now exist for current objects, bucket settings, and SHA-256 checks. Historical object versions, exact metadata restoration, and isolated restore proof remain open.
4. The encrypted Dropbox uploader is implemented with path checks, upload sessions, and returned content-hash verification. A real account upload and a complete recovery download/restore test remain outstanding.
5. Encryption/decryption tests for every archive, with the passphrase kept separate from the backup storage and never printed or committed.
6. A complete restore rehearsal into a genuinely isolated Supabase project, followed by passenger, driver, admin, booking, profile, and private-file access smoke tests.
7. A documented recovery procedure for project settings not included in database exports: Auth providers and redirects, API/signing keys, Edge Functions and secrets, Realtime, cron, extensions, encryption root keys, and other project-level configuration.

## Safety controls

- Do not add production secrets, exports, passphrases, or decrypted data to the public repository, issues, pull requests, or chat.
- Do not enable `TIMOVO_BACKUP_PIPELINE_APPROVED`.
- Do not dispatch the production workflow.
- Do not test restoration over the live TIMOVO project.
- Do not create paid staging infrastructure without explicit authorization.
- A green static contract test proves only that selected source-code safety patterns remain present. It does not prove export, encryption, upload, or restoration.
- Do not claim disaster recovery is ready until the complete isolated restore and application smoke tests pass.

## Authoritative references

- [Supabase: Migrating Auth Users Between Supabase Projects](https://supabase.com/kb/troubleshooting/migrating-auth-users-between-projects)
- [Supabase CLI: db dump](https://supabase.com/docs/reference/cli/supabase-db-dump)
- [Supabase: Backup and Restore using the CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

**Current decision:** retain the fail-closed workflow, keep production approval unset, and implement/test the missing components on an isolated branch. No production backup or restore is authorized by this runbook.
