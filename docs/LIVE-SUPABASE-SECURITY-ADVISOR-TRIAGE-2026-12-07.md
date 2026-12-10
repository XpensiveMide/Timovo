# TIMOVO live Supabase security-advisor triage — 2026-12-07

Status: read-only audit and triage. No production changes.

## Snapshot

The live Supabase security advisor reported:

- 17 warnings under `authenticated_security_definer_function_executable`
- 1 warning under `auth_leaked_password_protection`

The first warning means signed-in users have EXECUTE permission on public SECURITY DEFINER functions. It does **not**, by itself, prove an authorization bypass. The function bodies and exact grants must be reviewed. In the live ACL snapshot, the listed functions had EXECUTE for `authenticated` and `service_role`, with no `PUBLIC` or `anon` entry shown. The advisor warning is therefore a prompt for per-function review, not proof that anonymous users can invoke these RPCs.

## Function-by-function triage

### Admin-only functions

- `admin_review_trip_safety_report(uuid,text,text)`
- `admin_set_driver_verification(uuid,text)`
- `admin_set_service_city_active(uuid,boolean)`

The inspected function bodies each derive the actor from `auth.uid()` and check membership in `public.admin_users` before applying the privileged operation. Keep this server-side check even if the admin interface also hides controls from non-admin users. Recheck every future change and verify EXECUTE grants. Do not remove the allow-list check merely to silence the advisor.

### User-scoped or participant-scoped functions

- `customer_accept_driver_offer(uuid)`
- `customer_cancel_assigned_booking(uuid,text)`
- `customer_cancel_pending_booking(uuid,text)`
- `customer_get_assigned_driver_details(uuid)`
- `driver_cancel_assigned_booking(uuid,text)`
- `driver_set_availability(boolean)`
- `driver_set_service_area(text,text)`
- `driver_set_vehicle_arrangement(text)`
- `driver_update_trip_status(uuid,text)`
- `get_my_trip_rating_summary()`
- `get_trip_counterpart_profile(uuid)`
- `get_trip_counterpart_reputation(uuid)`
- `submit_trip_review(uuid,integer,text)`
- `submit_trip_safety_report(uuid,text,text)`

These are intentionally callable by signed-in users when the function validates the caller's identity, ownership, trip participation, allowed state transition, and/or role. The inspected excerpts for the booking, trip, profile, review, and safety-report functions contain explicit `auth.uid()` and ownership/participant checks. Continue to review complete definitions before any change; excerpts alone are not a complete security review.

For each function, verify:
1. `auth.uid()` is required and client-supplied actor IDs are not trusted.
2. The target row is constrained to the caller or exact trip participants.
3. Allowed status transitions and inputs are validated server-side.
4. SECURITY DEFINER has a fixed safe search_path (the inspected functions use an empty search_path).
5. EXECUTE is granted only to the required roles; PUBLIC and anon are not granted.
6. No sensitive rows or fields are returned beyond the intended purpose.

Do not blanket-revoke authenticated EXECUTE from these functions: doing so would break legitimate customer and driver workflows. Prefer moving truly internal functions to a non-exposed schema and retaining narrow authenticated RPCs with explicit checks.

## Password protection warning

The advisor reports Supabase Auth leaked-password protection is disabled. This setting checks candidate passwords against a compromised-password corpus. It should be enabled after confirming the current Auth configuration and testing signup/password-change flows. No Auth setting was changed during this audit.

## Recommended next steps

1. Review complete definitions and ACLs for all 17 functions, not only the excerpts returned in this snapshot.
2. Add automated non-admin denial tests for the three admin RPCs and ownership/IDOR tests for each user-scoped RPC.
3. Verify that anon cannot execute any of these RPCs and that PUBLIC has no inherited execute grant.
4. Enable leaked-password protection through the Auth configuration when its effect on signup and password-change UX has been tested.
5. Re-run Supabase security advisors after remediation and record remaining intentional warnings.

## Release impact

This is a warning triage, not a release approval. No production schema, function, grant, Auth setting, account, or deployment was changed. The existing launch NO-GO remains in force until the broader payment, vehicle approval, backup/restore, document validation, safety operations, and real-device blockers are closed.
