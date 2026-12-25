# TIMOVO encrypted production backups

> **Status: NOT OPERATIONAL — DO NOT DISPATCH OR APPROVE A PRODUCTION BACKUP.**

This document describes the verified repository state and requirements for future recovery. It is not an instruction to run the current workflow.

## Verified implementation state

The workflow at `.github/workflows/encrypted-production-backup.yml` is manual-only and fail-closed: the operator must tick `confirm_live_backup`, and repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED` must equal `true`. Keep that variable unset.

The workflow currently:
- Exports application roles, schema and data using the pinned Supabase CLI and structurally checks the SQL files. This does not prove completeness or restoreability.
- Exports current Storage bucket settings and current object bytes into a versioned manifest archive. The verifier checks archive paths, manifest structure, sizes and SHA-256 hashes. Historical object versions and full-fidelity restoration remain unproven.
- Uploads only encrypted `.gpg` archives through a Dropbox uploader with safe-path, upload-session and returned-content-hash checks. Tests are mocked; no live Dropbox upload has been performed.
- Captures custom Storage policy definitions and custom `auth.users` trigger attachments. These are not Auth account exports.
- Does not produce an Auth account-data archive. Therefore the workflow cannot yet meet its account-recovery scope. No production backup has been executed.

The prototype `scripts/backup_supabase_auth_data.py` invokes a data-only `pg_dump --schema=auth`. It remains unintegrated and is not called by the production workflow. Its five offline unit tests now cover URI validation, required database name, the expected pg_dump arguments, subprocess failure handling without exposing stderr, and empty-output rejection. The tests mock the subprocess; they do not access a database, establish export completeness, prove encryption, or validate restoration. The prototype has not been tested against a compatible isolated Supabase restore.

Latest isolated backup contract workflow: run #35, commit `30483ed9887166bebbf469cd8376f7c6e8de0f49`, passed compilation, Auth helper offline tests, SQL verifier, Storage verifier/exporter, Dropbox uploader tests and static safety contract. This is source-level/offline evidence only, not an operational backup or recovery test.

## Supabase export boundaries and Auth continuity

Supabase CLI `supabase db dump` excludes managed schemas including `auth` and `storage`. Do not represent it as exporting Auth users, password hashes, identities, MFA factors, sessions, Storage metadata or objects.

Supabase's Auth migration guidance describes supported Auth migration paths, but that does not make this prototype a supported, tested end-to-end restore. Do not improvise by querying password hashes or relying on undocumented import paths.

Before Auth recovery can be accepted:
- Confirm a supported export/import method for the source and target Auth versions.
- Restore into a disposable, isolated Supabase project.
- Verify user and identity IDs, password sign-in, MFA factors and encrypted MFA values, and session behavior.
- Determine signing-key compatibility. A changed signing key invalidates existing access tokens; users may need to sign in again. Asymmetric private signing keys cannot be exported and reused.
- Preserve and validate required Auth encryption/decryption key configuration for encrypted Auth fields.

`prepare_auth_trigger_baseline.py` checks/emits TIMOVO's custom `auth.users` trigger attachments; it does not export accounts. `prepare_storage_schema_baseline.py` snapshots Storage bucket configuration and RLS policy definitions; it does not export object metadata or bytes.

## Storage recovery requirements

A complete Storage recovery path must separately capture and validate bucket IDs/settings, object metadata required by the app, every object byte, stable object identity/path, size and SHA-256 digest, private-bucket access/RLS behavior, and any enabled versioning. Restore must safely recreate buckets and objects and verify counts/hashes. Do not claim exact fidelity for object IDs, owners, timestamps, custom metadata or version history until captured and proven.

## Required components before operational acceptance

1. Verified application DB export, stronger source-vs-export completeness checks and isolated restore.
2. Supported Auth export/import, account identity/password/MFA validation and signing/encryption-key continuity decision.
3. Storage object metadata/version fidelity and isolated restore proof.
4. Real Dropbox upload and full recovery download/restore test.
5. Encryption/decryption tests for every archive; passphrase separate from backup storage and never printed/committed.
6. Full restore rehearsal in a genuinely isolated Supabase project, followed by passenger, driver, admin, booking, profile and private-file access smoke tests.
7. Recovery inventory for project settings not included in database exports: Auth providers/redirects, API/signing keys, Edge Functions/secrets, Realtime, cron, extensions, encryption root keys and other project configuration.

## Safety controls

- Never commit production secrets, exports, passphrases or decrypted data.
- Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset and do not dispatch the production workflow.
- Never test restoration over the live TIMOVO project.
- Do not create paid staging infrastructure without explicit authorization.
- A green static/offline test proves only selected source-code behavior. It does not prove export, encryption, upload or restoration.
- Do not claim disaster recovery is ready until the complete isolated restore and application smoke tests pass.

## Authoritative references

- [Supabase: Migrating Auth Users Between Supabase Projects](https://supabase.com/kb/troubleshooting/migrating-auth-users-between-projects)
- [Supabase CLI: db dump](https://supabase.com/docs/reference/cli/supabase-db-dump)
- [Supabase: Backup and Restore using the CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

**Current decision:** retain the fail-closed workflow, keep production approval unset, and implement/test missing components on an isolated branch. No production backup or restore is authorized by this runbook.
