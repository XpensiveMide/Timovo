# TIMOVO — Data recoverability, migration provenance and backup evidence recheck

**Date:** 8 December 2026  
**Supabase project:** `xgtqeoeuxlvqwyqyolki` (Timovo, eu-west-1)  
**Repository:** `XpensiveMide/Timovo`  
**Branch inspected:** `feature/timovo-live-trip-map`  
**Scope:** Read-only recheck of live migration history, repository tree, Storage bucket/object inventory and existing backup evidence.  
**Change status:** No production or development database changes, Storage mutations, deployments or user-data modifications.

## Executive decision

**PHASE 0 REMAINS BLOCKED.** The live Supabase project is healthy, but the checked-in branch does not contain the original SQL for the complete live migration history. There is no verified database-and-Storage backup artifact or isolated restore result in the evidence available to this review.

Do not apply production schema changes, merge the repair branch, activate live payments or launch public rides until the recovery gate is satisfied.

## 1. Live database and migration history

- Supabase project status: `ACTIVE_HEALTHY`.
- PostgreSQL: 17.12.
- Region: `eu-west-1`.
- Supabase migration listing returned **39 applied migration records**.
- Latest record: `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation`.

The migration listing contains version/name metadata. It is not the SQL source and cannot independently recreate the database.

The live migration history is recorded in the prior report:
`docs/LIVE-MIGRATION-PROVENANCE-AND-REPRODUCIBILITY-AUDIT-2026-12-07.md`.

## 2. Repository source inventory

The current feature-branch Git tree was enumerated (121 paths). It contains:
- `supabase/drafts/20261207_trip_voice_notes.sql` — one draft SQL file, explicitly marked draft-only.
- Documentation about migration provenance and release readiness.
- No `supabase/migrations/` directory and no checked-in set of the 39 original migration SQL files.

A GitHub commit search for the phrase `supabase migrations` returned no matching commits. This search is not exhaustive proof that no original source exists in another branch, local workstation, backup or differently named commit.

**Conclusion:** the current checked-in branch is not a reproducible migration source for the live database. Do not manufacture historical SQL from migration names or today's schema. Recover authoritative files from the original development computer, deleted-file history, deployment artifacts or a trusted backup, then compare every version and checksum.

## 3. Current Storage inventory

Read-only live Storage metadata:

| Bucket | Visibility | Object count | Recorded bytes | Limits |
|---|---|---:|---:|---|
| `driver-documents` | Private | 0 | 0 | No bucket-level size/MIME limit |
| `profile-photos` | Public | 1 | 624,068 | 5 MiB; JPEG, PNG, WebP |

This query reads Storage catalogue metadata only. It does not download or checksum file bytes. The one public profile photo is not included in a normal Postgres logical dump. The private bucket must remain in the backup manifest even though the current object count is zero.

No object was downloaded, uploaded, deleted, moved or changed.

## 4. Backup and restore evidence

The repository's `docs/FREE-TIER-BACKUP-EXECUTION-RUNBOOK.md` is a procedure, not evidence of execution. It states that no database dump, Storage archive, encrypted offsite copy or isolated restore rehearsal has been produced by that workflow.

This review cannot inspect the user's computer, external drives or private cloud storage. Therefore the correct statement is **no backup artifact or restore evidence was available to verify here**; this is not proof that no private copy exists elsewhere.

No backup command was run and no database or Storage export was created during this recheck.

## 5. Recovery risks

1. **Migration drift / irreproducibility:** the 39 live migration versions cannot be recreated from the current checked-in SQL files.
2. **Data-only backup is incomplete:** database logical dumps do not contain Storage object bytes or automatically reproduce Auth, Edge Function configuration/secrets, Realtime publication settings, Cloudflare Pages settings or payment-provider credentials.
3. **Single photo object needs byte-level protection:** catalogue metadata is not a file backup; verify downloaded bytes with checksums.
4. **Private documents require confidentiality:** preserve the private bucket and encrypt any downloaded identity/vehicle documents. Never commit them to GitHub or share them in chat.
5. **Restore not proven:** a backup is not accepted until restored in an isolated disposable environment and checked.

## 6. Required Phase 0 completion sequence

1. Preserve current Git branch heads and export the exact live migration metadata.
2. Recover the exact original SQL for all 39 migrations. Create a version-by-version manifest: recovered, missing, ambiguous or mismatched. Do not guess.
3. On a trusted computer, use the installed Supabase CLI's current help and official instructions to export roles, schema and data into a private directory outside the repository.
4. Separately list and download every Storage object, preserve bucket/path structure, compare object counts and bytes, and create SHA-256 checksums.
5. Record non-secret configuration metadata: Auth settings, bucket visibility/limits/policies, Realtime publication, Edge Function source/version/JWT settings, Cloudflare Pages branch/build configuration, and secret names/owners only.
6. Encrypt the backup and store an independent offsite copy. Keep recovery keys separate.
7. Restore into a disposable local or otherwise isolated environment, never production. Validate schema, migration state, row counts, relationships, RLS, grants, functions, triggers, Storage bytes and application workflows.
8. Record successful restore evidence and rehearse the recovery steps before approving any live schema repair.

The current runbook describes the free-tier-compatible workflow and CLI v3 targeting caveats. A trusted laptop/desktop with Docker Desktop and Supabase CLI is required; an iPhone alone is not a reliable substitute for a full database and Storage export.

## 7. Release gate

**NO-GO** remains in force until all of the following are evidenced:
- exact migration source recovered or an explicitly approved baseline strategy documented;
- full database export completed and checksummed;
- Storage object bytes exported and checksummed;
- encrypted offsite copy verified;
- isolated restore succeeds;
- post-restore security and application regression checks pass.

No production migration, data change, account change, Storage mutation, Edge Function deployment, Cloudflare deployment, live payment or public launch was performed during this audit.
