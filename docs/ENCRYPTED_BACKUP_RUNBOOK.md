# TIMOVO encrypted production backups

## Current state: candidate pipeline; live export remains disabled

This is a candidate backup pipeline, not a complete disaster-recovery solution. The workflow is manual-only and fail-closed: it requires both a manual confirmation checkbox and the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true`. Keep that variable unset.

The workflow pins Supabase CLI **3.6.0** and uses the documented `--db-url` connection-string option for its three-file roles/schema/data export. Supabase's current documentation contains an unresolved conflict:

- The CLI reference says `supabase db dump` excludes managed schemas, including `auth` and `storage`.
- The platform-to-self-hosted restore guide uses the same `supabase db dump` command family and says `auth.users` and related account data are included in the database dump.
- The restore guide also states Storage object files must be transferred separately; this does not by itself establish which Storage metadata rows are in the filtered CLI data dump.

Sources:
- https://supabase.com/docs/reference/cli/supabase-db-dump
- https://supabase.com/docs/guides/self-hosting/restore-from-platform

The exact output produced by the pinned CLI version has not been inspected in a synthetic local Supabase environment. The verifier checks the current read-only inventory of all 25 TIMOVO public application tables in both schema and data exports, rejects managed Auth/Storage DDL, and fails closed if managed Auth/Storage data sections appear. Reconcile this table inventory after every migration that adds or removes an application table. This is a temporary safety guard, not proof that Auth or Storage data is backed up. Do not describe this candidate as preserving user accounts, MFA, sessions, or Storage metadata until the exact output and restore behavior are tested.

## What this candidate captures

- Cluster roles and TIMOVO application schema/data through the pinned Supabase CLI.
- Auth account data: **not yet verified** in the exact filtered CLI export.
- Storage bucket/object metadata: **not yet verified** in the exact filtered CLI export.
- Storage object bytes through the Storage API, with a manifest containing paths, byte sizes, and SHA-256 hashes.
- Storage bucket settings and custom Storage RLS policies through a separate data-free catalog capture.
- Three custom `auth.users` trigger attachments, while their trigger functions remain in the application schema export.
- Encrypted SQL and Storage archives using GnuPG AES-256 before Dropbox upload.

The Storage archive contains object bytes and a manifest; whether the filtered CLI data dump also contains Storage metadata must be verified. The separate bucket/policy capture covers configuration, not object metadata rows. These components must be reconciled before restore.

## Managed-schema customizations

The previous read-only production catalog inspection found three custom triggers on `auth.users` and fourteen custom policies on `storage.objects`. The candidate captures those definitions separately. It does not copy Supabase's internal managed triggers or functions.

Supabase's platform restore documentation says customizations in managed schemas such as Auth triggers and Storage policies need separate handling. The candidate's SQL attachments are not proof that a compatible target project can restore and run them. A clean isolated restore must verify the trigger/function mapping, policy names, grants, bucket settings, and private-object access.

## What is not yet proven

- The exact pinned CLI artifact has not yet been inspected in a synthetic local Supabase environment; the current tests use synthetic SQL fixtures.
- Auth users, identities, password hashes, MFA factors, refresh tokens, and related records are not yet proven to be present in the filtered export.
- Storage bucket/object metadata rows are not yet proven to be present in the filtered export.
- Whether Auth data can be restored into another managed Supabase project without unsupported writes to managed schemas has not been proven.
- Auth provider configuration, redirect URLs, signing keys, SMTP settings, and project-level configuration require separate recovery.
- Edge Functions, secrets, Realtime publications, scheduled jobs, and other project configuration require separate recovery.
- No automated Storage object restore utility is included in this candidate yet; object re-upload and metadata reconciliation remain manual design/test work.
- A full restore of application rows, Auth state, Storage metadata, Storage object bytes, and private access boundaries has not been proven on a separate hosted Supabase project.
- A successful encrypted upload would not prove that the project can be restored.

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
2. Start a disposable local Supabase stack with synthetic users, identities, MFA factors, refresh-token state, application rows, Storage buckets, Storage object metadata, and synthetic object bytes. Run the exact pinned CLI commands and inspect only table-section names/counts—never credential values.
3. Resolve the documentation conflict by inspecting the exact pinned CLI output in the synthetic environment. Confirm whether Auth and Storage data sections are present; do not assume they are included.
4. Restore roles/schema/data into an isolated target using the documented order and privilege controls. Never restore over production.
5. Verify synthetic account IDs, password sign-in, identities, MFA enrollment/recovery behavior, and session/signing-key behavior.
6. Restore application schema/functions, then apply separately captured Storage bucket/policy SQL and Auth trigger SQL. Verify bucket settings, the exact three trigger/function mappings, and fourteen Storage policy names.
7. Restore Storage object bytes and compare every object count and SHA-256 hash; verify private files remain private and authorized access works.
8. Recreate Auth providers, redirect URLs, secrets, Edge Functions, Realtime publications, and other project configuration.
9. Test passenger/driver sign-in, profile persistence, booking history, driver workflow, and private file access against the isolated restore.
10. Produce a recovery report documenting gaps, rollback, and pass/fail evidence.

Never restore over the live TIMOVO project. No production export or restore is approved by this runbook. Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset until every recovery requirement has passed.

## Archive layout

- `01-DATABASE`: encrypted roles, application schema, and filtered CLI data SQL; Auth/Storage coverage remains unverified.
- `03-STORAGE-FILES`: encrypted Storage object archive, manifest, bucket settings, and Storage RLS policy SQL.
- `02-AUTHENTICATION`: custom Auth trigger attachments; Auth account data coverage remains unverified.

A green CI run validates code and synthetic fixtures only. Disaster recovery remains incomplete until a separate hosted restore, including Auth identity continuity, succeeds.
