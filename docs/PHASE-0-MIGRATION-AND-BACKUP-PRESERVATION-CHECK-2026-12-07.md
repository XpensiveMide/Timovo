# TIMOVO Phase 0 — Migration and Backup Preservation Check

**Checked:** 7 December 2026  
**Supabase project:** `xgtqeoeuxlvqwyqyolki` (eu-west-1)  
**GitHub branch:** `feature/timovo-live-trip-map`  
**Check type:** Read-only; no production changes.

## Verified results

### Live database
- Supabase project status: `ACTIVE_HEALTHY`.
- PostgreSQL engine: 17.12.
- Live migration history: **39 entries**.
- Latest migration: `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`.
- The migration history is available from Supabase, but it records version/name metadata; it is not the original SQL source and is not a data backup.

### Repository migration source
- Inspected the `supabase/` directory on the feature branch.
- It contains a `drafts/` directory, not a checked-in `migrations/` directory.
- The drafts directory currently contains `20261207_trip_voice_notes.sql`.
- Therefore the repository does **not** contain a complete, verifiable set of the 39 exact migration SQL files.
- A draft feature SQL file must not be mistaken for an applied migration.

### Backup capability and current status
- The previously recorded backup inventory found no completed database dump, Storage object archive or restore rehearsal.
- The available connected Supabase management operations expose migration metadata and SQL execution, but do not provide the full database dump plus Storage object-byte export needed to establish a recoverable offsite backup in this workflow.
- The GitHub backup branch protects code only. It does not back up database rows, Auth users, Storage bytes, Edge Function secrets, payment credentials or Cloudflare settings.
- No paid Supabase database branch was created. Creating a development branch can incur charges and is not appropriate without a cost decision.
- **Backup status remains NOT COMPLETED; restore status remains NOT TESTED.**

## What this means
The application has a live database with 39 recorded migrations, but the repository cannot currently reproduce that database from checked-in migration files. Applying new production migrations before recovering the original SQL and establishing a verified backup/restore process would create avoidable risk.

## Required next actions — computer required
A trusted computer is needed for a full, locally controlled export and restore rehearsal. The user should not share database passwords, service-role keys, connection strings or provider secrets in ChatGPT or GitHub.

1. On a trusted computer, install/update Docker Desktop and Supabase CLI from their official sources.
2. Use the Supabase Dashboard to obtain a database connection string locally. Keep it private; do not paste it into chat, source control or screenshots.
3. Export the full PostgreSQL schema and data using the current CLI-supported command for the installed version. Record UTC time, CLI version, project ref and checksum.
4. Enumerate every Storage bucket and download all object bytes plus a manifest of bucket, object path, size and checksum. Keep private documents encrypted.
5. Export/recover the exact SQL for every live migration from the original local development environment, source-control history, backups or authoritative Supabase artifacts. Match all 39 versions and verify the resulting schema against the live schema.
6. Securely inventory Auth, Edge Function source/configuration, Cloudflare settings and payment-provider configuration. Never place secret values in GitHub or the backup report.
7. Restore the database dump and Storage objects into an isolated disposable environment. Verify key row counts, foreign keys, bucket contents, policies, functions and application startup.
8. Record restore results and retain encrypted offsite copies with restricted access.

## Work that can continue before a computer is available
- Read-only schema and permission review.
- Writing proposed migration SQL as clearly labelled drafts only, after reviewing exact live definitions.
- Designing tests and rollback plans.
- No migration application, destructive SQL, live configuration change, deployment or production release.

## Stop gate
**Phase 0 is BLOCKED.** Do not implement database repairs against production, merge to `main`, deploy, or enable live payments until exact migration provenance, a full database/Storage backup and a successful isolated restore have been evidenced.

This report records a preservation check, not a completed backup.