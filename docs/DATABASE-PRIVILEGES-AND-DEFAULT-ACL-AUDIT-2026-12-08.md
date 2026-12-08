# TIMOVO Database Permissions and Default-Privilege Audit

**Review date:** 8 December 2026  
**Scope:** Live read-only review of public-schema table grants, row-level security status/policies, default privileges and client-executable routines.  
**Change control:** No grants, policies, schema, rows, secrets or deployments were changed.

## Executive finding

Row-level security is enabled on all 15 ordinary public tables inspected. However, the live database also has broad table-level privileges for the `authenticated` role on six sensitive tables, including DELETE and TRUNCATE. RLS is not a defence against TRUNCATE. In addition, the schema's default privileges grant very broad rights to `anon` and `authenticated` on future tables, sequences and functions created by the two owner roles inspected. This is a high-priority configuration risk: a future table or function could inherit unsafe access unless migrations explicitly override the defaults.

This review does not establish that anyone exploited these privileges. It establishes that the privileges are present and should be corrected under a tested migration and rollback plan.

## 1. Broad default privileges — P0

Live `pg_default_acl` entries for both `supabase_admin` and `postgres` in the `public` schema show:

- Future tables: `anon` and `authenticated` are granted `arwdDxtm` (SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER and related table privileges).
- Future sequences: `anon` and `authenticated` are granted read/write/usage privileges.
- Future functions: `anon` and `authenticated` are granted EXECUTE.

These are default privileges for objects created later by those owner roles; they do not by themselves prove that all existing objects have those grants. Nevertheless, they create a dangerous default for future migrations.

**Required repair:** inspect migration history and each object owner's default ACLs; replace broad defaults with least-privilege defaults. Grant only required table operations, sequence usage where needed, and EXECUTE only on intentionally exposed RPCs. Verify new-object grants in a disposable test schema/project before applying production changes. Do not blindly revoke privileges globally: existing app functionality and trigger/RPC dependencies must be mapped first.

## 2. Existing authenticated DELETE / TRUNCATE / UPDATE grants — P0

The live grant query found authenticated DELETE, TRUNCATE and UPDATE on:

- `driver_locations`
- `driver_verification_documents`
- `notifications`
- `trip_messages`
- `trip_reviews`
- `trip_safety_reports`

RLS is enabled on each table, but TRUNCATE is not row-filtered by RLS. It is a table-level privilege and can bypass the row-level restrictions that otherwise limit ordinary user changes. This makes authenticated TRUNCATE especially serious.

The specific UPDATE/DELETE grants also deserve review even where current RLS policies appear to restrict rows or do not provide a matching policy. Least privilege should be enforced at both the SQL grant and RLS layers.

**Required repair:** remove client-role TRUNCATE from application tables unless a proven client use case exists (none was identified in the reviewed frontend). Then reduce UPDATE/DELETE to the minimum operations actually needed. Examples to validate carefully:
- `notifications`: users need to mark their own notification read; they do not ordinarily need arbitrary deletion or table-wide truncation.
- `driver_locations`: driver stop-sharing is implemented through own-row deletion; this does not require TRUNCATE.
- `trip_messages` and `trip_reviews`: preserve integrity and evidence; do not expose broad client deletion or modification without a defined retention/moderation flow.
- `driver_verification_documents` and `trip_safety_reports`: preserve submitted evidence and review history; use narrow RPCs and controlled retention rather than direct broad writes.

Do not apply any revocation until the actual frontend operations, triggers, RPCs, Storage workflows and migration rollback are tested.

## 3. RLS coverage

RLS is enabled on all 15 ordinary public tables inspected:
`admin_users`, `bookings`, `driver_locations`, `driver_offers`, `driver_verification_documents`, `drivers`, `notifications`, `profiles`, `service_cities`, `trip_messages`, `trip_payment_attempts`, `trip_reviews`, `trip_safety_reports`, `trip_updates`, and `vehicles`.

RLS is not FORCE-enabled on these tables. Table owners and privileged roles may have bypass paths; the application must never expose database-owner credentials or service-role keys to browsers. Confirm production clients use only publishable/anon keys and authenticated user JWTs.

The policy review showed examples of intentionally scoped access:
- Profiles: own-row SELECT and UPDATE.
- Notifications: own-row SELECT and UPDATE.
- Bookings: customer/assigned driver and eligible local drivers, with pending booking creation scoped to the customer.
- Driver locations: driver own-row and assigned customer during active booking.
- Trip messages: active trip participants may send; participants may read their booking's messages.
- Safety reports: reporter and admins may read; submissions go through the report submission path.
- Service cities: public read only.

These policies are useful controls, but do not neutralize table-level TRUNCATE privileges or over-broad default ACLs.

## 4. Client-executable routines

The inspected client-executable application RPCs include customer booking acceptance/cancellation/detail functions, driver availability/service-area/status functions, ratings, safety-report submission and three administrator RPCs.

The three administrator RPCs are SECURITY DEFINER with an empty search_path and check membership in `admin_users`; this is an important guardrail. Their authenticated EXECUTE grant is intentional only because the function body checks the caller's identity and role.

The privilege scan also surfaced PUBLIC/anon/authenticated EXECUTE on trigger-function names `protect_driver_status`, `protect_profile_role` and `validate_new_booking`. Trigger functions are invoked by triggers rather than ordinary PostgREST RPC calls; this is not the same as exposing an ordinary callable business RPC. Still, future function grants should be explicit, and public EXECUTE should not be granted by default.

**Required repair:** inventory every SECURITY DEFINER function, verify caller authorization, fixed search_path, schema-qualified object references and exact EXECUTE audience. Revoke unnecessary PUBLIC/anon EXECUTE on callable functions after checking dependencies. Retain required trigger execution and ensure no trigger function is accidentally exposed as a user-facing RPC.

## 5. Operational safeguards

Before any production permission migration:
1. Obtain and verify a full database backup, Storage object backup and tested restore. The existing free-tier backup runbook is guidance, not proof of backup completion.
2. Capture current grants, default ACLs, RLS policies, function definitions and migration history as rollback evidence.
3. Map every frontend query/mutation and every RPC/trigger that relies on each grant.
4. Implement narrow grants and RPCs in a feature branch/test project first.
5. Test customer, driver, admin, anon and service-role behavior, including direct REST/PostgREST requests—not only the UI.
6. Confirm no service-role or database-owner secret is present in client code, build artifacts or public repository history.
7. Apply one small reversible migration at a time, verify effective grants afterward, and keep a tested rollback.

## Release decision

**NO-GO for public ride operations until P0 permission/default-ACL risks are corrected and tested.** The highest priority is the broad default ACL on future objects and existing authenticated TRUNCATE privileges on six sensitive tables.

This is a permission-configuration audit, not evidence of an intrusion. No production changes were made.
