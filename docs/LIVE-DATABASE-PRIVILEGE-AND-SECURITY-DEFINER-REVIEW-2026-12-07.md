# TIMOVO — Live Database Privilege and SECURITY DEFINER Review

**Date:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of public-table RLS flags, effective table privileges, table ACL entries and selected SECURITY DEFINER function definitions.  
**Change status:** No grants, policies, functions, rows, settings or deployments were changed.

## Executive summary

The review found a high-priority least-privilege issue: the PostgreSQL `authenticated` role has effective `TRUNCATE` privilege on six sensitive public tables:

- `driver_locations`
- `driver_verification_documents`
- `notifications`
- `trip_messages`
- `trip_reviews`
- `trip_safety_reports`

The ACL inspection shows explicit `authenticated` grants for TRUNCATE on those tables. A separate `has_table_privilege` check returned true for all six and false for `anon`.

RLS is enabled on all 15 inspected public tables. However, PostgreSQL table-level TRUNCATE is not filtered by row-level security. The presence of this database privilege is therefore unnecessary and should be removed after a verified backup and regression plan.

**Important qualification:** this inspection establishes the database role's effective privilege. It does not demonstrate that a normal browser user can issue arbitrary SQL through the public Supabase REST interface, nor does it show that any user has used TRUNCATE or deleted data. No destructive test was attempted.

## 1. RLS status

RLS was enabled on each of these 15 public tables:

`admin_users`, `bookings`, `driver_locations`, `driver_offers`, `driver_verification_documents`, `drivers`, `notifications`, `profiles`, `service_cities`, `trip_messages`, `trip_payment_attempts`, `trip_reviews`, `trip_safety_reports`, `trip_updates`, and `vehicles`.

None of these tables had FORCE ROW LEVEL SECURITY enabled in the inspected catalog snapshot. Table owners and privileged service roles may have different RLS behavior; this review did not attempt to bypass or test policies.

## 2. Confirmed excessive privileges

For each of the six tables listed above:
- `has_table_privilege('authenticated', ..., 'TRUNCATE')` returned true.
- `has_table_privilege('anon', ..., 'TRUNCATE')` returned false.
- `pg_class.relacl` expanded to an explicit authenticated ACL entry for TRUNCATE.

Other broad table privileges such as REFERENCES and TRIGGER also appeared in the authenticated ACL for these tables. They should be reviewed alongside TRUNCATE as part of a least-privilege grant matrix. Do not blanket-revoke all privileges: some legitimate application operations rely on INSERT, UPDATE or DELETE with RLS and triggers.

## 3. SECURITY DEFINER review

The live catalog returned 28 public SECURITY DEFINER functions in the inspected scope. Their function configuration showed an explicitly set empty search_path (`search_path=""`) or `pg_catalog` for the inspected functions. This is a positive hardening measure against search-path object substitution.

Selected functions were read in full:
- `admin_set_driver_verification`: requires signed-in user and membership in `admin_users`; checks the four required document categories and at least one registered vehicle before driver approval; sets driver unavailable.
- `admin_set_service_city_active`: requires signed-in user and admin membership; validates the city and forces drivers in a deactivated area offline.
- `admin_review_trip_safety_report`: requires admin membership; restricts status to the known values and writes a reporter notification. It still lacks a strict transition graph and immutable review history as noted in the earlier audit.
- `customer_accept_driver_offer`: verifies booking ownership, pending/unassigned state, driver approval/availability and active service area; locks booking, driver and offer rows. It does not bind an individually approved vehicle or check the one-active-trip invariant.
- `driver_set_availability`: checks approved driver, vehicle arrangement, existence of a vehicle and active service city. It does not check for an already active trip or vehicle-specific approval.
- `driver_update_trip_status`: checks assigned driver and ordered trip status progression.
- `submit_trip_safety_report`: verifies the caller is a participant, validates category and description, and records the report.
- `customer_get_assigned_driver_details`: limits access to the booking's customer and an active assigned trip, but selects the driver's most recently created vehicle rather than a vehicle ID immutably bound to that booking.
- `get_trip_counterpart_profile`: limits access to trip participants and assigned/completed trip states.

For the selected administrator and participant-detail functions, the catalog showed authenticated EXECUTE true and anon EXECUTE false. This is consistent with the functions performing their own caller/role checks. The complete 28-function set still needs individual review; no blanket EXECUTE revocation is recommended.

## 4. Recommended repair design — not applied

1. After verified DB and Storage backup, remove authenticated TRUNCATE from the six named tables in a reviewed migration.
2. Review and remove unnecessary authenticated REFERENCES and TRIGGER privileges on the same tables, after confirming no supported client workflow depends on them.
3. Build a table-by-table privilege matrix from actual application operations and RLS policies. Retain only required table privileges.
4. Review all SECURITY DEFINER functions individually for caller identity, ownership, role checks, search_path, object qualification, row locking, state transitions, data returned and execute grants.
5. Add tests that assert authenticated and anon roles cannot TRUNCATE sensitive tables, cannot access another user's rows, and cannot invoke privileged operations without the proper role.
6. Keep service_role and postgres privileges distinct from user-facing authenticated privileges; never expose service-role credentials to browser code.
7. Recheck Supabase Security Advisor after the migration in an isolated environment, then after a separately approved production rollout.

## 5. Stop gates

- No live GRANT/REVOKE statements were run.
- No destructive permission test was attempted.
- Do not apply the privilege repair to production until Phase 0 migration provenance, full backup and successful restore are complete.
- Do not disable RLS or broadly revoke authenticated privileges as a shortcut.
- Do not claim this finding proves a breach or data loss.

## Conclusion

**Priority: P0 least-privilege repair before public launch.** The confirmed authenticated TRUNCATE grants are excessive for user-facing application roles and should be removed safely after backup. RLS and function-level caller checks are useful protections, but they do not make these grants appropriate.
