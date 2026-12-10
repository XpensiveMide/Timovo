# TIMOVO isolated future-table ACL test package review

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Status: review-only; not executed

## Purpose

A transactional SQL test script has been prepared for use only in a disposable, restored Supabase development project. It tests the proposed change to future table default privileges for objects created by `postgres` in `public`.

Test file:
- `docs/proposals/TIMOVO-ISOLATED-FUTURE-TABLE-ACL-TRANSACTIONAL-TEST-REVIEW-ONLY-2026-12-09.sql`

## Important live catalog verification

A fresh read-only query of `pg_default_acl` in the hosted project confirmed:
- `postgres` has schema-specific defaults in `public` for tables, sequences, and functions.
- No global (`defaclnamespace = 0`) default ACL entries were returned for `postgres`.
- `supabase_admin` has separate defaults in `public` and other managed schemas; these are not controlled by the proposed `ALTER DEFAULT PRIVILEGES FOR ROLE postgres` statement.

This matters because PostgreSQL combines global defaults with schema-specific defaults. A schema-specific REVOKE cannot subtract privileges granted globally. The current catalog has no global postgres default ACL entry, so the staged schema-specific test is aligned with the observed current state. This must be rechecked in the disposable target before testing. PostgreSQL documents that schema-specific defaults are added to global defaults and cannot revoke global grants. Supabase separately documents that postgres and supabase_admin have different default ACL ownership. Sources:
- [PostgreSQL ALTER DEFAULT PRIVILEGES](https://www.postgresql.org/docs/17/sql-alterdefaultprivileges.html)
- [Supabase: Can't change supabase_admin default privileges](https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema-448af9)

## What the script tests

1. Requires the session role to be `postgres`.
2. Refuses to run if its disposable test table already exists.
3. Prints the existing default ACL rows in the test environment.
4. Applies the proposed future-table default revoke for `anon`, `authenticated`, and `service_role`.
5. Creates a disposable table and checks that those API roles do not receive automatic table SELECT.
6. Explicitly grants service_role SELECT, INSERT, and UPDATE and verifies those permissions.
7. Checks that service_role does not receive DELETE or TRUNCATE on the new table.
8. Displays identity-sequence privileges separately to demonstrate that sequence defaults are deliberately unchanged.
9. Ends with `ROLLBACK`, reverting the table, grants, and default ACL test change.

## What it does not test

- Existing table ACLs.
- Sequence default privilege narrowing.
- Function EXECUTE defaults or PUBLIC execute.
- Objects created by `supabase_admin`.
- RLS behavior under anon/authenticated JWTs.
- Actual Edge Function execution, Paystack, booking ownership, or payment concurrency.
- External scripts or services.

A successful SQL transaction test is necessary but not sufficient for release. Separate API-level and Edge Function regression tests are still required.

## Safety instructions

- Do not run this against production.
- Do not run this in the existing production SQL Editor.
- Use only a disposable restored development project, after the backup and restore gates pass.
- Confirm the migration/test session really runs as `postgres`.
- Do not create a paid Supabase branch without explicit cost approval.
- The user currently works from an iPhone and does not have a local CLI environment; do not ask them to execute CLI steps on the phone.
- No live test was run as part of preparing this package.

## Current decision

**Prepared, not approved for execution.** The next step is to obtain a safe isolated environment and validate the test there. Do not apply any default ACL changes to the production project yet.

## Change record

Only documentation and a review-only SQL test file were added to the feature branch. No SQL was executed, no database ACL or schema changed, no Edge Function was redeployed, no key or secret was read or rotated, and no production deployment occurred.
