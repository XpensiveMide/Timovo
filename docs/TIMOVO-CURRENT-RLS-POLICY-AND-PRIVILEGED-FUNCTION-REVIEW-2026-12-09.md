# TIMOVO Current RLS Policy and Privileged Function Review — 2026-12-09

## Scope
Read-only review of row-level policies on six public tables with broad authenticated table grants, relevant SECURITY DEFINER function definitions, and PostgreSQL event triggers. No row contents were queried.

Tables:
- driver_locations
- driver_verification_documents
- notifications
- trip_messages
- trip_reviews
- trip_safety_reports

## 1. RLS policy findings

RLS is enabled on all six tables. It is not FORCE-enabled on any of them; all six are owned by postgres.

### driver_locations
- INSERT: authenticated driver can insert only rows where driver_id = auth.uid().
- UPDATE: driver can update only own rows, and the updated row must still belong to that driver.
- DELETE: driver can delete only own rows.
- SELECT: driver sees own rows; passenger sees location rows only when tied to a booking where they are the customer, the booking driver matches the row's driver, and trip status is accepted, arrived or in_progress.
- No anonymous policy was found.

### driver_verification_documents
- INSERT: driver can submit own documents only with pending review status and null review metadata.
- SELECT: driver sees own documents; admins can see all.
- UPDATE: admins only, and updated rows must record the current admin as reviewer, a review timestamp and approved/rejected status.
- No DELETE policy was found.

### notifications
- SELECT: user can read only notifications where user_id = auth.uid().
- UPDATE: user can update only own notifications, and user_id must remain their own.
- No INSERT or DELETE policy was found for authenticated users.

### trip_messages
- INSERT: sender_id must equal auth.uid(), and caller must be the passenger or assigned driver on the booking while its status is accepted, arrived or in_progress.
- SELECT: only the passenger or assigned driver on the booking can read.
- No UPDATE or DELETE policy was found.

### trip_reviews
- SELECT: admin, reviewee and reviewer each have their own scoped read policy.
- No direct client INSERT, UPDATE or DELETE policy was found; submission is handled through the reviewed RPC.

### trip_safety_reports
- SELECT: admins can view all; reporters can view their own reports.
- No direct client INSERT, UPDATE or DELETE policy was found; report submission and admin review use RPCs.

## 2. SECURITY DEFINER function review

Relevant function definitions were inspected.

Positive controls observed:
- The inspected application SECURITY DEFINER functions generally set an explicit search_path, commonly empty, and qualify object references with schema names.
- Administrative safety-report review checks auth.uid() against admin_users and validates status/note length.
- Driver verification approval checks administrator identity and required approved documents and registered vehicle.
- Trip review submission checks completed booking and participant identity.
- Safety report submission checks category, description length and booking participant identity.
- Trip counterpart profile/reputation functions require an assigned or completed booking and one of its participants.
- The completed-trip location cleanup function deletes only locations associated with the booking whose status changed outside active trip states.
- Notification trigger functions create notifications for the relevant booking participant, document owner, reporter, reviewee or message recipient.

No arbitrary user-controlled dynamic SQL or TRUNCATE statement was found in the inspected SECURITY DEFINER function definitions. The only dynamic SQL identified was in the RLS auto-enable event-trigger function described below.

This is static code review, not runtime authorization testing. It does not prove every function is safe under all concurrent or malicious inputs.

## 3. RLS auto-enable event trigger

The database has an enabled `ddl_command_end` event trigger named `ensure_rls`, owned by postgres, invoking `public.rls_auto_enable()`.

The function:
- watches CREATE TABLE, CREATE TABLE AS and SELECT INTO commands;
- acts only on objects in the public schema;
- constructs an ALTER TABLE ... ENABLE ROW LEVEL SECURITY command using identifier-safe formatting;
- uses pg_catalog as its search_path;
- catches errors and logs failure.

The event trigger function ACL grants EXECUTE to postgres and service_role, not anon or authenticated.

Important limitation: it enables RLS but does not FORCE RLS and does not create policies. A new table can therefore have RLS enabled but no usable application policies. Default privileges may still grant table-level operations, but RLS with no matching policy denies normal row-level access. TRUNCATE is not governed by RLS.

## 4. Risk interpretation

The current policies materially reduce row-level exposure for these six tables. In particular, the catalog's broad authenticated DELETE/UPDATE grants do not mean users can delete or update arbitrary rows: the applicable RLS policies still constrain those operations.

However:
- Broad grants remain unnecessary privilege and increase the impact of any future policy mistake.
- TRUNCATE is not protected by RLS. The catalog shows broad table defaults for future objects, and six existing tables have broad authenticated ACLs.
- The reviewed API-facing function definitions did not reveal a generic arbitrary-SQL or TRUNCATE RPC path. This is a static finding, not proof that no other privileged database execution path exists.
- RLS is not FORCE-enabled. Table owners and privileged server roles have different bypass capabilities; service credentials must remain server-side.
- The RLS event trigger is useful defense-in-depth but does not replace explicit policy creation, grants review or tests.

No exploit was attempted. No end-user data was queried.

## 5. Recommended next actions

1. Complete full database, Auth and Storage backup and verify an isolated restore before any live correction.
2. In the isolated copy, test anonymous, passenger, driver, admin and unrelated-user access for SELECT, INSERT, UPDATE and DELETE on all six tables.
3. Verify direct SQL/administrative paths are unavailable to ordinary client roles; do not attempt destructive operations on production.
4. Prepare narrow table ACLs and default ACLs for the actual migration creator roles. Remove client TRUNCATE, TRIGGER, REFERENCES and MAINTAIN unless a documented requirement exists.
5. Preserve the existing RLS rules and trigger workflows; do not bulk-revoke or replace policies without regression testing.
6. Add a migration check requiring RLS, explicit policy review and least-privilege grants for every new public table.
7. Consider FORCE ROW LEVEL SECURITY only table-by-table after reviewing owner, service-role, trigger, migration and operational behavior.
8. Run regression tests for document submission/review, location publishing and cleanup, notifications, messaging, reviews and safety reports.
9. Apply any correction only after isolated test evidence, rollback plan, verified backups and explicit owner approval.

## No-change statement
Read-only catalog and function-definition inspection only. No table rows, grants, policies, functions, triggers, data, accounts, secrets, Storage objects, Edge Functions, deployments or infrastructure were changed. No tests or exploit attempts were performed. No backup or restore was executed.
