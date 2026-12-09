# TIMOVO Backup Recovery Execution Plan and Verified Dropbox Inventory

**Date:** 2026-12-09  
**Repository branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Review type:** Read-only Dropbox inventory and recovery planning  
**Status:** Backup not yet complete; do not apply database migrations or release changes.

## 1. Verified Dropbox inventory

The Dropbox folder `/TIMOVO-BACKUP-2026-12-08` exists. It contains five empty subfolders at the time of this inspection:

| Folder | Current contents |
|---|---|
| `01-DATABASE` | Empty |
| `02-AUTHENTICATION` | Empty |
| `03-STORAGE-FILES` | Empty |
| `04-CONFIGURATION` | Empty |
| `05-RESTORE-TESTS` | Empty |

Each folder was listed directly and returned zero entries with no further pages. The root contains the five folders and no backup artifacts were present in them. This corrects any ambiguity between “backup folder structure exists” and “backup has been completed”: **the folder structure exists, but no backup payloads are present**.

No Dropbox files were uploaded, moved, copied, deleted or shared during this inspection.

## 2. Required backup components

A usable recovery set must include all of the following, with timestamps, project identity, checksums where possible, and a manifest.

### A. Database
- Full schema and data dump for the application database.
- Migration ledger, including all 39 hosted migration records and source files.
- Extensions, custom types, functions, triggers, policies, grants, sequences, views and storage metadata.
- Relevant database settings and publication configuration.
- A separately documented list of objects that are managed by Supabase and cannot be restored as ordinary application SQL.
- Encrypted storage of the dump; never place credentials or secrets in the same public repository.

### B. Authentication
- Auth users and identity/account mapping, using a supported export/recovery method.
- User metadata required by the app, without exposing password hashes or authentication secrets in an ordinary backup folder.
- Auth provider settings, redirect URLs, email templates and MFA configuration records where supported.
- Clear statement of what cannot be exported/restored and the recovery implications.

### C. Storage
- Inventory of every bucket, visibility, limits, MIME rules and policies.
- Actual object bytes for every bucket, not just object metadata.
- Object path, MIME type, size, checksum and related record mapping.
- Private document access must remain private; do not create public links as a backup shortcut.

### D. Configuration and deployment
- Supabase project region/identifier and non-secret configuration inventory.
- Edge Function source, deployment configuration and required secret *names*.
- Cloudflare Pages project/branch/build configuration.
- Git commit IDs and environment separation.
- Paystack webhook configuration and provider integration notes, without copying secret values into GitHub or Dropbox.
- External provider and domain/DNS configuration required for recovery.

### E. Restore tests
- Restore into a disposable, isolated project.
- Verify schema, row counts, key relationships, RLS and grants.
- Verify Auth identity linkage and sign-in recovery strategy.
- Verify Storage object counts and checksums.
- Verify Edge Function deployment and payment webhook in test mode.
- Run customer, driver, admin, booking, offer, trip, messaging and payment regression tests.
- Record failures, corrective actions, and a final restore sign-off.

## 3. Recommended execution order

1. Freeze schema-changing work and production releases.
2. Capture the current Git commit and hosted migration ledger.
3. Obtain a database export using a trusted computer and supported Supabase tooling or an approved managed backup route.
4. Export Auth using a supported method and document limitations.
5. Download all Storage objects and generate a manifest/checksum file.
6. Record Supabase, Cloudflare and payment-provider configuration without exporting secret values into ordinary files.
7. Place encrypted artifacts in the matching Dropbox folders.
8. Verify every uploaded file by metadata, size and checksum.
9. Restore into an explicitly approved disposable environment.
10. Run acceptance/regression tests and document restore sign-off.
11. Only then prepare a separate migration/release approval.

## 4. Cost and access safeguards

- Do not create a paid Supabase branch/project without explicit cost approval.
- A previously quoted Supabase development branch cost was US$0.01344/hour; this is a prior quote, not a guaranteed current price.
- Do not expose the service-role key, database password, Paystack secret key, webhook secret, or private Auth exports in GitHub, a public bucket, screenshots or ordinary chat.
- Do not weaken RLS or use anonymous access to work around missing export capability.
- Do not run hosted SQL migrations from a phone or without a verified restore.
- A GitHub copy of migration source is not a backup of live customer data, Auth identities or Storage object bytes.

## 5. Phone-only limitation and practical next step

The user currently has an iPhone and no computer. A phone can review documents and manage repository files, but it is not a safe substitute for a controlled full database/Auth/Storage export and restore workflow.

Until a trusted computer or supported managed backup/export path is available:
- continue read-only audits and documentation;
- keep all changes on the feature branch;
- do not apply vehicle/fleet schema migrations;
- do not create an owner/fleet dashboard that appears operational before its backend exists;
- do not claim a full backup or restore has been completed.

When a computer becomes available, use a dedicated recovery workspace with encrypted local storage, restricted access and a written restore checklist. Never ask the user to paste secrets into chat.

## 6. Current release gate

**Not passed:** database backup, Auth backup, Storage object backup, and successful restore test.

Consequently, vehicle ownership, driver access, booking-bound vehicle assignment, passenger approval, and owner/fleet dashboard database implementation remain blocked from production mutation. The next safe engineering work may continue as read-only compatibility analysis or review-only proposals, but not as live schema changes.

## 7. Explicit non-actions

This inventory did not create, edit, upload, move, copy, delete or share Dropbox content. It did not change Supabase, Cloudflare, GitHub application code, payment settings, Auth, Storage or production deployment.

## Related documents

- [Recovery workspace and restore checklist](TIMOVO-RECOVERY-WORKSPACE-BACKUP-MANIFEST-AND-RESTORE-TEST-CHECKLIST-2026-12-09.md)
- [Backup readiness assessment](TIMOVO-BACKUP-READINESS-VERIFIED-ENVIRONMENT-LIMITS-AND-RESTORE-PATH-2026-12-09.md)
- [Owner/fleet dashboard integration map](TIMOVO-OWNER-FLEET-DASHBOARD-FRONTEND-INTEGRATION-AND-ROLE-ACCESS-MAP-2026-12-09.md)
- [Canonical fleet ownership architecture](TIMOVO-CANONICAL-FLEET-VEHICLE-OWNERSHIP-AND-SHARED-DRIVER-ACCESS-ARCHITECTURE-2026-12-09.md)
