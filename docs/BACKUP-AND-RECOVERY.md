# TIMOVO Backup and Recovery Checklist

## Current safety boundary
- The production GitHub branch is `main`.
- The code-only safety branch is `pre-hardening-backup-2026-12-07`.
- Feature work is isolated on `feature/timovo-live-trip-map`.
- Do not merge or deploy this feature branch until it has passed review and device testing.
- A GitHub branch does not back up Supabase database rows, Auth users, Storage objects, Edge Function secrets, or provider settings.

## Supabase Free-plan backup facts
Supabase documentation says Free-plan projects do not receive the automatic daily downloadable database backups provided on Pro, Team, and Enterprise. Free projects should regularly export data using the Supabase CLI `db dump` command and keep off-site copies.

A database dump does not include Storage file objects. Storage objects need a separate export/copy plan. Do not treat the database metadata for a Storage object as a backup of the object itself.

## Before any production schema or data change
1. Confirm the current project is healthy.
2. Export the database roles, schema, and data using the official Supabase CLI workflow from a trusted computer with Docker and the database connection string.
3. Keep the three dump files in a private, encrypted location outside the repository. Never commit database dumps, credentials, access tokens, service-role keys, or payment secrets to GitHub.
4. Separately inventory and back up private Storage objects, including driver documents and any future voice-note files.
5. Record deployed Edge Function names and versions, Auth redirect/provider settings, Storage bucket configuration, and secret names (never secret values).
6. Verify that the dump files exist and are non-empty; ideally restore them into a separate test database before relying on them.
7. Only then plan a small, reversible migration with a rollback strategy.

## Official CLI dump workflow
The Supabase guide documents these separate commands (run from a trusted computer with Supabase CLI, Docker, and a valid database connection string):

```sh
supabase db dump --db-url "$SUPABASE_DB_URL" -f roles.sql --role-only
supabase db dump --db-url "$SUPABASE_DB_URL" -f schema.sql
supabase db dump --db-url "$SUPABASE_DB_URL" -f data.sql --use-copy --data-only
```

Do not put the connection string in a shared chat, source file, shell history, or Git commit. Use a secure local environment variable or secret manager. The database password is not the same thing as the publishable frontend key.

## Restore cautions
- A restore can make the project inaccessible during the operation.
- Restoring an older backup can discard newer database changes.
- Database backups do not restore deleted Storage objects.
- A database dump/restore does not automatically redeploy Edge Functions or recreate external provider settings.
- Test restoration away from production before depending on it.

## Current decision
No database backup has yet been created or restore-tested through this workflow. No production migration, data change, bucket change, or deployment is authorized by this checklist.
