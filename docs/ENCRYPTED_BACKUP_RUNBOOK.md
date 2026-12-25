# TIMOVO encrypted production backups and restore runbook

## Status: NOT APPROVED FOR PRODUCTION BACKUP OR DISASTER-RECOVERY CLAIMS

The workflow `.github/workflows/encrypted-production-backup.yml` is intentionally fail-closed. It requires both the manual `confirm_live_backup` checkbox and repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true`. Keep the repository variable unset until the complete isolated restore gate below passes and the repository owner explicitly authorizes production export.

A successful schema replay is not a complete backup restore. No production export, production restore, or production migration is authorized by this document.

## What the current workflow actually exports

The current workflow uses Supabase CLI `supabase db dump` (pinned to CLI 3.6.0) to create:

- `roles.sql`: CLI role-only export.
- `schema.sql`: CLI-filtered application schema export.
- `data.sql`: CLI-filtered application data export, excluding the listed Storage vector tables.
- `timovo-storage.tar.gz`: Storage object bytes plus a manifest verified by object path, byte count, and SHA-256.
- `timovo-storage-policies.sql`: captured custom Storage policy baseline.
- `timovo-auth-triggers.sql`: captured custom Auth trigger attachments.

The workflow encrypts these files with GnuPG AES-256, verifies decryption/contents locally, and uploads encrypted files directly to Dropbox. It does not create GitHub artifacts.

**Important omissions and limits in the current workflow:**

1. It does not currently export `auth.users`, `auth.identities`, MFA factors, refresh sessions, or password hashes. There is no Auth account-data archive in the current workflow. Do not claim that customer accounts or password continuity can be restored from these archives.
2. It captures basic Storage bucket settings in the object manifest and a separate bucket/policy SQL baseline, but it does not yet prove a complete restore of every bucket setting, custom object metadata, object ownership/IDs/timestamps, and object bytes into a separate compatible project.
3. It does not recreate project-level Auth settings/providers, signing keys, Edge Functions and secrets, Realtime configuration, Vault keys, or every scheduled job.
4. The application schema/data export and managed-schema customizations have not yet been restored together into a clean compatible Supabase target.
5. An archive validation pass only proves file structure/integrity checks; it does not prove a working project restore.

Supabase-managed schemas are excluded by the standard CLI database dump path. Do not replace the supported CLI export with an unfiltered raw `pg_dump` as a shortcut. Do not query password hashes through ad hoc SQL or rely on undocumented Auth import methods.

### Supported Auth recovery route and signing-key consequences

Supabase's current Auth migration guidance says the full `auth` schema, including users and hashed passwords, can be migrated using a full dashboard `.backup` or SQL export/import with `pg_dump` and `psql`. This is a separate, documented Auth-schema migration route; it is **not** implemented by the current TIMOVO workflow's standard `supabase db dump` commands. Before using it, validate a compatible, isolated Supabase target and confirm the exact supported schema/extension versions. Never extract password hashes manually or print account rows in CI logs.

A new project's signing keys affect continuity: with a different signing key, existing access tokens become invalid and users must sign in again. Supabase documents that its newer asymmetric signing keys cannot be exported/reused as a private key. The safe default for a recovery drill is therefore to prove account/password migration and explicitly test forced reauthentication, not to promise session continuity. Legacy JWT-secret reuse has separate operational consequences, including regeneration of anon and service-role API keys; do not attempt it without a separately approved key-rotation plan.

Auth has a separate database-encryption dependency for encrypted columns. Current GoTrue configuration documents `GOTRUE_SECURITY_DB_ENCRYPTION_DECRYPTION_KEYS` and the active encryption key ID; a target can start with an incorrect decryption key mapping but fail to decrypt existing encrypted values, including MFA secrets. Therefore an Auth restore is not proven merely because `auth.users` and `auth.identities` rows import. The isolated test must also verify an enrolled TOTP factor after restore. For a new project, the required compatible Auth database-encryption key material and key IDs must be handled through an approved secret-transfer/rotation plan; never put them in repository files, logs, or the archive itself.

Supabase's newer “Restore to a new project” clone is documented as beta and requires a paid plan with physical backups enabled. It is not assumed available for TIMOVO's current no-budget recovery work. A clone also requires manual reconfiguration of Storage objects/settings, Auth settings/API keys, Edge Functions, Realtime and other project settings.

References: [Supabase Auth user migration](https://supabase.com/kb/troubleshooting/migrating-auth-users-between-projects), [Supabase CLI backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore), [Supabase restore to a new project](https://supabase.com/docs/guides/platform/clone-project).

### Branch readiness finding

The recovery branch `feat/passenger-saved-places-mainline` now contains the helper scripts referenced by the manual workflow: the application CLI-export verifier, Storage archive exporter and verifier, Storage metadata/policy capture, Auth trigger capture, and Dropbox uploader. The CLI-export verifier correctly rejects managed Auth/Storage records in the standard Supabase CLI dump. The Storage exporter and Dropbox uploader have automated tests, including SHA-256 archive verification, chunked Dropbox upload-session behavior, and comparison of Dropbox's returned content hash with the local encrypted archive. The alternate `feature/encrypted-production-backups` branch still has an older verifier that expects Auth rows in the standard CLI dump; do not copy that verifier over this corrected recovery-branch version.

The manual workflow's script dependencies are now present, and `scripts/prepare_auth_trigger_baseline.py` has been repaired and added to CI compilation plus focused tests for exact trigger inventory, missing/unexpected triggers, and function mismatches. Backup validation run `51794414393` passed with 42 tests and workflow YAML validation. It remains **NOT APPROVED FOR PRODUCTION EXPORT OR DISASTER-RECOVERY CLAIMS**. It still does not export Auth account data, does not prove a full restore to a separate compatible Supabase project, and does not yet prove recovery of all Storage object metadata or project-level configuration. Do not enable or dispatch it.

### Synthetic Auth archive round-trip (local only)

The recovery branch now includes `scripts/test_local_auth_archive_restore.py`. The full-schema replay workflow runs it after the disposable local Auth/Storage integration test. It creates one synthetic confirmed account, a password identity and a verified TOTP factor; exports Auth-schema table data with `pg_dump`; encrypts the SQL with a throwaway AES-256 GPG passphrase; deletes the synthetic account through the local GoTrue Admin API; restores the decrypted SQL into the same compatible local Auth schema with `psql`; and verifies the same user ID, password sign-in, identity row, verified TOTP factor, a successful MFA challenge, and an AAL2 JWT. The script uses a temporary mode-0600 pgpass file and rejects non-loopback database/API targets. It excludes only Auth migration history and append-only Auth audit logs from this synthetic round-trip.

This is a meaningful Auth account-data round-trip test. The full-schema replay run `51797223277` completed successfully, including the encrypted synthetic Auth archive step and the real encrypted Storage archive round-trip. The separate backup-code validation runs `51793540563` and `51793940139` passed, including Python compilation, all backup contract tests, and workflow YAML syntax checks. However, source and target in the Auth drill are the same disposable local Auth schema/version and use the same local encryption/signing configuration. It does not prove migration to a different hosted project's Auth version, signing key, or database-encryption key. The production backup workflow still does not export Auth account data. Do not enable it based on this local test alone.

### Local Storage restore helper (synthetic drill only)

The recovery branch now includes `scripts/restore_supabase_storage.py`. It first verifies the Storage tar archive, then restores bucket basics and object bytes through the Supabase Storage API. It deliberately accepts only an explicit HTTP loopback target (`localhost`, `127.0.0.1`, or `::1`) and requires `TIMOVO_ALLOW_LOCAL_STORAGE_RESTORE=YES`; hosted Supabase URLs are rejected. Synthetic unit tests exercise the API requests and the loopback guard.

This helper is only one part of a restore. It does not restore the database, Auth users, project configuration, every Storage bucket extension field, or guarantee preservation of original object IDs/timestamps/owners. Do not describe its success as a complete project restore. Run it only against a disposable local Supabase stack with synthetic archives and credentials.

The full-schema replay workflow run `51797223277` completed successfully and exercised a real local Storage round-trip: it created a synthetic private bucket and object, exported them, encrypted the archive with AES-256 GPG, verified decryption, deleted the bucket/object, restored from the decrypted archive, compared the recovered object bytes, confirmed the bucket remained private, and verified anonymous access was denied. This proves the current helper can restore this synthetic private object and basic bucket privacy into the same disposable local Supabase Storage service. It does **not** prove restoration into a separate hosted project, full Storage metadata/ownership/timestamp fidelity, all bucket settings/policies, or a complete project recovery. The production backup workflow still does not invoke a complete tested restore pipeline.

## Safety rules

- Never test restoration over the live TIMOVO project.
- Never enable `TIMOVO_BACKUP_PIPELINE_APPROVED` until all restore gates pass and the owner explicitly authorizes production export.
- Never run the manual backup workflow merely to test it; it reads real customer records and files.
- Never put decrypted archives, production data, credentials, encryption passphrases, or service-role keys in the repository, issues, pull requests, or chat.
- Keep the encryption passphrase separate from Dropbox and GitHub. Losing it makes archives unrecoverable.
- Use synthetic users and synthetic files for local integration tests.
- Do not create a paid Supabase project or staging branch without explicit budget approval.

## Required complete restore proof

The restore test must use an isolated disposable Supabase environment and prove all of the following:

1. **Database:** restore roles, extensions, application schema and data; validate row counts, key relationships, grants, RLS, functions and triggers.
2. **Auth:** use a documented, supported Supabase recovery path. Validate stable user IDs, identities, password sign-in, MFA enrollment/recovery behavior, session behavior and custom `auth.users` trigger attachments. If sessions cannot be preserved safely, document the forced reauthentication impact. Never expose credentials or sensitive row contents in logs.
3. **Storage:** restore bucket definitions/settings, custom policies, object metadata and actual object bytes. Compare object counts, paths, sizes and SHA-256 hashes. Verify private files are accessible only to authorized synthetic users.
4. **Project configuration:** document and recreate required Auth providers/redirect URLs, Edge Functions, secrets, Realtime publications, scheduled jobs, and any encryption/signing-key dependencies. Do not copy production secrets into test logs or repository files.
5. **Application behavior:** run synthetic passenger, driver, support and MFA-protected administrator sign-in; profile read/write; booking history; private document access; and parcel evidence access tests.
6. **Rollback and gaps:** record exact commands, compatible CLI/engine versions, restore order, measured durations, failures, manual steps and any unrecoverable state.

The test must restore from the actual encrypted archive format produced by the approved workflow, not merely replay migrations against a fresh database. It must also prove decryption with the separately held test passphrase without publishing that passphrase.

## Current workflow inputs

The workflow expects these GitHub Actions secrets:

| Secret | Purpose |
|---|---|
| `TIMOVO_BACKUP_DB_URL` | Production PostgreSQL connection URI with SSL |
| `TIMOVO_SUPABASE_URL` | TIMOVO Supabase project URL |
| `TIMOVO_SUPABASE_SERVICE_ROLE_KEY` | Root-level Supabase service credential |
| `TIMOVO_BACKUP_PASSPHRASE` | Unique random passphrase, at least 32 characters |
| `TIMOVO_DROPBOX_ACCESS_TOKEN` | Minimum-scope Dropbox token with access to the backup folder |

Do not add or rotate secrets as part of routine local restore testing. The live backup workflow remains disabled until the owner explicitly authorizes it.

## Operational conclusion

The current workflow is an encrypted export/transfer foundation, not a certified disaster-recovery system. The full restore requirement remains open. The separate disposable local schema replay proves migration compatibility only; it does not prove restoration of production data, Auth accounts, Storage objects, or project configuration.


### Latest validation checkpoint — 25 December 2026

The latest feature-branch full-schema replay is GitHub Actions run `51797223277`; it completed successfully, including the disposable local database cleanup. The run exercised the local synthetic Auth archive restore and Storage archive round-trip alongside the application, driver, passenger, parcel, support and payment-integrity contracts. The latest backup-code validation run on the same feature-branch checkpoint is `51797223299` and completed successfully. These results confirm that the current source and test contracts execute successfully in the disposable CI environment.

**Scope remains unchanged:** these CI results do not prove a restore into a second independent Supabase project, do not establish cross-project Auth encryption-key compatibility, do not demonstrate complete Storage metadata/ownership/timestamp restoration, and do not prove recovery of project-level settings or production data. The production export workflow remains double-gated and unapproved. No production backup, restore, migration, or deployment was performed by these validation runs.


### Validation checkpoint — 25 December 2026, later run

Full-schema replay run `51798738444` completed successfully on feature-branch commit `251ee1f8a7cf2f484a4baa57211043988b88ceaf`. It exported the live public/private schema and basic Storage bucket configuration for read-only inspection, restored the schema into a disposable local Supabase stack, replayed migrations, and passed the local Auth/MFA, synthetic encrypted Auth archive, synthetic encrypted private Storage archive, passenger/driver, fare, parcel, Support Centre, and payment/refund regression steps. The local stack was stopped successfully. Backup-code validation run `51798738402` also completed successfully.

This result strengthens the migration-replay and same-stack synthetic archive evidence. It does not change the scope limitations above: no separate hosted target was restored, production customer data was not restored, project-level settings were not fully recreated, and cross-project Auth encryption-key compatibility remains unproven. The production backup workflow remains disabled and unapproved.

The payment/refund regression step in run `51798738444` passed, but that is not a waiver of the separate driver payout OTP finalization security contract. The finalizer still lacks the required strict Paystack key-mode parser, explicit live-payment switch, mandatory exact provider-domain and transfer-code matches, atomic one-time finalization claim and persisted `finalizing` state, MFA/session enforcement in that claim migration, and timeout reconciliation that prevents blind OTP resubmission. The separate payout finalization contract remains a blocker. Do not deploy the payout function, enable live payments, or process live payouts until the contract passes and the guarded source change is authorized.
