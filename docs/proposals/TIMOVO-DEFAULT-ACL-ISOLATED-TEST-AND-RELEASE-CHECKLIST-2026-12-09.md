# TIMOVO default ACL isolated test and release checklist

Date: 2026-12-09  
Status: Planning document only. No SQL executed.

## Objective

Validate the proposed `ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM anon, authenticated` in a disposable Supabase environment before any production decision.

## Hard safety gates

- [ ] A complete backup of database schema and data exists.
- [ ] Auth users and configuration are exported using a supported method.
- [ ] Storage object bytes are separately backed up (bucket metadata alone is not enough).
- [ ] A restore to a separate project has completed successfully.
- [ ] The isolated project's project reference is confirmed before any SQL is run.
- [ ] The migration runner role is verified from a disposable migration and object owner.
- [ ] Cost for any Supabase branch/project is quoted and explicitly accepted before creation.
- [ ] No production project reference is used in test commands.

Do not treat a GitHub copy of SQL migration files as a complete database backup. Do not treat a successful database dump as proof that Auth and Storage object contents can be restored.

## Test sequence for a future isolated project

### A. Baseline capture (read-only)

Capture:
- `current_user`, `session_user`, `current_database()`.
- `pg_get_userbyid(nspowner)` for `public`.
- Current default ACLs for `postgres` and `supabase_admin` in `public`.
- Existing grants on all existing tables, sequences and functions.
- RLS enabled state for every test table.

### B. Create disposable probe objects

Only in the isolated project, create a uniquely named private test schema owned by the verified migration role, then create:
- one table,
- one sequence,
- one harmless SQL function with no privileged behavior.

Record the actual owner of each object. If object ownership is not `postgres`, stop: the proposed role-specific default ACL will not govern that object.

### C. Verify pre-change inheritance

For a fresh table created by the verified role, query `has_table_privilege` for `anon`, `authenticated`, and `service_role`. Separately query sequence privileges and function EXECUTE. Save exact results.

### D. Apply proposed change only in isolation

Apply the proposal for `postgres`-created tables. Create a second fresh table and compare:
- `anon`: no automatic table privileges expected.
- `authenticated`: no automatic table privileges expected.
- `service_role`: unchanged from baseline; do not assume.
- Existing tables: their ACLs must remain unchanged.
- Sequence defaults: unchanged.
- Function EXECUTE defaults: unchanged.

### E. Explicit grant and RLS behavior

On a separate disposable test table:
- Enable RLS.
- Add a narrowly scoped policy using a test ownership column and authenticated identity.
- Grant only the exact table operation needed.
- Test via real API identities, not only SQL superuser impersonation.
- Confirm owner can perform the intended operation.
- Confirm another authenticated user cannot read or modify the row.
- Confirm anon cannot access it.
- Confirm service role behavior is documented and remains server-side.

### F. Rollback test

Apply the review-only rollback in the isolated project. Create a third fresh table and verify that the previous postgres-created table defaults return. Confirm the first and second test tables' explicit ACLs did not unexpectedly change.

### G. Cleanup

Drop only the uniquely named probe schema and its owned objects in the isolated project. Never run broad cleanup statements or wildcard revokes.

## Release decision

Do not release the change merely because catalog checks pass. Require:
- successful isolated before/after/rollback test;
- frontend/API regression tests for all existing app tables;
- migration-owner confirmation;
- review of every migration that creates a future public table;
- explicit release approval;
- a tested restore path.

## Existing app regression targets

The existing frontend caller map must remain the source of truth for table operations. In particular:
- driver_locations: SELECT, INSERT, UPDATE, DELETE;
- driver_verification_documents: SELECT, INSERT, UPDATE;
- notifications: SELECT, UPDATE;
- trip_messages: SELECT, INSERT;
- trip_reviews: SELECT (writes via guarded RPC);
- trip_safety_reports: SELECT (writes via guarded RPC).

These are separate from the future-table default ACL change. Do not bundle the earlier six-table existing-grant narrowing proposal with this change.

## Current state

- The live Supabase project was inspected read-only.
- Current application tables are owned by `postgres`; public schema owner is `pg_database_owner`.
- Supabase Free plan; no development branch exists.
- No isolated environment has been provisioned.
- User has an iPhone-only workflow and no local Supabase CLI workspace.
- No SQL, migration, branch, project, deployment, Auth, Storage, secrets, or production configuration has been changed.

This document is a checklist, not an authorization to execute SQL.

## Scope clarification from current Supabase documentation

Supabase's current API security guide documents default table privileges for `anon`, `authenticated`, and `service_role`. Its knowledge-base guidance shows a broader hardening option that revokes all three roles' default table, sequence, and function privileges, and separately revokes function EXECUTE from `PUBLIC`. That is broader than the TIMOVO proposal in this repository.

The current TIMOVO proposal intentionally removes only automatic table privileges for `anon` and `authenticated`. It leaves `service_role` defaults untouched pending an inventory of server-side Edge Functions, webhook handlers, admin jobs, and any database-side service-role usage. This is a conservative staged scope, not a complete deny-by-default policy for every API role. Since `service_role` bypasses RLS, its key must remain server-side and its access must be audited separately.

The isolated test must therefore record and compare service_role privileges, not assume they are safe merely because they remain unchanged. A later separate proposal may narrow service_role defaults after every server-side caller has been mapped and tested.

References:
- Supabase [Securing your API](https://supabase.com/docs/guides/api/securing-your-api)
- Supabase KB [Can't change the default privileges of supabase_admin in the public schema](https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema-448af9)
- Supabase [Postgres roles](https://supabase.com/docs/guides/database/postgres/roles)

## Service-role extension to the test plan

The deployed Edge Function inventory currently shows two service-role callers:
- `trip-payment-checkout`: bookings SELECT; trip_payment_attempts SELECT/INSERT/UPDATE.
- `paystack-webhook`: trip_payment_attempts SELECT/UPDATE.

This is only the deployed Edge Function inventory; audit Cloudflare Workers, admin tooling, scheduled jobs, and external scripts before treating it as complete.

A separate review-only proposal now exists to revoke automatic future-table privileges from `service_role` for `postgres`-created tables:
- [Forward service_role proposal](./TIMOVO-POSTGRES-FUTURE-SERVICE-ROLE-TABLE-DEFAULT-PRIVILEGE-PROPOSAL-REVIEW-ONLY-2026-12-09.sql)
- [Rollback service_role proposal](./TIMOVO-POSTGRES-FUTURE-SERVICE-ROLE-TABLE-DEFAULT-PRIVILEGE-ROLLBACK-REVIEW-ONLY-2026-12-09.sql)

Do not combine this proposal with the anon/authenticated default change until each has been independently tested. For every future table, explicitly grant service_role only the exact operations needed by server-side callers. Existing tables are not changed by ALTER DEFAULT PRIVILEGES.
