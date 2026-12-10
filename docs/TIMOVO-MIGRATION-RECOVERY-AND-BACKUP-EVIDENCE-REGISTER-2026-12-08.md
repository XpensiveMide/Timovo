# TIMOVO — Migration Recovery and Backup Evidence Register

**Checked:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `Timovo` (`xgtqeoeuxlvqwyqyolki`)  
**Region / engine:** `eu-west-1` / PostgreSQL 17.12  
**Scope:** Read-only recovery-source and backup-evidence assessment. This document records findings and a controlled recovery plan; it is not a database backup.

## 1. Executive decision

<aside>
**PHASE 0: BLOCKED — MIGRATION SOURCE NOT RECOVERED; BACKUP NOT EXECUTED OR RESTORE-TESTED.**
</aside>

The live Supabase migration ledger contains 39 applied version/name records. The checked GitHub repository branches do not contain the original SQL files for those migrations. The repository contains one draft SQL file, which is not an applied migration source.

The Supabase organisation is on the Free plan. Current Supabase backup documentation states that Free projects do not receive automatic daily database backups. A manual database export, separate Storage-object archive, encrypted offsite copy and isolated restore rehearsal remain necessary.

The available connected tools can inspect database metadata and execute read-only SQL, but do not provide the required binary database dump and complete Storage-object download/archive workflow. No backup was created during this assessment.

**Do not apply production migrations, reset or overwrite the migration ledger, merge/deploy the development branch, activate live payments, or open public dispatch based on this document.**

## 2. Live project identity and state

| Item | Verified value |
|---|---|
| Project name | Timovo |
| Project ref | `xgtqeoeuxlvqwyqyolki` |
| Region | `eu-west-1` |
| Status | `ACTIVE_HEALTHY` |
| PostgreSQL | 17.12 |
| Organisation plan | Free |
| Applied migration records | 39 |
| Latest migration | `20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation` |
| Supabase development branches | None returned |
| Production data/schema mutation during this check | None |

The migration ledger was checked through both the Supabase migration listing and a read-only query of `supabase_migrations.schema_migrations`. Both returned the same 39 version/name records.

## 3. Migration source recovery search

### Sources checked

| Source | Result | Interpretation |
|---|---|---|
| `feature/timovo-live-trip-map` recursive Git tree | No `supabase/migrations/` directory | Original applied SQL not present in this branch tree |
| `main` recursive Git tree | Five paths; no migration directory | No applied migration source in production branch snapshot |
| `pre-hardening-backup-2026-12-07` | Same head commit as `main`; five paths | Code reference only; not a database or migration archive |
| GitHub path history for `supabase/migrations` | Zero commits returned | No path-specific migration history found |
| `supabase/` in feature branch | `drafts/20261207_trip_voice_notes.sql` only | Draft proposal; not one of the 39 applied migrations |
| Existing recovery/provenance audit documents | Prior reports consistently state source not recovered | Useful evidence; not original SQL |

This search covers the connected GitHub repository and visible branches. It cannot inspect the user's computer, unpushed local Git objects, another private repository, external drives, personal cloud storage or deployment artifacts not connected here.

### Recovery source priority

1. Original development computer: local repository, `.git/objects`, reflogs, stashes, unpushed branches and local Supabase folders.
2. Other private repositories, forks or collaborator copies used to author the migrations.
3. Trusted CI artifacts, deployment archives or encrypted source backups.
4. External encrypted archives and old workstation backups.

For every recovered file, preserve its original bytes and metadata before inspection. Record source location, Git commit if known, filename, version, migration name, SHA-256 checksum and reviewer. Compare exact version/name and contents against the live ledger and known schema changes.

Do not fabricate historical migration files from migration names, current database schema, application behaviour or draft SQL. Do not mark a file recovered merely because its name matches.

## 4. Migration recovery register

**Status legend:** `NOT RECOVERED FROM VERIFIED REPOSITORY SOURCES` means the exact SQL was not found in the inspected GitHub repository branches. It does not mean the file is proven lost everywhere.

| # | Version | Live migration name | Source status |
|---:|---|---|---|
| 1 | `20261206080843` | `restrict_internal_trigger_function_execution` | Not recovered from verified repo sources |
| 2 | `20261206080852` | `allow_approved_available_drivers_to_view_pending_bookings` | Not recovered from verified repo sources |
| 3 | `20261206080953` | `secure_driver_offer_acceptance` | Not recovered from verified repo sources |
| 4 | `20261206081014` | `correct_customer_acceptance_of_driver_offers` | Not recovered from verified repo sources |
| 5 | `20261206081056` | `protect_driver_verification_and_availability_fields` | Not recovered from verified repo sources |
| 6 | `20261206081117` | `prevent_duplicate_driver_offers_and_add_safe_availability_control` | Not recovered from verified repo sources |
| 7 | `20261206081124` | `permit_only_validated_driver_availability_rpc` | Not recovered from verified repo sources |
| 8 | `20261206081233` | `allow_offer_acceptance_to_reserve_driver` | Not recovered from verified repo sources |
| 9 | `20261206081251` | `remove_duplicate_driver_offer_index` | Not recovered from verified repo sources |
| 10 | `20261206081307` | `clear_stale_offers_after_driver_assignment` | Not recovered from verified repo sources |
| 11 | `20261206081416` | `add_timovo_booking_and_dispatch_indexes` | Not recovered from verified repo sources |
| 12 | `20261206192103` | `remove_duplicate_offer_index_add_booking_driver_index` | Not recovered from verified repo sources |
| 13 | `20261207085410` | `optimize_timovo_rls_policies` | Not recovered from verified repo sources |
| 14 | `20261207085444` | `tighten_driver_table_grants` | Not recovered from verified repo sources |
| 15 | `20261207085458` | `apply_least_privilege_public_table_grants` | Not recovered from verified repo sources |
| 16 | `20261207085625` | `secure_admin_lookup_and_driver_offer_creation` | Not recovered from verified repo sources |
| 17 | `20261207085716` | `enable_realtime_for_timovo_bookings_and_offers` | Not recovered from verified repo sources |
| 18 | `20261207093803` | `national_service_area_foundation` | Not recovered from verified repo sources |
| 19 | `20261207094017` | `enforce_national_dispatch_location_matching` | Not recovered from verified repo sources |
| 20 | `20261207102243` | `add_secure_driver_trip_lifecycle` | Not recovered from verified repo sources |
| 21 | `20261207102542` | `add_customer_pending_booking_cancellation` | Not recovered from verified repo sources |
| 22 | `20261207102746` | `add_timovo_user_notifications` | Not recovered from verified repo sources |
| 23 | `20261207105827` | `safer_pre_trip_cancellation` | Not recovered from verified repo sources |
| 24 | `20261207110050` | `remove_legacy_pending_cancel_overload` | Not recovered from verified repo sources |
| 25 | `20261207114915` | `driver_document_verification_workflow` | Not recovered from verified repo sources |
| 26 | `20261207114927` | `notify_driver_document_reviews` | Not recovered from verified repo sources |
| 27 | `20261207115009` | `lock_uploaded_driver_documents` | Not recovered from verified repo sources |
| 28 | `20261207115113` | `secure_assigned_driver_identity` | Not recovered from verified repo sources |
| 29 | `20261207115252` | `trip_safety_reports_and_admin_review` | Not recovered from verified repo sources |
| 30 | `20261207115303` | `notify_safety_report_receipt_and_admins` | Not recovered from verified repo sources |
| 31 | `20261207115540` | `verified_two_way_trip_ratings` | Not recovered from verified repo sources |
| 32 | `20261207115730` | `trip_reputation_summary_functions` | Not recovered from verified repo sources |
| 33 | `20261207120208` | `timovo_account_profile_and_photo_storage` | Not recovered from verified repo sources |
| 34 | `20261207120509` | `safe_trip_counterpart_profile_rpc` | Not recovered from verified repo sources |
| 35 | `20261207120612` | `timovo_message_policy_and_fk_index_tuning` | Not recovered from verified repo sources |
| 36 | `20261207120639` | `lock_profile_role_and_system_fields` | Not recovered from verified repo sources |
| 37 | `20261207120908` | `restrict_driver_booking_visibility_to_active_service_area` | Not recovered from verified repo sources |
| 38 | `20261207121038` | `serialize_timovo_offer_acceptance_and_offer_submission` | Not recovered from verified repo sources |
| 39 | `20261207121935` | `add_fare_snapshot_and_secure_payment_attempt_foundation` | Not recovered from verified repo sources |

**Register result:** 39 live ledger entries; 0 exact original migration SQL files recovered from the verified repository branches in this assessment. No missing source file has been recreated or applied.

## 5. Current Storage inventory

A read-only query of Storage bucket metadata and object counts returned:

| Bucket | Visibility | Objects | Size metadata | File limit | MIME allowlist |
|---|---|---:|---|---:|---|
| `driver-documents` | Private | 0 | 0 objects with size metadata | None set | None set |
| `profile-photos` | Public | 1 | Present | 5 MiB | JPEG, PNG, WebP |

This is a catalogue snapshot only. It does not export, download or checksum object bytes. The one public profile photo must still be included in the archive manifest. The private bucket must remain in the manifest even when its current object count is zero.

A normal database logical dump does not contain Storage object bytes. Database backup and Storage backup must be separate workstreams.

## 6. Backup evidence register

| Required evidence | Current status | Completion proof |
|---|---|---|
| Supabase plan and backup policy reviewed | Verified: organisation Free plan | Project/organisation metadata and current official Supabase backup docs |
| Automatic daily backup available | Not available on Free plan per current Supabase docs | Not applicable |
| Manual database roles dump | Not executed | Private file, non-zero size, SHA-256 |
| Manual database schema dump | Not executed | Private file, non-zero size, SHA-256 |
| Manual database data dump | Not executed | Private file, non-zero size, SHA-256 |
| Storage bucket/object inventory | Metadata inventory checked; export incomplete | Complete paginated manifest |
| Storage object bytes | Not exported | Downloaded archive and per-object SHA-256 |
| Auth recovery coverage | Not exported or restore-tested | Approved recovery procedure and privacy-safe verification |
| Edge Function source/configuration | Names and versions were inventoried previously; no complete archive verified here | Source files, runtime settings and secret-name inventory |
| Realtime/Auth/platform configuration | Not fully archived | Non-secret settings manifest |
| Encrypted offsite copy | Not verified | Two independent encrypted copies and key custody record |
| Isolated restore | Not executed | Restore logs, timings, validation results |
| Post-restore application/security tests | Not executed | Completed test evidence workbook |

### Important backup coverage limitations

- Supabase database logical exports do not include Storage object bytes.
- Auth users and credentials need a separately designed, privacy-safe recovery process; never publish password hashes, tokens or identity data.
- Edge Function source does not include secret values. Record secret names and owners, then restore values securely through the approved secret manager/dashboard.
- Cloudflare Pages settings, domains, deployment configuration, payment-provider settings and webhook secrets require separate non-secret configuration records and secure secret recovery.
- A GitHub code branch is not a database backup.
- A migration ledger is not the original migration SQL and is not a data backup.
- A successful dump is not accepted until it has been restored into an isolated environment and validated.

## 7. Safe manual backup route

The current Free-plan-compatible runbook is:
`docs/FREE-TIER-BACKUP-EXECUTION-RUNBOOK.md`.

It requires a trusted laptop/desktop with Docker and the current Supabase CLI. It describes:
1. privately obtaining the database connection string;
2. creating separate roles, schema and data exports;
3. inventorying and downloading Storage objects separately;
4. recording configuration metadata without secret values;
5. encrypting the backup outside the repository and storing an offsite copy;
6. restoring only into a disposable local environment;
7. validating schema, roles, grants, RLS, functions, triggers, Storage objects and application flows.

The CLI version and exact syntax must be checked against the installed CLI's current help. Never paste database passwords, access tokens, service-role keys, private driver documents or payment secrets into ChatGPT, GitHub, a screenshot or a shared document.

**Execution constraint:** the connected tools in this assessment do not expose a verified binary database dump or bulk Storage-object archive/download operation. The backup must be performed from the trusted computer described in the runbook. No claim is made that this has been completed.

## 8. Required recovery and backup sequence

### Gate A — recover source
- Search original development computer and local Git object database.
- Search other private repositories/forks and trusted collaborator copies.
- Search trusted CI artifacts and external archives.
- Preserve each recovered original file unchanged.
- Build a 39-row file manifest with exact version, name, source, checksum and review status.
- Mark files as `RECOVERED_EXACT`, `MISSING`, `AMBIGUOUS` or `MISMATCHED`.
- Do not invent historical SQL.

### Gate B — create independent backup
- Use the existing Free-tier runbook on a trusted laptop/desktop.
- Export roles, schema and data to a private directory outside Git.
- Export every Storage object separately.
- Record file sizes, counts, UTC timestamp, project ref, CLI version and SHA-256.
- Encrypt and store an independent offsite copy.
- Keep recovery keys separately.
- Keep private documents and database dumps out of GitHub.

### Gate C — restore in isolation
- Use disposable local Supabase/PostgreSQL, not production and not a paid hosted branch unless separately cost-approved.
- Inspect target default privileges before restore.
- Restore schema/data and required roles carefully.
- Restore Storage objects separately and verify paths, sizes, MIME types and checksums.
- Compare tables, constraints, indexes, policies, grants, functions, triggers and extensions.
- Validate Auth recovery, application flows and RLS with synthetic identities.
- Record restore duration, failures, missing objects and corrective actions.

### Gate D — release decision
Phase 0 can only be considered passed when:
- exact migration source is recovered, or an explicitly reviewed and approved baseline strategy is documented without misrepresenting history;
- database dump is complete and checksum-verified;
- Storage archive is complete and checksum-verified;
- encrypted offsite copies are verified;
- isolated restore succeeds;
- application and security regression tests pass;
- responsible reviewers sign the evidence register.

A successful backup/restore does not itself authorize production migrations, deployment, live payments or public rides. Those require separate release approval.

## 9. Immediate next action and user-side requirement

The next practical action for source recovery is access to the original development computer or any trusted archive where the migration folder may still exist. The connected repository and Supabase tools cannot inspect local files on that computer.

The next practical action for the backup is to use a trusted laptop/desktop and the existing `FREE-TIER-BACKUP-EXECUTION-RUNBOOK.md`. Do not share credentials or backup contents in this chat. Once the user has produced the export privately, only non-sensitive metadata (filenames, byte sizes, checksums, export timestamp, object counts) should be used to update this evidence register.

## 10. Change and safety record

- GitHub repository change: this evidence register only.
- Supabase SQL used: read-only SELECT statements for migration and Storage metadata.
- Supabase migrations applied: 0.
- Production tables or rows changed: 0.
- Storage objects changed: 0.
- Auth users or settings changed: 0.
- Edge Functions deployed or changed: 0.
- Supabase projects/branches created: 0.
- Cloudflare settings/deployments changed: 0.
- Paid services or plan upgrades initiated: 0.

**Final status: MIGRATION SOURCE NOT RECOVERED FROM VERIFIED REPOSITORY SOURCES; DATABASE/STORAGE BACKUP NOT EXECUTED; ISOLATED RESTORE NOT TESTED; PHASE 0 BLOCKED.**


## 11. Follow-up repository tree verification (2026-12-09)

A fresh GitHub Contents API inspection of the exact feature branch confirms the current top-level repository contains a `supabase/` directory, but that directory contains only `drafts/`. The `supabase/drafts/` directory contains exactly one SQL file:

`supabase/drafts/20261207_trip_voice_notes.sql`

No `supabase/migrations/` directory or timestamped applied migration SQL files were present in the inspected branch tree.

The draft file is explicitly labelled **DRAFT ONLY** and says not to apply it to production until a verified database backup/restore path exists. Its content proposes a new `public.trip_message_attachments` table, RLS policies and a private `trip-audio` Storage bucket. It is not one of the 39 applied migrations and must not be treated as historical schema source.

### Handling rule for the voice-note SQL draft

- Preserve the file as a draft; do not run it in production or use it to reconstruct migration history.
- Before any future use, review its table grants, participant access, object-path validation, MIME/content validation, deletion rules, bucket conflict-update behaviour and mobile browser compatibility in an isolated environment.
- The draft's own warning and the project recovery gate take precedence: no application until full backup and isolated restore are verified and the feature is separately approved.

This follow-up confirms the earlier repository-search conclusion; it does not prove that original migrations are absent from the user's local computer, another repository, collaborator archive or external backup.

**Follow-up status:** repository tree rechecked read-only; one non-applied SQL draft identified; no SQL executed, no production data/schema/Storage changed, no backup exported, no restore run.
