# TIMOVO Supabase Table Privilege and Default Grant Review — 2026-12-09

## Scope and safety

Read-only inspection of hosted Supabase project `xgtqeoeuxlvqwyqyolki`, schema `public`. Reviewed effective table privileges for `anon`, `authenticated`, and `service_role`; underlying table ACLs; default ACLs owned by `postgres` and `supabase_admin`; and RLS policies on the tables with broad authenticated grants.

No SQL mutations, grants, revokes, migrations, Auth changes, Storage changes, secrets, deployments, or production configuration changes were made.

## Executive findings

1. All 15 inspected public tables have RLS enabled.
2. `anon` has no effective table privileges on the inspected tables except SELECT on `service_cities`.
3. `authenticated` has broad table-level privileges on six tables:
   - `driver_locations`
   - `driver_verification_documents`
   - `notifications`
   - `trip_messages`
   - `trip_reviews`
   - `trip_safety_reports`
4. The six ACLs grant `authenticated` the full table privilege set represented by PostgreSQL ACL letters `arwdDxtm`: SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN.
5. The default ACLs for both `postgres` and `supabase_admin` in schema `public` grant all table privileges to `anon`, `authenticated`, and `service_role` for future tables. This includes TRUNCATE and MAINTAIN.
6. Those same owners' sequence default ACLs grant SELECT, UPDATE, and USAGE to `anon`, `authenticated`, and `service_role`.
7. Their function default ACLs grant EXECUTE to `anon`, `authenticated`, and `service_role`. This is especially important for future SECURITY DEFINER functions: explicit, least-privilege EXECUTE grants and authorization checks must be part of every function's creation process.
8. Existing `service_role` has all table privileges on the inspected tables. Treat this role as a server-only privileged credential; never expose its key to browser/mobile clients.

## Existing six broad authenticated grants and RLS

All six tables have RLS enabled, but the table grants are broader than the listed policy commands:

- `driver_locations`: authenticated policies exist for SELECT, INSERT, UPDATE, and DELETE, scoped to the driver's own rows and eligible trip counterpart visibility. The table ACL additionally grants TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN.
- `driver_verification_documents`: authenticated policies cover INSERT, SELECT (own driver or admin), and UPDATE (admin review path). The table ACL additionally grants DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. No ordinary authenticated DELETE policy was returned.
- `notifications`: authenticated policies cover SELECT and UPDATE for the user's own notifications. The table ACL additionally grants INSERT, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. No authenticated INSERT or DELETE policy was returned.
- `trip_messages`: authenticated policies cover INSERT and SELECT for booking participants in eligible trip states. The table ACL additionally grants UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. No authenticated UPDATE or DELETE policy was returned.
- `trip_reviews`: authenticated SELECT policies cover admin, reviewee, and reviewer access. The table ACL additionally grants INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. Review submission is currently routed through a guarded RPC; no direct authenticated write policy was returned.
- `trip_safety_reports`: authenticated SELECT policies cover admin and reporter-own access. The table ACL additionally grants UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. Report submission/review is routed through guarded RPCs; no direct authenticated write policy was returned.

Important distinction: absence of an RLS policy for a command generally blocks ordinary authenticated row operations even when the table-level privilege exists. However, TRUNCATE is not row-filtered by RLS. TRIGGER and MAINTAIN are also not normal app-user capabilities and should not be granted to the client role. This is a privilege-hardening issue, not evidence that a successful exploit or data loss has occurred.

## Existing narrower table grants

The inspected ACLs showed more limited authenticated grants on several other tables:
- `admin_users`, `profiles`, `trip_payment_attempts`, and `trip_updates`: SELECT.
- `bookings` and `driver_offers`: SELECT and INSERT.
- `drivers` and `vehicles`: SELECT and INSERT.
- `service_cities`: SELECT.
- `driver_locations`, `driver_verification_documents`, `notifications`, `trip_messages`, `trip_reviews`, and `trip_safety_reports`: broad grants as detailed above.

The exact application requirements must be mapped before changing any existing grant. Some writes intentionally use SECURITY DEFINER RPCs rather than direct table access.

## Default privilege findings

The `pg_default_acl` inspection returned table (`r`) defaults for both object owners `postgres` and `supabase_admin`. For each owner, the following roles have every table privilege in the default ACL: `anon`, `authenticated`, `postgres`, and `service_role`. The effective concern is the client roles `anon` and `authenticated`: newly created public tables may inherit overly broad grants unless the default ACL is narrowed or each object's ACL is explicitly corrected as part of creation.

The same owners' sequence (`S`) defaults include SELECT, UPDATE, and USAGE for `anon` and `authenticated`. Sequence privileges can permit direct sequence inspection or advancement; they should not be granted to browser roles without a specific requirement.

The same owners' function (`f`) defaults include EXECUTE for `anon` and `authenticated`. Existing reviewed SECURITY DEFINER functions had separately restricted ACLs, but future functions must not rely on defaults. Revoke broad default EXECUTE in a controlled migration and explicitly grant only intended roles after reviewing each function's authorization logic. Take care not to break Supabase-managed functions or existing client RPCs.

## Recommended least-privilege target (proposal only)

Do not apply these recommendations blindly. First map frontend queries, RPC callers, triggers, Edge Functions, and generated client operations against each table.

- Browser roles should generally receive only the operations the app actually performs: SELECT, INSERT, UPDATE, or DELETE as needed, with RLS policies constraining every row operation.
- Do not grant `TRUNCATE`, `TRIGGER`, `REFERENCES`, or `MAINTAIN` to `anon` or `authenticated` for ordinary application use.
- Keep sensitive writes behind narrowly scoped, ownership-checking RPCs where that is the established design (e.g. reviews, safety reports, payment lifecycle, driver verification).
- For the six broad tables, remove unnecessary direct write privileges only after verifying no current client code depends on them. Preserve intended operations such as driver location updates, own-document submission, notification read-state updates, and trip-message insertion.
- Review default privileges for both `postgres` and `supabase_admin` in `public`, not only one owner. Future table defaults should be explicit and minimal; sequence defaults should not expose sequence operations to client roles; function EXECUTE should be granted intentionally after function review.
- Preserve server-side service-role access only in trusted server contexts. Never put the service-role key in `index.html`, browser JavaScript, mobile bundles, or public repositories.
- Validate all proposed changes in an isolated restored test environment first, with regression tests for signup, profile reads, booking creation, driver offers, location updates, messaging, notification state, document submission/review, trip reviews, safety reports, payment checkout/webhook, and admin workflows.

## Required tests before any privilege change

1. Compare all direct Supabase JS table operations and RPC calls in the frontend with intended role privileges.
2. Test as anonymous, ordinary passenger, ordinary driver, and admin accounts.
3. Verify cross-user SELECT/INSERT/UPDATE/DELETE attempts fail for every sensitive table.
4. Verify client roles cannot TRUNCATE, create/replace triggers, or call privileged maintenance operations.
5. Test every SECURITY DEFINER function as wrong user, unauthenticated caller, stale booking participant, and concurrent caller.
6. Create a disposable test table, sequence, and function under each relevant owner in an isolated environment to verify the corrected default ACLs actually take effect.
7. Re-run Supabase security scans and inspect effective privileges after migration.
8. Confirm restore and rollback paths before production changes.

## Conclusion

The immediate priority is the overly broad default ACL for future public tables/functions/sequences, followed by narrowing the six existing authenticated table ACLs. RLS is enabled on all 15 inspected tables and helps constrain ordinary row operations, but it does not make excessive table privileges harmless. This review is not a launch-security certification.

**Status:** read-only audit completed; no live changes made.
