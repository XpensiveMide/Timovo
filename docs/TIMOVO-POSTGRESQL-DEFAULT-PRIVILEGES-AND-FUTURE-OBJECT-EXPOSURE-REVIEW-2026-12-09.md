# TIMOVO PostgreSQL Default Privileges and Future-Object Exposure Review — 2026-12-09

## Executive finding
Read-only inspection found broad PostgreSQL default privileges configured in the `public` schema for objects created by both `postgres` and `supabase_admin`.

This means newly created public-schema tables, sequences and functions created under either role may automatically receive privileges for `anon` and `authenticated` unless a migration explicitly changes the grants or revokes them. This is a high-priority configuration finding because it can silently reintroduce broad permissions on future objects even if current tables are hardened individually.

No new object was created to test this behavior. No privilege was changed.

## Verified default ACLs

### Tables — creators: `postgres` and `supabase_admin`
For both creator roles, default privileges grant `anon`, `authenticated`, and `service_role`:
- SELECT
- INSERT
- UPDATE
- DELETE
- TRUNCATE
- REFERENCES
- TRIGGER
- MAINTAIN

These are broad defaults for application tables. RLS must still be enabled and carefully configured on every new table. Importantly, RLS does not constrain TRUNCATE.

### Sequences — creators: `postgres` and `supabase_admin`
For both creator roles, default privileges grant `anon`, `authenticated`, and `service_role`:
- USAGE
- SELECT
- UPDATE

Sequence privileges should be limited to the roles and workflows that actually need them.

### Functions — creators: `postgres` and `supabase_admin`
For both creator roles, default privileges grant EXECUTE to `anon`, `authenticated`, and `service_role`.

This is especially important for future SECURITY DEFINER functions. A newly created privileged function could become callable by anonymous or signed-in users unless its authorization checks and grants are explicitly reviewed.

## Current-object distinction
This report concerns DEFAULT privileges for future objects, not a claim that every existing object currently has those grants. The earlier current-table ACL inventory found six existing tables with broad `authenticated` grants, while several other current tables had narrower grants. Existing functions also have their own individual ACLs; a previous inspection found authenticated EXECUTE on 17 SECURITY DEFINER functions and no anonymous EXECUTE on those inspected functions.

Default privileges are applied based on the role that creates the object. The inspected creator roles are `postgres` and `supabase_admin`. The configuration does not prove that every future migration will use either role, so the migration execution role must be confirmed.

## Recommended correction plan — do not apply to production yet
1. Complete full database, Auth and Storage backups and verify an isolated restore.
2. Confirm which role actually executes migrations and creates public-schema objects in the project's deployment workflow.
3. In an isolated restored project, design least-privilege default ACLs for tables, sequences and functions:
   - Do not grant `anon` broad table privileges by default.
   - Grant `authenticated` only the table operations needed by actual client workflows.
   - Remove default TRUNCATE, TRIGGER, REFERENCES and MAINTAIN from client roles unless a documented, tested need exists.
   - Restrict sequence privileges to workflows that require them.
   - Revoke default function EXECUTE from `PUBLIC`/client roles where appropriate, then explicitly grant EXECUTE only to the intended roles for each function.
4. Keep RLS enabled on every exposed table and test all policies with synthetic anonymous, passenger, driver, admin and unrelated-user identities.
5. For every SECURITY DEFINER function, verify caller identity, authorization, fixed search_path, safe object qualification, input validation and narrowly scoped EXECUTE grants.
6. Add migration lint/review checks so future tables, sequences and functions cannot silently inherit unsafe grants.
7. Run regression tests for sign-up/profile creation, bookings, driver offers, locations, messages, notifications, document review, trip reviews, safety reports and payment workflows.
8. Apply only after rollback scripts, isolated test evidence, backup/restore evidence and explicit owner approval.

## Additional security context
The role membership metadata shows the expected PostgREST authenticator relationship to API roles; it does not by itself prove an end-user privilege escalation. The `service_role` is a trusted backend role and must never be exposed in browser or mobile client code.

## No-change statement
Read-only catalog metadata only. No default privileges, grants, policies, functions, tables, sequences, data, accounts, secrets, Storage objects, Edge Functions, deployments or infrastructure were changed. No test object was created. No backup or restore was executed.
