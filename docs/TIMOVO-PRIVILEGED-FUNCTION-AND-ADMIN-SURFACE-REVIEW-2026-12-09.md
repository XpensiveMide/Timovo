# TIMOVO Privileged Function and Administrator Surface Review — 2026-12-09

## Scope and safety
Read-only inspection of PostgreSQL function definitions and EXECUTE privileges in the existing Supabase project. No function was invoked for mutation, no SQL/schema changes were made, no user records were changed, and no deployment occurred.

## Inventory result
The inspection identified 29 SECURITY DEFINER functions in the public schema at the time of review. For these functions:
- No function in the returned inventory was executable by the `anon` role.
- No function in the returned inventory retained EXECUTE for `PUBLIC`.
- Three administrator RPCs were executable by `authenticated`; all three explicitly check the caller's `auth.uid()` against `public.admin_users` before performing their privileged action.
- Other authenticated SECURITY DEFINER RPCs are user/driver/passenger workflows and require separate ownership/participant validation review. The presence of `auth.uid()` in a definition is not by itself proof that every object identifier is properly authorized.

## Administrator RPCs reviewed

### `admin_review_trip_safety_report`
- Requires a non-null authenticated user and a matching `admin_users` row.
- Restricts status to `under_review`, `resolved`, or `dismissed`.
- Limits admin note length and records reviewer identity/time.
- Not dynamically executed in this review.

### `admin_set_driver_verification`
- Requires a signed-in user with a matching `admin_users` row.
- Restricts requested status to approved/rejected.
- Before approval, checks approval of identity, driver's licence, vehicle registration, and insurance documents, plus existence of a registered vehicle.
- Sets driver unavailable when changing verification status.
- Not dynamically executed in this review.

### `admin_set_service_city_active`
- Requires a signed-in user with a matching `admin_users` row.
- Requires a non-null city and status and restricts the target to a Nigerian service area.
- Deactivating a city also marks matching drivers unavailable.
- Not dynamically executed in this review.

## Related trigger functions

### `protect_driver_sensitive_fields`
The trigger function blocks a non-admin authenticated user from changing protected driver fields, including verification status, identity/creation fields, and availability unless the expected internal transaction setting is enabled. The function is SECURITY DEFINER and has no direct EXECUTE grant to anon/authenticated/PUBLIC in the inspected inventory; it is intended to run as a trigger. Its behavior under every possible service-role and trigger execution path still needs controlled testing.

### `notify_new_trip_safety_report`
This SECURITY DEFINER trigger inserts a receipt notification for the reporter and a new-report notification for each row in `admin_users`. It has no direct client EXECUTE grant in the inspected inventory. The notification is not evidence that a human support team has received, acknowledged, or acted on the report.

## Privilege summary
The current function grants are encouraging: the reviewed SECURITY DEFINER functions were not directly callable by anonymous users, and PUBLIC EXECUTE had been revoked. Three authenticated admin RPCs have explicit database membership checks. This does not replace function-by-function authorization review of all authenticated RPCs or isolated negative/positive testing.

## Remaining launch gates
1. Verify privately that the sole `admin_users` row belongs to the owner's own account. This review intentionally does not print user UUIDs or email addresses.
2. Review all authenticated SECURITY DEFINER functions for object ownership, participant membership, state transitions, and parameter validation.
3. Test admin and non-admin behavior with separate accounts in an isolated environment; do not use production mutation calls as a test.
4. Confirm trusted backend/service-role credentials are never exposed in client code, browser storage, logs, or public repositories.
5. Complete verified database, Auth, and Storage backups and a restore rehearsal before any production permission change.

## Conclusion
The current inspected function grants and the three admin RPC membership checks provide useful defense-in-depth. The review is static/read-only and does not establish that every RPC is secure, that the sole admin row belongs to the owner, or that operations staff are available to respond to safety reports. No production changes were made.
