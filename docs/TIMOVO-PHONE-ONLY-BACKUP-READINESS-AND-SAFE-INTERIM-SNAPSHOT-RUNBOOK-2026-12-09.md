# TIMOVO Phone-Only Backup Readiness and Safe Interim Snapshot Runbook

**Date:** 2026-12-09  
**Project:** TIMOVO / Supabase project `xgtqeoeuxlvqwyqyolki`  
**Working branch:** `feature/timovo-live-trip-map`  
**Status:** Instructions and readiness record only. No backup archive has been created and no production setting or data was changed.

## 1. Verified current position

- The Dropbox backup workspace exists at `/TIMOVO-BACKUP-2026-12-08`.
- Its five folders are present but empty:
  - `01-DATABASE`
  - `02-AUTHENTICATION`
  - `03-STORAGE-FILES`
  - `04-CONFIGURATION`
  - `05-RESTORE-TESTS`
- Read-only Storage inventory returned:
  - `driver-documents`: private, 0 objects
  - `profile-photos`: public, 1 object
- The current Supabase organization is on the Free plan. Free projects do not receive automatic daily backups.
- The hosted migration source recovery already preserved 39 migration SQL files in the GitHub feature branch. This is a useful schema/source recovery asset, but it is not a backup of live database records, Auth users, Storage bytes, secrets or project configuration.

## 2. Critical distinction: phone-only snapshot versus full backup

An iPhone browser can perform some manual exports and downloads, but it cannot safely perform the complete CLI backup and restore workflow required here. The Supabase CLI backup workflow requires a computer environment with the CLI and Docker.

A CSV export from the SQL Editor is useful as a readable snapshot, but it is not a complete, restorable PostgreSQL backup. Exporting only selected columns from Auth is an account inventory, not a full Auth restore. Do not export password hashes or access tokens into an ordinary Dropbox folder.

The full backup remains blocked until a trusted computer or controlled cloud runner is available and a restore test can be performed.

## 3. Safe phone-only interim steps

These steps create a limited snapshot only. They do not authorize a schema migration or replace a full backup.

### A. Database inventory (not a restorable dump)

1. Open the Supabase Dashboard in Safari and select the TIMOVO project.
2. Open SQL Editor.
3. Use read-only SELECT queries only; do not paste the proposed migration SQL here.
4. Export non-sensitive operational table data as CSV only where necessary and appropriate.
5. Keep exports private. Do not put user phone numbers, identity documents, message bodies, access tokens, password hashes or payment secrets in a public GitHub repository.
6. Save any approved CSV into `01-DATABASE` only after reviewing exactly which personal fields it contains.

Recommended first-pass inventory is table names, row counts, schema/migration history and non-sensitive lookup data. Avoid exporting message contents, verification documents, or full profiles just for convenience.

### B. Auth account inventory

1. In the Dashboard, open Authentication > Users and review the account list.
2. If an account inventory is needed, use the official dashboard export workflow or SQL Editor CSV export with only the minimum fields required for reconciliation.
3. Never export `password_hash`, raw tokens, recovery codes, MFA secrets or session tokens to an ordinary Dropbox folder.
4. Record the export date and that this is an inventory only, not a restorable Auth backup.

### C. Storage objects

1. Open Storage > Files.
2. The latest read-only count found no files in the private `driver-documents` bucket and one object in the public `profile-photos` bucket.
3. Download the existing profile photo only if it is still present and the owner has authority to retain it.
4. Save it under `03-STORAGE-FILES/profile-photos/`.
5. Confirm the file opens after download. Do not change bucket visibility, object permissions or upload policies.
6. Recheck the private bucket before any release because the object count can change.

Supabase database backups preserve Storage metadata, not the actual object bytes. A complete backup must preserve both.

### D. Configuration and code

1. Keep the recovered 39 SQL migration source files in the private project repository branch.
2. Record non-secret settings such as enabled Auth providers, redirect URLs, bucket names, bucket visibility, deployed Edge Function names and relevant feature toggles.
3. Do not copy API keys, service-role keys, database passwords, webhook secrets, Paystack secrets, OAuth secrets or signing keys into GitHub issues, source files, or ordinary Dropbox notes.
4. Secrets must be separately inventoried by name and location, then securely re-entered or rotated during a controlled restore. Never put secret values in this document.

## 4. Full backup required before schema implementation

A complete recovery set must include all of the following, with date/time and checksums:

1. PostgreSQL roles, schema and data using the supported Supabase CLI workflow.
2. Auth users and identities, handled using a supported and secure recovery method; a CSV inventory alone is not sufficient.
3. Storage object bytes from every bucket, plus bucket/object metadata and policies.
4. Edge Function source files and deployment settings.
5. Auth, Data API, Storage, Realtime and project configuration.
6. A secret-name inventory and a secure process to restore secret values without writing them into source control.
7. Existing GitHub migrations and application source.
8. A restore into a separate destination, followed by login, RLS, Storage, Edge Function and application smoke tests.

The Supabase CLI `db dump` excludes managed `auth` and `storage` schemas by default, and the default dump does not contain data or custom roles. Use the documented separate role/schema/data steps; do not assume one dump file is complete.

## 5. No-computer path and recommended next route

Because the owner currently has only an iPhone, do not attempt to run terminal commands in a mobile browser or paste database passwords into third-party online SQL/terminal sites.

Preferred next route:
- Keep production unchanged.
- Use the phone only for dashboard inspection and the limited safe exports above.
- When a trusted computer or controlled cloud runner is available, execute the full CLI export and Storage object download into the private Dropbox backup workspace.
- Verify the archive hashes and restore it to a separate project/destination before treating the backup as complete.

A GitHub Actions or other cloud-runner approach may be designed later, but it must be private, use narrowly scoped secrets, write backup artifacts only to private storage, avoid logs containing credentials or personal data, and be tested for full restore. Do not install an unreviewed backup workflow or expose a service-role key just to avoid needing a computer.

## 6. Release gate

The service-specific booking migration remains blocked until all boxes are satisfied:

- [ ] Full database roles/schema/data export completed.
- [ ] Auth account recovery method confirmed.
- [ ] Storage object bytes downloaded and verified.
- [ ] Edge Function sources and configuration recorded.
- [ ] Secrets inventoried without exposing values.
- [ ] Backup stored outside the production project in private storage.
- [ ] Restore completed into a separate destination.
- [ ] Login, RLS, Storage, payments/webhooks and existing booking flows smoke-tested.
- [ ] Owner explicitly approves the isolated environment and any cost.

## 7. Current execution status

**No backup file has been created. No restore has been tested.** The Dropbox folders remain empty. No live database, Auth user, Storage object, Edge Function, secret, Cloudflare setting, GitHub production branch or deployment was changed while preparing this runbook.
