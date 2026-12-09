# TIMOVO — Zero-Cost Backup Runbook
**Date:** 2026-12-09  
**Repository branch:** `feature/timovo-live-trip-map`  
**Purpose:** Protect TIMOVO without upgrading plans or creating paid infrastructure.

## 1. Cost and safety rules

- Budget for this procedure: **₦0**.
- Do not enable Cloudflare Workers Paid, R2, paid Supabase features, or any other billable service.
- Do not run destructive SQL, alter grants/RLS, rotate production credentials, or deploy application changes as part of backup work.
- Never put database passwords, service-role keys, access tokens, private documents, or raw user data in this public repository.
- A backup is not complete until the exported files are verified and a restore has succeeded in an isolated project.

## 2. Current verified position

- Dropbox folder `/TIMOVO-BACKUP-2026-12-08` and its five numbered subfolders exist.
- The folders are currently empty; no database dump, Auth export, or Storage archive has been placed there.
- Supabase is on the Free plan. A complete automated backup and a full binary PostgreSQL dump have not been produced by the connected tools.
- Cloudflare R2 is not enabled and Cloudflare Containers are unavailable on the current plan. Neither service was enabled or created.
- No restore test has been completed.
- Therefore **TIMOVO does not yet have a verified complete backup**.

## 3. What a complete backup must contain

| Area | Required evidence |
|---|---|
| Database | Schema, constraints, indexes, functions, triggers, policies, grants, and all required table data |
| Authentication | User records and supported Auth configuration, handled securely; never attempt to export password hashes or secrets through an unsafe route |
| Storage | Inventory of buckets, object paths, metadata, and the actual bytes of every required object |
| Configuration | Safe inventory of redirect URLs, enabled providers, Edge Function names/configuration, webhook configuration, and required environment-variable *names* |
| Recovery | Restore into a separate test project, then verify login, profiles, bookings, messaging, driver records, verification, and storage access |

A CSV of table rows is only a partial data copy. It is not a PostgreSQL backup and does not include the full database structure, Auth, or Storage bytes.

## 4. Zero-cost route — staged, not yet executed

### Stage A — Capture safe inventory
1. Record the Supabase project reference, region, plan, and current migration list.
2. Record public table names, row counts, RLS status, policies, functions, triggers, and bucket names.
3. Record configuration names and settings that do not expose secrets.
4. Save the inventory and date it in the Dropbox backup folder.

### Stage B — Export what the dashboard can safely provide
1. Use Supabase Dashboard exports only where the dashboard explicitly supports them.
2. If exporting table data as CSV, label each file **PARTIAL TABLE EXPORT — NOT A FULL BACKUP**.
3. Keep exports private in Dropbox; do not commit them to this public GitHub repository.
4. Do not treat a screenshot, row count, or schema query result as a backup.

### Stage C — Full logical backup
A full PostgreSQL logical dump generally requires a trusted PostgreSQL client such as `pg_dump`, a secure database connection, and enough local storage. The connected tools cannot currently run that export. Use a trusted computer or a carefully reviewed free execution environment only if it can be used without enabling paid billing and without exposing credentials. Do not paste database passwords or service-role keys into ChatGPT, GitHub, or ordinary chat messages.

### Stage D — Authentication and Storage
1. Use supported Supabase export/backup mechanisms for Auth; if none are available on the Free plan, document the limitation rather than extracting sensitive internals.
2. Download Storage objects through an authorized, secure method and verify the archive against an object inventory.
3. Keep private verification documents and user uploads encrypted and access-restricted.
4. Do not claim Auth or Storage is backed up until the actual records/objects have been safely exported and checked.

### Stage E — Restore test
1. Create or use a separate, isolated test project only when it can be done at no cost.
2. Restore database structure and data, then Auth and Storage using supported procedures.
3. Test representative workflows without contacting real users or triggering real payments.
4. Record errors, missing objects, and recovery time.
5. Do not call the backup verified until the restore passes.

## 5. Immediate next actions

- Keep the five Dropbox folders ready.
- Do not upload partial exports without clear labels and privacy checks.
- Obtain a complete database dump and Storage archive using a trusted environment before any risky migration or launch.
- Keep production unchanged until the backup and restore gates pass.

## 6. Launch gate

**BLOCKED:** complete database export, secure Auth recovery, Storage object archive, and isolated restore test are not yet evidenced. This is a protection gate, not a reason to delete, reset, or rebuild the existing TIMOVO project.


## 7. Live project and current Supabase backup capability check (2026-12-09)

A read-only check of the connected Supabase project confirmed:
- Project: `Timovo` (`xgtqeoeuxlvqwyqyolki`)
- Region: `eu-west-1`
- Database engine: PostgreSQL 17
- Project status at check time: `ACTIVE_HEALTHY`
- Organization plan at check time: **Free** (`tier_free`)

The current Supabase Database Backups documentation states that scheduled daily backups are provided for Pro, Team and Enterprise projects. It recommends that Free-tier projects regularly export their data with the Supabase CLI `db dump` command and keep off-site backups. The same documentation explicitly warns that database backups do **not** include Storage API object bytes. See:
- [Supabase Database Backups](https://supabase.com/docs/guides/platform/backups)
- [Supabase CLI local development workflow](https://supabase.com/docs/guides/local-development/cli-workflows)

### What this confirms — and what it does not

- The current Free plan does not provide the documented scheduled daily backup entitlement.
- The project is currently reachable and healthy; that is not backup evidence.
- The connected Supabase toolset can inspect project metadata, schemas, migrations, SQL, functions and logs, but it has no exposed operation that produces and downloads a complete `pg_dump` archive, exports all Auth state, or downloads every Storage object's bytes as an archive.
- SQL query results, schema listings, generated TypeScript types, and CSV exports are not substitutes for a complete logical backup.
- The Supabase CLI workflow requires a command-capable trusted environment. The documented local workflow uses a CLI and Docker-compatible runtime; a phone-only browser session does not provide that verified environment.
- Do not attempt to reconstruct Auth backups by copying internal tables through ad hoc SQL. Use a supported, reviewed export/restore route.
- Storage requires a separate object-byte archive and a manifest/checksum verification; a database dump alone is incomplete.

### Current recovery decision

**BLOCKED — no backup or restore was executed during this check.** No subscription was changed, no new project/branch was created, no SQL was run, and no user data or files were exported.

Because the owner currently has only an iPhone and the project is on the Free plan, the safe zero-cost path requires access to a trusted computer with the Supabase CLI and Docker-compatible runtime, plus a secure method to archive Storage objects and verify Auth recovery. If no such environment is available, leave the recovery gate blocked. Do not substitute screenshots, partial CSVs, an unverified online shell, or credentials pasted into chat.

This read-only check does not authorize any production modification. The next recovery session should begin by arranging a trusted computer/environment and then follow the official Supabase backup/restore guidance, keeping all credentials local and private.
