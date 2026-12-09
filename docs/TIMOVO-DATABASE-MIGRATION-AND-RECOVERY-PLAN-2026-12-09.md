# TIMOVO DATABASE MIGRATION AND RECOVERY PLAN
**Date:** 9 December 2026  
**Status:** Proposed engineering control — not executed or approved for production  
**Repository:** XpensiveMide/Timovo  
**Development branch:** feature/timovo-live-trip-map  
**Supabase project:** xgtqeoeuxlvqwyqyolki  
**Principle:** Preserve existing users and operational history; upgrade, do not destroy.

## 1. Purpose

This plan defines how TIMOVO should change its Supabase database and related data services safely. It is designed to protect existing Auth users and stable IDs; profiles, roles, driver verification and admin membership; bookings, offers, messages, notifications and trip records; payment attempts and financial history; safety reports, complaints, reviews and audit evidence; driver documents, vehicle images and Storage files; and database functions, triggers, RLS policies, grants, buckets and Edge Function configuration.

A successful code commit or schema export alone is not proof that the platform can be recovered.

## 2. Current recovery constraints

The application depends on Supabase Auth, PostgreSQL, Storage, Realtime and Edge Functions. The repository is not a complete copy of those services.

- A Git backup preserves tracked source code, not live database records.
- A schema-only SQL dump does not preserve user and booking data.
- Supabase CLI database dumps exclude managed Auth and Storage schemas by default; those services need separately designed exports and recovery procedures.
- Storage metadata and actual file bytes are different things. Both must be accounted for.
- Payment-provider records and secret keys are not replaced by a database backup. Provider reconciliation and secure secret custody are separate recovery tasks.
- A backup is not proven until it has been restored into an isolated environment and checked.

The project owner currently works from an iPhone and plans to obtain a computer. Do not attempt a risky full backup, claim a complete recovery point, or run complex destructive migrations from a mobile-only workflow without appropriate tooling.

## 3. Data preservation inventory

### Identity and access
- Supabase Auth users, stable user IDs, confirmation state and relevant provider identity metadata.
- Profiles and role fields.
- Admin membership.
- Auth triggers, hooks, redirect configuration, and password/session settings that can be exported or recorded safely.

### Marketplace and trip operations
- Bookings, driver offers, driver availability/location records, vehicles, service-city configuration and booking-related RPCs.
- Messages, notifications, ratings/reviews and participant relationships.
- Safety reports, evidence and admin review history.

### Payments and financial records
- Payment attempts, provider references, booking fare snapshots, status transitions and webhook processing records.
- Reconciliation evidence and refund records, when implemented.
- Never modify or delete financial history merely to make a new schema fit.

### Verification and files
- Driver verification records and document metadata.
- Private Storage buckets and object bytes.
- Public profile images and other media.
- Object paths, ownership, MIME types, timestamps and access policies.

### Platform configuration
- Tables, columns, constraints, indexes, sequences, views, triggers, functions, extensions, RLS policies, grants and default privileges.
- Edge Function source/configuration and bucket settings.
- Environment variable names and environment mapping; never place secret values in Git or this document.

## 4. Backup package requirements

Each recovery component needs a timestamp, environment, version, checksum where practical, and access restrictions.

| Component | Required backup or record | Validation |
|---|---|---|
| PostgreSQL schema | Schema, functions, triggers, policies, grants, extensions and constraints | Restore and compare schema |
| PostgreSQL data | Logical data dump with sequence state and relationships | Restore and compare counts/checks |
| Auth | Supported export of user identities and required metadata | Verify stable user IDs and login recovery |
| Storage metadata | Bucket/object inventory, paths, owners and metadata | Compare object inventory |
| Storage bytes | Actual file contents from required buckets | Sample and full integrity checks |
| Edge Functions | Source, configuration and deployment inventory | Deploy to isolated project |
| App source | Git repository and commit references | Clone and build/test |
| Runtime settings | Non-secret configuration inventory | Compare environment mapping |
| Secrets | Securely stored separately in an approved secrets manager | Confirm owner-controlled recovery; never print values |
| Payment provider | Transaction/reference reconciliation export or procedure | Reconcile with provider records |

Encrypt backup files at rest and in transit. Restrict access to the smallest necessary group. Maintain a separate copy from the live project. Never store private identity documents or production data in a public repository.

## 5. Backup schedule and recovery objectives

The owner must approve the schedule after considering actual activity and available tooling.

Suggested starting controls for a future pilot:
- Database logical backup before every production migration and at an approved recurring interval.
- Auth and Storage inventory/backup aligned with database recovery points, with separate procedures.
- Source code preserved through version-controlled commits and protected branch history.
- Payment reconciliation reviewed daily during active payment operations, alongside provider-side records.
- Restore rehearsal before launch, after major architecture changes and at a recurring interval.

Proposed targets, not current guarantees:
- Recovery point objective (RPO): aim for no more than 24 hours of data loss for routine operational records once automated backups are genuinely established.
- Recovery time objective (RTO): define and test a recovery window with the actual team and hosting plan before publishing any promise.
- Critical in-flight payment and trip records may require tighter recovery and reconciliation procedures.

A backup frequency does not automatically guarantee the RPO. Confirm the actual backup timestamp, coverage and successful completion.

## 6. Restore rehearsal — mandatory before risky migrations

Restore into a separate, isolated Supabase project. Never test restoration by overwriting the live project.

### Restore sequence
1. Create an isolated recovery project with compatible PostgreSQL/Supabase capabilities.
2. Record project identity, region, database version, extensions and configuration.
3. Restore schema and dependencies in a documented order.
4. Restore application data and sequence values.
5. Restore Auth identities using a supported, documented procedure while preserving stable user IDs and references.
6. Restore Storage buckets, metadata, policies and file bytes using a supported procedure.
7. Restore/redeploy Edge Functions and non-secret configuration.
8. Reintroduce secrets through secure settings, never source files.
9. Reconcile external payment-provider records without issuing live charges or refunds.
10. Run application and security tests against the isolated project.
11. Record differences, missing objects, failures and corrective actions.

### Restore verification checklist
- [ ] Auth user count and stable IDs match the recovery inventory.
- [ ] Profile rows link to the correct Auth IDs.
- [ ] Admin membership and role restrictions are preserved.
- [ ] Booking, offer, message, notification, verification and payment counts are reconciled.
- [ ] Foreign-key relationships and sequences are valid.
- [ ] RLS is enabled where expected and policies/grants match the approved inventory.
- [ ] SECURITY DEFINER functions and execute grants match the approved inventory.
- [ ] Private documents remain private and owner/admin access works as intended.
- [ ] Storage object bytes exist and match their metadata.
- [ ] Edge Functions deploy and use the correct environment configuration.
- [ ] Existing account login and password recovery are tested without exposing credentials.
- [ ] Passenger and driver test journeys pass.
- [ ] No test action sends a real payment, notification or message to a customer.

The restore rehearsal has not passed if critical records, Auth identity or private file access cannot be verified.

## 7. Migration design standards

Every migration must be small, narrowly scoped, independently reviewable, additive wherever practical, safe for existing rows and active app versions, protected by server-side validation, tested against representative data, and paired with a recovery plan.

### Preferred additive patterns
- Add a nullable column first; backfill in controlled batches; validate; then consider making it non-null in a later migration.
- Create a new table for new lifecycle/history data rather than overloading unrelated columns.
- Add indexes using an approach suitable for production table size and transaction constraints.
- Use compatibility views or staged RPC changes when old and new clients may coexist.
- Keep old fields readable during transition until supported clients and data are migrated.
- Add constraints only after existing rows have been checked and corrected through an approved process.

### Avoid
- Dropping or renaming columns as the first step.
- Recreating tables to change their structure.
- Truncating operational tables.
- Replacing Auth IDs or rebuilding accounts.
- Deleting old messages, bookings, reports or payment attempts to simplify a migration.
- Broadly disabling RLS or triggers as a shortcut.
- Running unreviewed SQL directly against production.
- Combining payment, booking, vehicle and privacy changes into one large migration.

## 8. Migration lifecycle

1. **Discovery:** inspect schema, dependencies, grants, policies, functions, triggers and data shape.
2. **Specification:** define the business rule, data owner, privacy impact and compatibility needs.
3. **Backup gate:** confirm a recent complete recovery point and restore evidence appropriate to the risk.
4. **Design:** write a migration with explicit preconditions and postconditions.
5. **Review:** review SQL, locks, indexes, backfill, RLS, grants and rollback/recovery.
6. **Isolated test:** apply to a restored test project with representative data.
7. **Regression test:** test existing account, booking, message, verification, payment and admin flows.
8. **Security test:** verify allowed and denied actions for anon, passenger, driver and admin roles.
9. **Approval:** obtain explicit approval for any production-impacting action.
10. **Execution:** apply using the approved release procedure and record migration version.
11. **Verification:** check schema, row counts, application health, errors and key workflows.
12. **Monitoring:** monitor relevant operations for an agreed period.
13. **Closeout:** record commit, migration identifier, test evidence, operator, approver and follow-up.

## 9. Rollback and forward-recovery rules

Not every database migration can safely be reversed after users create new records.

Before execution:
- Identify whether the migration is reversible.
- Define how new data will be preserved if rollback is needed.
- Prepare a tested forward-fix where destructive reversal would lose data.
- Confirm application compatibility with pre-migration and post-migration states where possible.

If a migration fails:
- Stop further deployment and prevent dependent features from using incomplete schema.
- Preserve logs and the exact error; do not repeatedly rerun unknown partial SQL.
- Determine which statements committed and which did not.
- Use the documented rollback or forward-recovery procedure.
- Reconcile data and sequences.
- Re-run security and functional tests before resuming.

If production data is damaged:
- Declare an incident and restrict further writes if necessary under an approved response plan.
- Preserve the damaged state and relevant logs for investigation.
- Restore to a separate environment first.
- Compare the recovery point with payment-provider records and events created after the backup.
- Plan controlled recovery/replay of valid post-backup events.
- Obtain accountable approval before cutover.
- Communicate user impact honestly.

Never blindly restore an old database over a newer live database: doing so can erase valid bookings, messages, payments and user changes created after the backup.

## 10. TIMOVO-specific migration priorities

### Priority A — payment safety
- Inventory payment attempts and provider references.
- Preserve historical status and amount/currency snapshots.
- Design one-active-attempt enforcement and idempotency without deleting old attempts.
- Add explicit refund/reconciliation records in a separate reviewed change.
- Test late webhooks, repeated webhooks, cancellation races and duplicate checkout.
- Never alter a successful payment to pending or failed merely to satisfy a new constraint.

### Priority B — booking and dispatch
- Preserve existing booking IDs and participant references.
- Document current status values and transitions.
- Introduce stronger transition enforcement only after mapping existing states.
- Test existing records that may not satisfy new rules.
- Add indexes and constraints after data profiling.
- Avoid reassigning existing trips automatically.

### Priority C — vehicle assignment
- Create a booking-bound assignment/history model rather than replacing existing vehicle records.
- Support existing bookings that predate the new assignment table.
- Use an explicit legacy/unknown state rather than inventing vehicle confirmation for old trips.
- Restrict new trip start until new vehicle confirmation rules are satisfied.
- Keep an auditable record of vehicle substitutions.

### Priority D — safety case history
- Preserve existing report rows and references.
- Add append-only event history and case ownership as separate additive structures.
- Ensure notification failure does not roll back a case submission.
- Review existing cascade deletion before introducing retention or account closure.
- Do not silently delete safety evidence or overwrite the original report.

### Priority E — driver documents and Storage
- Preserve existing bucket names and object paths during transition.
- Inventory actual objects before changing policies or path conventions.
- Add server-side validation and safe replacement in separate steps.
- Plan orphan-file detection and cleanup with a dry-run report before deletion.
- Keep private document access restricted to the owner and authorised reviewers.

## 11. Data reconciliation and integrity checks

For each backup and migration, record:
- Row counts for critical tables.
- Counts by status for bookings, offers, verification and payment attempts.
- Auth user IDs and profile linkage checks.
- Orphaned foreign-key or Storage metadata checks.
- Sequence values compared with maximum IDs where relevant.
- Duplicate detection for payment references and unique business identifiers.
- Null/invalid values that conflict with new constraints.
- RLS and grant inventory.
- Bucket and object counts, including private/public status.
- Function and trigger inventory.

Do not use row counts alone as proof of equality. For high-value tables, use stable-key comparisons or checksums where practical and investigate every unexplained difference.

## 12. Data retention and deletion safeguards

Account closure and retention must be designed with Nigerian legal advice and the published privacy notice.

- Identify records that must be retained for legal, financial, safety, fraud-prevention or dispute reasons.
- Separate account identity from records that can lawfully be pseudonymised.
- Avoid cascading deletion of safety, payment or dispute evidence without approved retention analysis.
- Define how private Storage documents are retained, restricted or deleted.
- Keep deletion jobs auditable and retryable.
- Provide a user-facing request and status path once the process is approved.
- Do not promise immediate total erasure where legal retention or active disputes apply.

## 13. Environment separation and secret protection

Maintain distinct development, preview/test and production environments.

- Confirm each frontend branch points to the intended Supabase project.
- Never point feature-branch tests at production data.
- Use separate test payment credentials and provider test mode.
- Keep secrets in the hosting/provider secret store, scoped to the correct environment.
- Record secret names and owners, not values.
- Rotate exposed credentials through the provider's approved process.
- Never paste service-role keys, database passwords, payment secrets or private user documents into chat or GitHub issues.
- Review deployment configuration before every release.

## 14. Acceptance checklist for any production database migration

- [ ] Exact change and business reason are documented.
- [ ] Existing table, column, function and policy dependencies are understood.
- [ ] A complete, recent backup exists.
- [ ] Auth and Storage backup procedures are included.
- [ ] A restore rehearsal appropriate to the risk has passed.
- [ ] Migration tested against representative data in isolation.
- [ ] Existing user IDs and relationships are preserved.
- [ ] RLS, grants, triggers and SECURITY DEFINER functions reviewed.
- [ ] Positive and negative security tests pass.
- [ ] Payment and booking regression tests pass where relevant.
- [ ] Rollback or forward-recovery plan is tested.
- [ ] Monitoring and responsible operator are assigned.
- [ ] Founder approval is recorded.
- [ ] Post-migration reconciliation and sign-off are completed.

## 15. Current project status — no backup or migration claimed

At the time this plan was written:
- The approved Dropbox backup folder structure exists, but the folders were empty in the last verified review.
- A complete PostgreSQL data dump has not been created and restore-tested.
- Auth and Storage exports have not been verified as complete.
- No migration described in this document has been executed.
- This document does not change Supabase, Auth, Storage, payment settings, Edge Functions or production data.
- The feature branch is the documentation target; the production branch remains untouched.

## 16. Immediate next steps

When suitable computer access and backup tooling are available:
1. Inventory current database objects and environment configuration.
2. Produce a full database backup, including data and schema.
3. Separately export Auth identities and Storage object bytes/metadata using supported procedures.
4. Secure the recovery package and record checksums.
5. Restore into an isolated Supabase project.
6. Verify identity, data, relationships, private file access, functions and app flows.
7. Build automated regression tests for existing users and core journeys.
8. Only then begin the first narrowly scoped additive migration, starting with the highest-risk payment/booking integrity work.

## 17. Approval

This plan requires review by the founder and engineering owner. Obtain qualified privacy/legal and finance review for retention, payment and account-closure changes. Any production migration, destructive change or production deployment requires separate explicit approval and documented recovery evidence.
