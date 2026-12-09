# TIMOVO RECOVERY WORKSPACE — BACKUP MANIFEST, EVIDENCE CHECKLIST AND RESTORE TEST RECORD
**Date:** 9 December 2026  
**Status:** Preparation template only — no backup has been created  
**Repository:** XpensiveMide/Timovo  
**Target branch:** feature/timovo-live-trip-map

## Purpose

This document prepares a repeatable recovery workspace for TIMOVO. It does not contain credentials, exported user data or private driver documents. It is a checklist and blank evidence template. Complete it on a secured computer before any database migration.

## 1. Workspace layout

Create this structure OUTSIDE the Git repository, in an encrypted local folder or encrypted external drive:

    TIMOVO-RECOVERY/
      00-manifest/
        backup-manifest.txt
        recovery-notes.txt
        checksums.sha256
      01-database/
        roles.sql
        schema.sql
        data.sql
        custom-managed-schema-review/
      02-auth/
        auth-export/
        auth-settings-inventory.txt
        identity-reconciliation.csv
      03-storage/
        bucket-inventory.csv
        object-inventory.csv
        objects/
        storage-policy-review/
      04-edge-functions/
        function-inventory.csv
        source/
        environment-variable-NAMES-only.txt
      05-platform-config/
        project-settings-inventory.txt
        realtime-inventory.txt
        extensions-inventory.txt
        payment-provider-webhook-inventory.txt
      06-restore-test/
        restore-log.txt
        schema-comparison.txt
        row-count-comparison.csv
        rls-and-privilege-tests.txt
        auth-login-tests.txt
        storage-integrity-tests.txt
        application-regression-tests.txt
      07-approvals/
        owner-approval-record.txt
        recovery-review.txt

Never put real database passwords, access tokens, service-role keys, Paystack secrets, OTPs or raw customer data in this repository, a public GitHub commit, or a chat message. Keep actual secrets in a password manager or secure local secret store. The environment-variable inventory should list names and whether they are configured, never their values.

## 2. Backup manifest template

Copy and complete this template for each backup set:

    Backup set ID:
    Source project name:
    Source project reference:
    Source region:
    PostgreSQL version:
    Supabase CLI version:
    Backup start time (UTC):
    Backup completion time (UTC):
    Git repository commit:
    Supabase migration history count:
    Database roles export: NOT STARTED / PASS / FAIL
    Database schema export: NOT STARTED / PASS / FAIL
    Database data export: NOT STARTED / PASS / FAIL
    Auth identity recovery package: NOT STARTED / PASS / FAIL
    Auth settings inventory: NOT STARTED / PASS / FAIL
    Storage bucket inventory: NOT STARTED / PASS / FAIL
    Storage object bytes export: NOT STARTED / PASS / FAIL
    Storage policies review: NOT STARTED / PASS / FAIL
    Edge Function source inventory: NOT STARTED / PASS / FAIL
    Environment variable names inventory: NOT STARTED / PASS / FAIL
    Realtime/configuration inventory: NOT STARTED / PASS / FAIL
    Payment webhook/configuration inventory: NOT STARTED / PASS / FAIL
    Checksums generated and verified: NOT STARTED / PASS / FAIL
    Encrypted off-site copy: NOT STARTED / PASS / FAIL
    Restore target:
    Restore start/end time:
    Restore outcome:
    Differences requiring review:
    Reviewer:
    Final recovery decision: NOT READY / READY FOR ISOLATED TEST ONLY

Do not mark any item PASS without a saved artifact and a verification result.

## 3. Ordered preparation checklist

### Before export
- [ ] Confirm the project reference is xgtqeoeuxlvqwyqyolki.
- [ ] Confirm the target is the production source, but do not run any restore into it.
- [ ] Record the current Git commit and migration history.
- [ ] Record PostgreSQL and Supabase CLI versions.
- [ ] Confirm sufficient local disk space and encrypted storage.
- [ ] Securely retrieve credentials from the dashboard/password manager.
- [ ] Ensure shell history and terminal logs will not expose connection strings.
- [ ] Confirm no secrets are being written to Git-tracked folders.

### Database
- [ ] Export custom roles using the documented CLI option.
- [ ] Export schema.
- [ ] Export data.
- [ ] Review Supabase-managed schemas and any custom triggers/policies on Auth or Storage objects.
- [ ] Capture grants, default privileges, RLS policies, triggers, functions, extensions and migration history.
- [ ] Verify output files exist, are non-empty and have checksums.
- [ ] Store exports encrypted.

Important: Supabase CLI db dump excludes managed auth/storage and extension schemas by default. The default schema dump does not include data or custom roles. Use the current official Supabase instructions and explicitly handle those separate items. A SQL dump is not by itself a full hosted-project backup.

### Auth
- [ ] Inventory Auth providers, redirect URLs, email/SMS settings and relevant Auth configuration.
- [ ] Determine a supported secure way to preserve/recover user identities and required metadata.
- [ ] Preserve stable user IDs where the supported recovery process permits.
- [ ] Never export plaintext passwords or attempt to extract password hashes through unsupported methods.
- [ ] Test sign-in and account recovery in the isolated target.
- [ ] Record any settings that must be manually reconfigured.

### Storage
- [ ] Inventory buckets, privacy flags, MIME restrictions, size limits and policies.
- [ ] Export object paths, metadata and object bytes separately.
- [ ] Verify object count, byte count and checksums.
- [ ] Confirm private driver documents remain private after restore.
- [ ] Confirm public listing images remain accessible as intended.
- [ ] Never place private identity documents in GitHub or an unencrypted backup.

### Edge Functions and integrations
- [ ] Inventory deployed function names and source revisions.
- [ ] Preserve function source in the private recovery workspace and Git repository where appropriate.
- [ ] Inventory required environment-variable names, not secret values.
- [ ] Record JWT verification configuration.
- [ ] Record scheduled jobs, webhook endpoints and provider callback configuration.
- [ ] Recreate secrets manually in the isolated target from the secure secret store.
- [ ] Keep payment provider in test mode during isolated tests.

### Restore rehearsal
- [ ] Use a local or otherwise isolated target with no production traffic.
- [ ] Restore roles, schema and data in the documented dependency order.
- [ ] Reconcile any managed-schema customizations.
- [ ] Recreate Auth and Storage settings and restore object bytes.
- [ ] Deploy functions only to the isolated target.
- [ ] Verify row counts and key foreign-key relationships.
- [ ] Verify RLS and grants using anon, authenticated, driver and admin test identities.
- [ ] Verify passenger and driver sign-in.
- [ ] Verify private and public Storage behavior.
- [ ] Run existing authenticated booking and dispatch regression tests.
- [ ] Record all differences; do not dismiss unexplained differences.
- [ ] Repeat restore until the runbook can be followed reliably.

## 4. Minimum comparison set

At minimum, compare source and restored environment for:
- migration history and PostgreSQL version;
- public table list and row counts;
- all foreign keys, unique constraints, check constraints and indexes;
- RLS enabled state and complete policy definitions;
- table grants and default privileges;
- functions, function owners, SECURITY DEFINER flags and execute grants;
- triggers and trigger function definitions;
- Auth user IDs and sign-in/recovery behavior;
- Storage bucket settings, object paths, metadata, privacy and object checksums;
- Edge Function inventory and required environment-variable names;
- Realtime publication membership;
- payment webhook test configuration.

A matching row count is necessary but not sufficient: also test key relationships, policy behavior and application workflows.

## 5. TIMOVO-specific regression scenarios

Before considering guest booking:
1. Existing passenger can sign in and view only their own history.
2. Existing driver can sign in and see only eligible requests.
3. Driver offer submission still validates approved driver, availability and service area.
4. Passenger can explicitly accept or reject a current driver offer.
5. Passenger cancellation follows the existing state rules.
6. Assigned driver details are disclosed only to the correct passenger at the correct stage.
7. Payment checkout and webhook test flow remain isolated from live funds.
8. Safety report creation persists even if notification delivery is unavailable.
9. Private driver documents remain inaccessible to other users.
10. Admin controls remain restricted to approved administrators.

Only after these pass should the guest-booking migration be applied to the isolated restored copy.

## 6. Stop conditions

Stop and do not proceed if:
- any export is missing, empty or fails checksum verification;
- Auth identity recovery is incomplete or changes user IDs unexpectedly;
- Storage object bytes are missing or private documents become public;
- any unexplained row-count, constraint, function, policy or grant difference remains;
- service-role keys or passwords appear in logs or tracked files;
- restore requires changing production settings;
- the only available target is the live production database;
- a proposed hosted test environment would incur a charge that has not been explained and approved.

## 7. Current status

As of this document:
- this is an empty preparation template;
- no database backup has been created;
- no Auth export has been created;
- no Storage object export has been created;
- no restore has been attempted;
- no migration has been applied;
- no production setting has been changed.

The owner currently has an iPhone only. This checklist is ready for the point when a secured computer environment is available. Until then, continue with read-only audits and documentation; do not claim the backup gate is passed.

## 8. Official Supabase references

- Backups: https://supabase.com/docs/guides/platform/backups
- CLI database dump: https://supabase.com/docs/reference/cli/supabase-db-dump
- CLI backup and restore: https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore
- Clone project: https://supabase.com/docs/guides/platform/clone-project
- Storage object management: https://supabase.com/docs/guides/storage/management/download-objects
