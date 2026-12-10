# TIMOVO BACKUP READINESS — VERIFIED ENVIRONMENT LIMITS AND SAFE RESTORE PATH
**Date:** 9 December 2026  
**Status:** Read-only environment assessment; no backup, restore, billing change or database mutation performed  
**Repository:** XpensiveMide/Timovo  
**Target branch:** feature/timovo-live-trip-map  
**Supabase project:** xgtqeoeuxlvqwyqyolki

## 1. Verified current environment

Read-only Supabase checks returned:
- Project name: Timovo.
- Project reference: xgtqeoeuxlvqwyqyolki.
- Project status: ACTIVE_HEALTHY.
- Region: eu-west-1.
- PostgreSQL version: 17.12.0.000.
- Organization plan: Free.
- Development branches: none.
- Recorded migration history: 38 migrations at the time of inspection.

No project, branch, database, bucket, secret, billing plan or production setting was changed.

## 2. What the current plan means

Supabase's current Backups documentation states:
- automatic daily database backups are provided on Pro, Team and Enterprise plans;
- Free projects are advised to export data with the Supabase CLI db dump command and keep off-site backups;
- database backups do not include actual Storage object files;
- database restore is an operation that makes the project inaccessible while it runs.

Supabase's Restore to a New Project documentation states that the clone feature is currently restricted to paid plans with physical backups enabled. The restored copy is database-focused; Storage objects/settings, Edge Functions, Auth settings/API keys, Realtime settings, extensions and other configuration require manual reconfiguration as applicable.

Official references:
- https://supabase.com/docs/guides/platform/backups
- https://supabase.com/docs/guides/platform/clone-project
- https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore
- https://supabase.com/docs/reference/cli/supabase-db-dump
- https://supabase.com/docs/guides/storage/management/download-objects

## 3. Why no full backup or restore was attempted now

The owner currently has an iPhone only. A proper CLI backup and restore workflow requires a computer environment with Supabase CLI, PostgreSQL client tools and Docker for the documented local workflow. It also requires secure handling of database credentials and exported user data.

It would be unsafe to:
- claim that GitHub source files are a database backup;
- call a schema-only export a full backup;
- assume a database dump contains Auth and Storage files;
- paste database passwords, service keys or private documents into chat or GitHub;
- restore over the live project;
- create a paid project/branch or change plan without a confirmed cost and explicit agreement.

Therefore no export, restore or test has been claimed as completed.

## 4. Critical CLI dump limitation

Supabase CLI db dump runs pg_dump with Supabase-managed schemas excluded by default, including auth and storage, as well as extension-managed schemas. Its default dump also does not include data or custom roles; the relevant explicit flags are needed for role-only and data-only exports.

This means a successful default command is not a complete TIMOVO recovery package. Auth identities/configuration, Storage bucket/object metadata and actual Storage object bytes need separate documented export and restore handling. Edge Functions, provider secrets/configuration, Realtime configuration and external payment-provider reconciliation also need separate preservation.

Do not improvise a full backup from a single SQL file.

## 5. No-cost path to a meaningful restore rehearsal

The safest cost-conscious path is a local isolated Supabase stack once the owner has a computer:
1. Keep the live project untouched.
2. Install supported Supabase CLI, Docker and PostgreSQL tools on the computer.
3. Create an encrypted, access-restricted backup workspace outside the Git repository.
4. Export database roles, schema and data using the current official CLI workflow and the correct connection string.
5. Separately export and account for Auth identities using a supported process.
6. Inventory Storage buckets, policies, object metadata and actual file bytes; download files securely.
7. Preserve Edge Function source and non-secret configuration; record secret names and environment mapping without copying secret values into Git.
8. Record Realtime publications/settings, Auth settings, redirect URLs, extensions and provider webhook configuration.
9. Restore the database into a local isolated Supabase environment first.
10. Restore/reconfigure Auth and Storage using supported procedures; do not assume database restore recreated those services.
11. Run schema, row-count, foreign-key, RLS, function, Auth sign-in and Storage access checks.
12. Apply proposed guest-booking migrations only to this isolated restored copy.
13. Run existing authenticated passenger/driver regression tests and the new guest identity/USSD tests.
14. Record gaps and repeat the restore until the recovery procedure is reliable.

A local restore is useful for migration rehearsal but is not a full hosted-project clone. It does not prove every hosted setting or provider integration has been recovered.

## 6. Minimum recovery evidence to collect

For each backup set, record:
- timestamp and source project reference;
- Git commit and migration-history version;
- database engine version;
- filenames, sizes and SHA-256 checksums;
- export completion status and errors;
- Auth user count and stable-ID reconciliation result;
- Storage bucket/object counts and byte-level verification result;
- Edge Function names/versions and configuration inventory;
- extension, RLS, grants, trigger and function comparison;
- restore timestamp, target environment and test outcomes;
- unresolved differences and the person who reviewed them.

Encrypt backup files at rest and in transit. Keep at least one copy outside the live Supabase project and outside the Git repository. Never upload private driver documents or production user exports to a public repository.

## 7. Hosted isolated environment option — not authorized or costed

A hosted Supabase development branch or new project may be useful later, but:
- this organization is currently on Free;
- no development branches currently exist;
- Supabase development branches can incur hourly compute and other usage charges;
- the create-branch operation applies migrations to a fresh branch database and does not carry production data over;
- a branch is therefore not a full copy of production data or a substitute for the backup/restore exercise.

Before any hosted environment is created, obtain the exact current cost quote, explain it, and get explicit approval. Do not create one merely because the user says “continue”.

## 8. Current gate decision

| Gate | Result |
|---|---|
| Confirm project identity and health | PASS — read-only |
| Confirm plan | PASS — Free |
| Confirm branch availability | PASS — no branches exist |
| Confirm current migration history | PASS — 38 entries observed |
| Full database export | NOT STARTED |
| Auth backup/recovery | NOT STARTED |
| Storage metadata and object bytes backup | NOT STARTED |
| Edge Function/configuration inventory backup | NOT STARTED |
| Off-site encrypted backup set | NOT STARTED |
| Restore into isolated environment | BLOCKED — computer/tooling and full backup not yet available |
| Guest-booking migration rehearsal | BLOCKED — restore gate not passed |

## 9. Decision

**Do not implement guest-booking DDL on the live Supabase project yet.**

Keep the guest-booking migration package as a design artifact. The next practical milestone is to prepare a computer-based backup workspace and complete the full backup inventory before touching schema. There is no reason to upgrade the Supabase plan or incur new charges just to continue documenting and designing safely.

**No production changes were made by this assessment.**
