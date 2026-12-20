# TIMOVO encrypted production backups

## Current state: incomplete recovery design; live export remains disabled

This is a candidate backup pipeline, not a complete disaster-recovery solution. The workflow is manual-only and fail-closed: it requires both a manual confirmation checkbox and the repository variable `TIMOVO_BACKUP_PIPELINE_APPROVED=true`. Keep that variable unset.

The workflow pins Supabase CLI **3.6.0** and uses its supported `supabase db dump` roles/schema/data export. **The Supabase CLI explicitly excludes managed schemas including `auth` and `storage`.** Therefore these three SQL files do not back up Auth accounts, identities, MFA factors, refresh tokens, Storage bucket rows, or Storage object rows. The verifier checks only TIMOVO application tables and explicitly rejects claims that managed Auth/Storage data is present.

This distinction is critical: TIMOVO's current backup candidate does not yet preserve the complete set of existing user accounts and authentication state. Do not approve a live backup or describe this as full recovery until a supported, isolated-tested Auth account recovery path is implemented.

## What this candidate captures

- Cluster roles and application schema/data through the pinned Supabase CLI.
- Storage object bytes through the Storage API, with a manifest containing paths, byte sizes, and SHA-256 hashes.
- Storage bucket settings and custom Storage RLS policies through a data-free catalog capture.
- Three custom `auth.users` trigger attachments, while the trigger functions remain in the application schema export.
- Encrypted SQL and Storage archives using GnuPG AES-256 before Dropbox upload.

The Storage archive contains object bytes, not Storage database metadata. Bucket settings and custom policies are captured separately. The capture script must be checked against the current hosted Storage schema before a restore is attempted.

## Managed-schema customizations

The previous read-only production catalog inspection found three custom triggers on `auth.users` and fourteen custom policies on `storage.objects`. The candidate captures those definitions separately. It does not copy Supabase's internal managed triggers or functions.

Supabase's platform restore documentation describes separate handling for managed-schema customizations. The candidate's SQL attachments are not proof that a compatible target project can restore and run them. A clean isolated restore must verify the trigger/function mapping, policy names, grants, bucket settings, and private-object access.

## What is not yet backed up or proven

- Auth user and identity records, password hashes, MFA factors, and refresh-token state are not included in the CLI export.
- Auth provider configuration, redirect URLs, signing keys, SMTP settings, and project-level configuration require separate recovery.
- Edge Functions, secrets, Realtime publications, scheduled jobs, and other project configuration require separate recovery.
- A full restore of application rows, Storage object bytes, and private access boundaries has not been proven on a separate hosted Supabase project.
- A successful encrypted upload would not prove that the project can be restored.

Do not query password hashes ad hoc or invent an Auth import procedure. Establish a supported Auth recovery method and test it in an isolated target before changing this runbook's conclusion.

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

1. Run code/unit tests without production credentials.
2. Restore roles/schema/application data into a genuinely isolated Supabase project using the documented order and privilege controls.
3. Resolve and implement a supported Auth account/identity recovery method; validate account IDs, sign-in, MFA and session/signing-key behavior with synthetic test accounts.
4. Restore application schema/functions, then apply the separately captured Storage bucket/policy SQL and Auth trigger SQL. Verify bucket settings, the exact three trigger/function mappings, and fourteen Storage policy names.
5. Restore Storage object bytes and compare every object count and SHA-256 hash; verify private files remain private and authorized access works.
6. Recreate Auth providers, redirect URLs, secrets, Edge Functions, Realtime publications, and other project configuration.
7. Test passenger/driver sign-in, profile persistence, booking history, driver workflow, and private file access against the isolated restore.
8. Produce a recovery report documenting gaps, rollback, and pass/fail evidence.

Never restore over the live TIMOVO project. No production export or restore is approved by this runbook. Keep `TIMOVO_BACKUP_PIPELINE_APPROVED` unset until every recovery requirement, especially Auth account recovery, has passed.

## Archive layout

- `01-DATABASE`: encrypted roles, application schema, and application data SQL files.
- `03-STORAGE-FILES`: encrypted Storage object archive, manifest, bucket settings, and Storage RLS policy SQL.
- `02-AUTHENTICATION`: custom Auth trigger attachments only. **Auth account records are not included.**

A green CI run validates code and synthetic fixtures only. Disaster recovery remains incomplete until a separate hosted restore, including Auth identity continuity, succeeds.
