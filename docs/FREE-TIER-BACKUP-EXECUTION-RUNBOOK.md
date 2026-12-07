# TIMOVO — Free-tier backup execution runbook

**Prepared:** 7 December 2026  
**Project ref:** `xgtqeoeuxlvqwyqyolki`  
**Purpose:** Safely create an offsite database and Storage backup without paying for a Supabase upgrade.

> This is an execution guide, not proof that a backup has been made. No command in this document has been run against the user's computer or database. Never put a database password, Supabase access token, service-role key, or Paystack secret in GitHub, ChatGPT, a screenshot, or a shared document.

## Important CLI version warning

Supabase CLI v3 changed database and Storage commands to target the local stack by default. Explicitly select the remote project/database. Do not blindly copy old v2 examples that use `--db-url`, `--linked`, or `--project-ref` for database commands. First inspect the installed version and help:

```sh
supabase --version
supabase db dump --help
supabase storage ls --help
supabase storage cp --help
```

The official v3 migration notes explain the new `--remote` targeting behaviour. The backup guide's dump layout remains useful: separate role, schema and data dumps. Official references are linked at the end.

## A. Prepare a trusted computer

A laptop or desktop is required for this workflow. An iPhone alone is not a reliable place to run Docker, the Supabase CLI and a full database export.

1. Use a computer you control, with full-disk encryption enabled if available.
2. Install Docker Desktop and the Supabase CLI from their official sources.
3. Open a terminal and create a private backup directory outside the TIMOVO Git repository.
4. Do not install random backup utilities or browser extensions.
5. Confirm adequate free disk space before starting. Keep the backup off GitHub because it contains private user data.

Example folder setup:

```sh
mkdir -p "$HOME/timovo-private-backups/2026-12-07"
chmod 700 "$HOME/timovo-private-backups" "$HOME/timovo-private-backups/2026-12-07"
cd "$HOME/timovo-private-backups/2026-12-07"
```

## B. Obtain the database connection string privately

1. Open the Supabase Dashboard and select TIMOVO.
2. Open the project's **Connect** panel.
3. Choose the connection string appropriate for your network. Supabase's current guide recommends the Session pooler by default; use Direct when your network supports IPv6 or you have the IPv4 add-on.
4. Obtain the database password through the Dashboard's database settings if you do not know it.
5. Keep the complete connection string private. Do not send it here.

In a terminal session, enter the connection string without echoing it or saving it to shell history:

```sh
read -s -p "Paste TIMOVO database connection string (hidden): " SUPABASE_DB_URL
echo
export SUPABASE_DB_URL
```

Do not put the password in a command written literally into a script, Git commit, or shared terminal transcript. Be aware that process arguments can sometimes be visible to other local users while a command runs; use a trusted single-user computer.

## C. Export the database

Make sure Docker is running. Confirm the target string points to project `xgtqeoeuxlvqwyqyolki` before dumping.

For Supabase CLI v3, use the explicit remote URL target:

```sh
supabase db dump --remote="$SUPABASE_DB_URL" -f roles.sql --role-only
supabase db dump --remote="$SUPABASE_DB_URL" -f schema.sql
supabase db dump --remote="$SUPABASE_DB_URL" -f data.sql --use-copy --data-only -x "storage.buckets_vectors" -x "storage.vector_indexes"
```

If the installed CLI help does not show this exact `--remote` syntax, stop and follow that version's help and current official docs. Do not improvise flags.

**Coverage limitation:** Supabase's logical dump excludes Supabase-managed schemas such as `auth` and `storage`, and extension-managed schemas. The database dump therefore does not export Auth user credentials or Storage file bytes. This is why the separate inventory, Auth recovery plan, Storage download and configuration manifest matter. Do not mistake `schema.sql` plus `data.sql` for a complete project clone.

Check the three files exist and are non-empty:

```sh
ls -lh roles.sql schema.sql data.sql
sha256sum roles.sql schema.sql data.sql > SHA256SUMS.txt
```

On macOS, if `sha256sum` is unavailable, use `shasum -a 256` instead.

## D. Export Storage objects separately

Storage files are not included in database backups. The live inventory showed:
- `profile-photos`: one public object (about 624 KB).
- `driver-documents`: private bucket; no object rows were found in the snapshot query.

Even if a bucket appears empty, retain an inventory and verify every page of results. Use the Storage dashboard's download option for a small number of files, or the current Supabase CLI Storage copy command / supported S3-compatible client for bulk export.

Before bulk copy:
1. Inspect the installed CLI's `storage ls --help` and `storage cp --help`.
2. Explicitly target the remote TIMOVO project according to that CLI version.
3. Recursively list both bucket paths and save the full object-path inventory.
4. Download files into separate folders named after their buckets, preserving object paths.
5. Compare downloaded file count and total bytes against the Storage object inventory.
6. Keep private driver documents encrypted and access-restricted. Do not put them in a public GitHub repository.
7. Do not enable S3 access or create access keys unless the CLI/dashboard route is unavailable and the user understands that these credentials are highly sensitive. If generated, store them only in a secure password manager and revoke them after use if they are temporary.

Do not use Storage `rm`, `mv`, or upload commands as part of backup. This stage is read/download only.

## E. Preserve project configuration separately

Record a non-secret configuration checklist:
- Project ref, region and Postgres version.
- Bucket names, public/private flags, MIME allowlists and size limits.
- Auth providers, redirect URLs, email templates and rate/CAPTCHA settings.
- Realtime publication membership.
- Edge Function names, versions, verify-JWT settings and source.
- Secret *names* and their owner/location, never secret values.
- Cloudflare Pages production branch, build settings, domains and last-good deployment.
- Paystack mode (test/live), webhook endpoint and which secret names are configured, never values.

The CLI database dump does not automatically reproduce these platform settings. Do not dump or publish Auth tokens, password hashes, service-role keys, or payment secrets.

## F. Encrypt and store offsite

1. Encrypt the complete backup folder using a trusted encryption tool already available on the computer.
2. Keep one encrypted copy on a separate physical drive and another encrypted copy in a private storage location you control, if available at no cost.
3. Keep the encryption recovery key separate from the backup media.
4. Do not upload database dumps or driver documents to GitHub, a public link, or an untrusted free file-sharing site.
5. Record timestamp, CLI version, project ref, file sizes, SHA-256 checksums and the backup operator.

## G. Restore test — never on production

A backup is not accepted until restored successfully.

- Do not run restore commands against TIMOVO production.
- Use a disposable local Supabase/PostgreSQL environment if a free isolated hosted project is unavailable.
- Restore roles, schema and data using the current official Supabase restore guide and inspect any privilege/default-privilege requirements.
- Restore Storage objects separately, then verify object paths, file counts, bytes, content types and bucket access policies.
- Validate the restored schema, functions, triggers, RLS policies, service-city rows, migration history, and application workflows.
- Do not copy production secrets into the local test environment. Use dummy/test credentials only.
- Record restore errors and resolution; keep the original backup unchanged.

A local restore of the logical SQL files does not automatically recreate Auth users, Storage object bytes, Edge Functions, Auth settings, Realtime publication configuration, or provider secrets. These require separate recovery procedures.

## Completion gate

Mark the backup **PASSED** only when all are true:
- [ ] roles, schema and data exports exist and are non-empty.
- [ ] SHA-256 checksums are recorded and re-verified.
- [ ] Storage object inventories and file downloads are complete.
- [ ] Private backup contents are encrypted and stored offsite.
- [ ] Configuration and secret-name inventory is recorded without secret values.
- [ ] Isolated restore succeeds.
- [ ] Application/security regression checks pass after restore.

Until then, TIMOVO remains **NO-GO for production schema changes and public launch**. Keep Paystack in test mode. Do not merge or deploy the feature branch.

## Official references

- Supabase database backup and restore guide: https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore
- Supabase database backups and Free plan guidance: https://supabase.com/docs/guides/platform/backups
- Supabase CLI v3 migration notes: https://supabase.com/docs/guides/local-development/cli/migrating-to-v3
- Supabase Storage object downloads: https://supabase.com/docs/guides/storage/management/download-objects
- Supabase CLI Storage copy reference: https://supabase.com/docs/reference/cli/supabase-storage-cp


## H. Restore privilege and extension safeguards (verified against current CLI documentation)

The current Supabase CLI reference notes that objects restored into a new project inherit the target project's default privileges. That can grant more access than intended if the target has broad defaults. Before restoring schema into a disposable target, inspect its default privileges. The official CLI reference documents revoking target defaults for `anon` and `authenticated` on tables, functions and sequences before the restore; apply that only to the disposable restore target, never to TIMOVO production as part of this exercise.

Example for the disposable target only, after connecting to that target as its database owner:

```sql
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon, authenticated;
```

Then restore the captured role, schema and data files following the official restore guide. Inspect grants and RLS after restore rather than assuming the dump plus restore recreates the original access model. The target's built-in Supabase roles and extensions can differ from the source.

The live TIMOVO project reports PostgreSQL 17.12. The extension inventory shows `pg_stat_statements`, `pgcrypto`, `uuid-ossp`, and `supabase_vault` installed; the remaining entries in the extension catalogue with a null installed version are available extensions, not confirmed installed extensions. Preserve this distinction in any restore manifest. Do not attempt to install every extension returned by the catalogue.

Supabase's current backup documentation explicitly states that Free projects do not receive automatic daily database backups. Manual logical exports are therefore the no-upgrade route, but they are operator-created backups and need an independent restore rehearsal. Database backup files also do not contain Storage object bytes.

## Current operational status

This runbook was reviewed against the current Supabase backup/restore and CLI references on 7 December 2026. The project is active and healthy, but no database dump, Storage archive, encrypted offsite copy, or restore rehearsal has been produced by this review. **Backup status remains NOT EXECUTED / NOT VERIFIED.** The user has no budget for paid project branches or plan upgrades, so this runbook does not authorize creating either.
