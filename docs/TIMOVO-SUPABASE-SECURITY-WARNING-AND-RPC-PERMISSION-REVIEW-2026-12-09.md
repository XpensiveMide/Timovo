# TIMOVO Supabase Security Warning and RPC Permission Review — 2026-12-09

## Scope and safety

Read-only review of Supabase project `xgtqeoeuxlvqwyqyolki` on 2026-12-09. Queried the current security issue scan, SECURITY DEFINER function definitions and effective EXECUTE privileges, and overlapping public-schema RLS policies.

No SQL, policy, function, Auth setting, secret, Storage object, deployment, or production configuration was changed.

## Findings

### 1. Critical security findings

The current Supabase security scan returned **zero critical findings**. This is a point-in-time result, not a guarantee that the application is secure or launch-ready.

### 2. The 17 authenticated-callable SECURITY DEFINER functions

All 17 functions flagged by the warning were checked for effective privileges and basic defensive structure:

- All 17 are executable by `authenticated`.
- None of the 17 is executable by `anon`.
- All 17 have an explicitly fixed empty `search_path` (`SET search_path TO ''`).
- All 17 function bodies contain an `auth.uid()` identity check/reference.
- The three admin RPCs explicitly check membership in `public.admin_users`.

Functions reviewed:

1. `admin_review_trip_safety_report(uuid,text,text)`
2. `admin_set_driver_verification(uuid,text)`
3. `admin_set_service_city_active(uuid,boolean)`
4. `customer_accept_driver_offer(uuid)`
5. `customer_cancel_assigned_booking(uuid,text)`
6. `customer_cancel_pending_booking(uuid,text)`
7. `customer_get_assigned_driver_details(uuid)`
8. `driver_cancel_assigned_booking(uuid,text)`
9. `driver_set_availability(boolean)`
10. `driver_set_service_area(text,text)`
11. `driver_set_vehicle_arrangement(text)`
12. `driver_update_trip_status(uuid,text)`
13. `get_my_trip_rating_summary()`
14. `get_trip_counterpart_profile(uuid)`
15. `get_trip_counterpart_reputation(uuid)`
16. `submit_trip_review(uuid,integer,text)`
17. `submit_trip_safety_report(uuid,text,text)`

**Assessment:** the generic linter warning is not, by itself, evidence that these RPCs are exploitable. The inspected definitions show authentication checks and safe fixed search paths, with explicit admin membership checks on the administrative RPCs. The customer/driver RPCs also use booking ownership or assigned-driver checks in their inspected logic. However, a text-presence check is not a complete authorization proof; each RPC still needs adversarial tests for wrong-user IDs, stale status, concurrent calls, malformed input, and side effects before launch.

Do not blindly revoke EXECUTE from these functions: the app's current booking, trip, review, safety-report, and driver workflows depend on authenticated RPC calls. Any permission change must be based on a caller inventory and regression tests.

### 3. Multiple permissive RLS policies

Four policy groups account for the duplicate-permissive-policy warning:

- `admin_users` SELECT: two policies have the **identical** predicate `user_id = auth.uid()`. This is redundant and is a low-priority cleanup candidate.
- `driver_verification_documents` SELECT: admin-membership access and own-driver access. These are different intended access paths; PostgreSQL OR-combines permissive policies.
- `trip_reviews` SELECT: admin access, reviewee access, and reviewer access. These are different intended access paths.
- `trip_safety_reports` SELECT: admin access and reporter-own access. These are different intended access paths.

**Assessment:** do not collapse the distinct admin/owner policies without preserving their combined access semantics. The duplicate `admin_users` policy can be removed later in a tested migration, but no change is made in this review.

### 4. Leaked-password protection

Supabase reports that leaked-password protection is disabled. This is an Auth hardening recommendation: it checks proposed passwords against known compromised-password data. It is not evidence that existing passwords have been exposed.

The project is on the Free plan. Do not upgrade or change Auth settings as part of this review. Confirm current plan eligibility and operational impact before scheduling this control.

## Recommended order of work

1. Keep the current RPC permissions unchanged until each caller is mapped and tested.
2. Add focused authorization tests for all 17 RPCs, especially admin-only operations and booking/driver ownership boundaries.
3. Add a migration proposal to remove only the duplicate `admin_users` SELECT policy, after a test environment and restore path exist.
4. Review the three admin RPCs and notification side effects in an isolated environment.
5. Revisit leaked-password protection when plan eligibility and test coverage are confirmed.
6. Re-run the Supabase security scan after any future approved change.

## Verification and limits

- Security scan: zero critical findings; warning set includes leaked-password protection and 17 authenticated-callable SECURITY DEFINER functions.
- Effective privileges: all 17 reviewed functions deny `anon` EXECUTE and allow `authenticated` EXECUTE.
- Function configuration: all 17 have an explicit empty search path.
- RLS: the four policy groups listed above were read directly from `pg_policies`.
- No live database changes were executed.
- This is a targeted review of the warnings, not a full penetration test, independent code audit, or launch certification.
