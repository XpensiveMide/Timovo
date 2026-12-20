# TIMOVO encrypted production backups

## Current state: incomplete recovery design; live export remains disabled

This is a candidate backup pipeline, not a complete disaster-recovery solution. The workflow is manual-only and fail-closed: it requires both a manual confirmation checkbox and the repository variable \`TIMOVO_BACKUP_PIPELINE_APPROVED=true\`. Keep that variable unset.

The workflow pins Supabase CLI **3.6.0** and uses its supported \`supabase db dump\` roles/schema/data export. There is a documentation conflict that this pipeline must not conceal:

- The current CLI reference says \`db dump\` excludes Supabase-managed schemas, including \`auth\` and \`storage\`.
- The platform-to-self-hosted restore guide says the database dump includes \`auth.users\` and related account data.
- The user-management guide separately documents exporting \`auth.users\` and \`auth.identities\` through SQL Editor.

These statements do not establish what the exact pinned CLI version exports for this hosted TIMOVO project. The pipeline has not yet inspected a real export artifact, and it must not infer that Auth account records are present or absent. Its verifier deliberately fails closed if Auth/Storage DDL or data sections appear in the CLI artifacts; this is a guardrail, not proof of the actual export contents. A controlled, isolated export test against the pinned CLI version is required before this design can be approved.

## What this candidate captures

- Cluster roles and TIMOVO application schema/data through the pinned Supabase CLI.
- Storage object bytes through the Storage API, with a manifest containing paths, byte sizes, and SHA-256 hashes.
- Storage bucket settings and custom Storage RLS policies through a data-free catalog capture.
- Three custom \`auth.users\` trigger attachments, while the trigger functions remain in the application schema export.
- Encrypted SQL and Storage archives using GnuPG AES-256 before Dropbox upload.

The Storage archive contains object bytes, not Storage database metadata. Bucket settings and custom policies are captured separately. The capture script must be checked against the current hosted Storage schema before a restore is attempted.

## Managed-schema customizations

The previous read-only production catalog inspection found three custom triggers on \`auth.users\` and fourteen custom policies on \`storage.objects\`. The candidate captures those definitions separately. It does not copy Supabase's internal managed triggers or functions.

Supabase's platform restore documentation says customizations in managed schemas such as Auth triggers and Storage policies need separate handling. The candidate's SQL attachments are not proof that a compatible target project can restore and run them. A clean isolated restore must verify the trigger/function mapping, policy names, grants, bucket settings, and private-object access.

## What is not yet backed up or proven

- The exact pinned `supabase db dump` artifact has not been inspected to determine whether it contains Auth users, identities, password hashes, MFA factors, refresh-token state, and related Auth tables.
- The documented full `.backup` / `pg_dump` Auth migration route has not been implemented or tested in this candidate.
- Whether Auth state can be restored into another managed Supabase project without unsupported writes to managed schemas has not been proven.
- Auth provider configuration, redirect URLs, signing keys, SMTP settings, and project-level configuration require separate recovery.
- Edge Functions, secrets, Realtime publications, scheduled jobs, and other project configuration require separate recovery.
- A full restore of application rows, Auth state, Storage object bytes, and private access boundaries has not been proven on a separate hosted Supabase project.
- A successful encrypted upload would not prove that the project can be restored.

Do not query or print password hashes, MFA secrets, refresh tokens, or other credential material into logs, issues, pull requests, or chat. Do not invent an Auth import procedure. Resolve the documentation conflict using a controlled export test and then test restoration in an isolated target.

## Required GitHub Actions secrets

Configure these under repository Settings → Secrets and variables → Actions. Never paste values into source code, issues, pull requests, or chat.

| Secret | Purpose |
|---|---|
| \`TIMOVO_BACKUP_DB_URL\` | Direct PostgreSQL connection URI with SSL required |
| \`TIMOVO_SUPABASE_URL\` | Supabase project URL |
| \`TIMOVO_SUPABASE_SERVICE_ROLE_KEY\` | Service-role credential for Storage export; treat as root credential |
| \`TIMOVO_BACKUP_PASSPHRASE\` | Unique random passphrase of at least 32 characters |
| \`TIMOVO_DROPBOX_ACCESS_TOKEN\` | Dropbox token with minimum required \`files.content.write\` access |

Keep the encryption passphrase separately from Dropbox and GitHub. Losing it makes archives unrecoverable.

## Required validation before approval

1. Run code/unit tests without production credentials.
2. Compare the pinned `supabase db dump` output with the documented full `.backup` / `pg_dump` Auth migration route using synthetic data in a controlled, isolated environment. Inspect only table-section names and counts, never credential values.
3. Choose and implement one documented full-database/Auth migration route; do not splice raw managed-schema exports into the current filtered CLI pipeline without validating compatibility.
4. Restore roles/schema/application data and Auth state into a genuinely isolated Supabase project using the documented order and privilege controls.
5. Verify account IDs, password sign-in, identities, MFA enrollment/recovery behavior, and session/signing-key behavior with synthetic accounts.
6. Restore application schema/functions, then apply the separately captured Storage bucket/policy SQL and Auth trigger SQL. Verify bucket settings, the exact three trigger/function mappings, and fourteen Storage policy names.
7. Restore Storage object bytes and compare every object count and SHA-256 hash; verify private files remain private and authorized access works.
8. Recreate Auth providers, redirect URLs, secrets, Edge Functions, Realtime publications, and other project configuration.
9. Test passenger/driver sign-in, profile persistence, booking history, driver workflow, and private file access against the isolated restore.
10. Produce a recovery report documenting gaps, rollback, and pass/fail evidence.

Never restore over the live TIMOVO project. No production export or restore is approved by this runbook. Keep \`TIMOVO_BACKUP_PIPELINE_APPROVED\` unset until every recovery requirement has passed.

## Archive layout

- \`01-DATABASE\`: encrypted roles, application schema, and application data SQL files.
- \`03-STORAGE-FILES\`: encrypted Storage object archive, manifest, bucket settings, and Storage RLS policy SQL.
- \`02-AUTHENTICATION\`: custom Auth trigger attachments; the presence or absence of Auth account records in the CLI dump remains unverified until artifact inspection.

A green CI run validates code and synthetic fixtures only. Disaster recovery remains incomplete until a separate hosted restore, including Auth identity continuity, succeeds.
