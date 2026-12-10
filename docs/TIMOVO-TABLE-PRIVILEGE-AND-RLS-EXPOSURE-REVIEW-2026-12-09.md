# TIMOVO Table Privilege and RLS Exposure Review — 2026-12-09

## Executive summary
A read-only review of PostgreSQL ACLs across all 15 public application tables found that Row Level Security (RLS) is enabled on every table, but several tables also grant the `authenticated` role broad SQL privileges beyond the minimum operations apparently needed by the application.

This is a privilege-hardening issue requiring prompt review. It is **not proof that ordinary signed-in users can currently truncate or arbitrarily modify data through the normal Supabase REST API**: PostgREST does not expose arbitrary SQL statements, and RLS still constrains row-level SELECT/INSERT/UPDATE/DELETE operations. However, RLS does not govern TRUNCATE, and excessive grants increase the impact of any SQL-execution path, unsafe RPC, or future implementation mistake. No exploit was attempted.

## Verified public-table inventory
All 15 public tables are owned by `postgres` and have RLS enabled. RLS is not forced on any of them. The table owner can bypass RLS; normal API roles are not the table owner.

## Authenticated-role grants
The direct ACL inventory showed the following:

### Narrower grants
- `admin_users`: SELECT only.
- `bookings`: INSERT, SELECT.
- `driver_offers`: INSERT, SELECT.
- `drivers`: INSERT, SELECT.
- `profiles`: SELECT.
- `service_cities`: SELECT.
- `trip_payment_attempts`: SELECT.
- `trip_updates`: SELECT.
- `vehicles`: INSERT, SELECT.

### Broad grants requiring review
The `authenticated` role has the following privileges on each listed table:
- `driver_locations`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.
- `driver_verification_documents`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.
- `notifications`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.
- `trip_messages`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.
- `trip_reviews`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.
- `trip_safety_reports`: DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE.

The `anon` role has SELECT on `service_cities` only in the inspected public-table ACL inventory. `service_role` has broad privileges, which is expected for a trusted backend role and must remain server-side only.

## Important interpretation
1. RLS is enabled on all 15 public tables. This is a positive control.
2. For ordinary row-level API operations, RLS policies still filter which rows can be selected, inserted, updated or deleted. A table-level DELETE grant alone does not bypass RLS.
3. PostgreSQL TRUNCATE is not filtered by row-level policies. The direct ACL includes TRUNCATE for `authenticated` on the six broad-grant tables above. The normal Supabase REST interface does not provide arbitrary SQL/TRUNCATE statements, so this catalog finding alone does not establish an exploitable API path. It is nevertheless an unnecessary high-impact privilege to leave unexplained.
4. The TRIGGER, REFERENCES and MAINTAIN privileges are also broader than typical end-user application needs and should be reviewed.
5. RLS is not forced. Table ownership and privileged server-side execution contexts can bypass RLS; this is expected for controlled administration but must be tightly protected.
6. Never expose the `service_role` key to browser/mobile clients.

## Priority actions — do not execute against production yet
1. Preserve the current state with a complete database, Auth and Storage backup and a verified isolated restore.
2. Trace the six broad grants to their source: explicit table ACLs, default privileges, migration history or platform setup.
3. Inspect every RPC/function and application path that touches these six tables, including SECURITY DEFINER functions and any dynamic SQL.
4. In an isolated restored project, test expected user workflows and negative cases for each table.
5. Prepare a minimal privilege plan: retain only required SELECT/INSERT/UPDATE/DELETE grants for the API role, rely on carefully tested RLS policies for row scope, and remove TRUNCATE/TRIGGER/REFERENCES/MAINTAIN from `authenticated` where not explicitly required.
6. Verify triggers, RPCs, notifications, message delivery, driver location updates, document review, reviews and safety reports after any proposed change.
7. Only apply a reviewed migration after backup/restore, tests, rollback plan and explicit owner approval.

## Storage policy snapshot
The private `driver-documents` bucket has authenticated INSERT and SELECT policies scoped to the first folder segment matching `auth.uid()`; admins have a separate SELECT policy. The public `profile-photos` bucket has a public SELECT policy and authenticated INSERT/UPDATE/DELETE policies scoped to the user's first folder segment. Public read access is consistent with a public profile-photo bucket, but no private identity or verification documents should ever be stored there.

No Storage object names or file bytes were enumerated or downloaded.

## No-change statement
This was catalog/ACL/RLS metadata inspection only. No grants, policies, tables, functions, triggers, rows, accounts, Storage objects, secrets, Edge Functions, deployments or infrastructure were changed. No SQL exploit was attempted. No behavioral tests, backup or restore were executed.
