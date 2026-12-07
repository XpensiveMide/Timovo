# TIMOVO Backup and Recovery Readiness — Live Inventory

**Checked:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki` (TIMOVO, eu-west-1)  
**Status:** Inventory completed; recoverable backup NOT completed.

## Executive summary

I checked the live Supabase project, migration history, public table inventory, Storage bucket metadata and Storage object counts. The project is currently `ACTIVE_HEALTHY`. Its database migration history is visible, and the GitHub code backup exists. However, the connected management tools do not expose a database dump/export or Storage-object archive operation. Therefore I cannot truthfully say the live database or uploaded files have been backed up.

**Do not run schema migrations, delete data, alter Storage policies/buckets, change payment configuration, merge the feature branch, or deploy until an offsite backup and restore test have been completed.**

## Live inventory

### Project and migration history
- Project status: `ACTIVE_HEALTHY`.
- PostgreSQL: 17.12.
- Region: `eu-west-1`.
- Supabase database branch list: empty; no paid database branch was created.
- Migration history: 39 migration records were returned, through `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`.
- This migration list is useful for reconstructing schema history, but it is **not a database backup** and does not contain the live user data or uploaded file bytes.

### Application data snapshot
The live table inventory returned:
- `profiles`: 1 row.
- `service_cities`: 31 rows.
- `drivers`, `vehicles`, `bookings`, `driver_offers`, `trip_updates`, `admin_users`, `notifications`, `driver_locations`, `trip_messages`, `driver_verification_documents`, `trip_safety_reports`, `trip_reviews`, `trip_payment_attempts`: 0 rows each in the table listing snapshot.

Counts are point-in-time inventory only. They do not prove that no relevant records exist in Auth, Storage, logs, backups or other schemas.

### Storage inventory
- `driver-documents`: private bucket; no object rows were returned in the object-count query. Bucket currently has no server-enforced file-size or MIME restrictions.
- `profile-photos`: public bucket; one object, approximately 624,068 bytes. JPEG/PNG/WebP allowlist and 5 MiB limit are configured.
- Profile photos in this public bucket are publicly readable by design. Treat them as public assets, not confidential backups.
- No file bytes were exported or archived. Storage metadata alone is not a file backup.

### Code backup
- GitHub code backup branch: `pre-hardening-backup-2026-12-07` (previously verified as matching production main at creation time).
- Current production `main/index.html` SHA: `e160c0f9df3e8fdf79c5b615e2fd3b11eb83a13a`.
- Development branch: `feature/timovo-live-trip-map`; not merged or deployed.
- A Git branch protects repository code only. It does not protect Supabase database contents, Auth users, Storage objects, Edge Function secrets, provider credentials or Cloudflare configuration.

## What remains unbacked up

1. Full PostgreSQL data and schema dump from the live project.
2. Auth user records and identity metadata (subject to safe export and privacy controls).
3. Private `driver-documents` object bytes, if any.
4. Public `profile-photos` object bytes and metadata.
5. Edge Function source/configuration and secrets inventory.
6. Cloudflare Pages configuration, DNS and deployment settings.
7. Paystack configuration and webhook secret inventory (never copy secret values into GitHub or chat).

## Safe free-tier backup procedure

Run this from a trusted computer with Supabase CLI, Docker and a secure place to store encrypted backups. This is a procedure to perform; it has **not** been run from this ChatGPT session.

1. Install/update Supabase CLI and inspect the current `supabase --help`, `supabase db --help`, and `supabase storage --help` output. Use the current documented export/dump syntax for the installed version rather than copying an unverified command.
2. Obtain the database connection string from the Supabase Dashboard's project connection settings. Keep it local; do not paste it into ChatGPT, source code, GitHub, shell history or screenshots.
3. Create a full database dump, including schema and data, using a secure connection. Store it encrypted outside the project and repository. Record the UTC timestamp, CLI version, project ref and dump checksum.
4. Separately enumerate and download every Storage object from every bucket using the supported Storage API/CLI. Preserve bucket names, object paths, content types and metadata. Encrypt the archive; restrict access because private driver documents may contain sensitive personal data.
5. Export a schema/migration manifest and document required extensions, triggers, policies, functions, Auth redirect settings, Edge Function names and non-secret configuration.
6. Record secret names and where each secret is managed, but never export secret values into the backup repository. Store secret recovery material in an approved encrypted password manager.
7. Verify dump integrity with a checksum and inspect archive contents without exposing private data.
8. Restore into a separate non-production PostgreSQL/Supabase environment that does not overwrite TIMOVO. Do not create a paid Supabase branch or incur a charge. If no free isolated restore target is available, use a local disposable PostgreSQL/Supabase environment.
9. Restore Storage objects separately and verify counts, paths, sizes, MIME metadata and private/public access controls.
10. Run RLS, Auth, driver offer, trip lifecycle, safety report and payment test-mode regression tests against the restored environment.
11. Record restore duration, missing objects, errors and the final verification result. Only then mark the backup as restore-tested.

## Recovery priorities

- **Database:** restore schema and rows first; verify extensions, functions, triggers, grants, RLS policies and migration history.
- **Auth:** ensure users retain account identity and login recovery works; do not publish password hashes or tokens.
- **Storage:** restore object paths and metadata, then reapply private/public bucket settings and object policies.
- **Edge Functions:** redeploy source only after comparing versions; re-add secrets through the secure dashboard/secret manager, never from Git.
- **Cloudflare Pages:** retain the last known-good production deployment and main branch; do not switch production to the feature branch until approved.
- **Payments:** keep Paystack test mode until payment concurrency, paid-state reconciliation, refunds and webhook verification have passed tests.

## Decision

**Backup readiness: NOT PASSED.**

Inventory is recorded, but no full database dump, Storage archive, offsite copy or restore test has been produced. The connected tools available in this session can inspect project metadata and SQL but do not provide the required binary export/download workflow. I will not pretend a migration list, GitHub branch, row-count report or schema inventory is a substitute for a recoverable backup.

No production data, schema, Storage object, secret, payment setting or deployment was changed, and no paid service was created.
