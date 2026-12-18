# TIMOVO security review — 18 December 2026

This is a read-only review of the connected production Supabase project. No production settings, SQL, accounts, documents, or data were changed during this review.

## Findings and disposition

### 1. Anonymous public trip-share RPC — intentional, sensitive endpoint

Supabase reports `public.get_public_trip_share(text)` because it is SECURITY DEFINER and callable by anon. Inspection of the live function shows:
- It accepts only a 64-character lowercase hexadecimal token.
- It compares SHA-256(token) with a stored token hash in the private token table.
- It requires the token to be unrevoked, unexpired, and tied to a currently active trip.
- It returns only a shortened trip reference, route/city/state, service and vehicle categories, trip status/times, and a recent driver coordinate when the location timestamp is fresh (within 120 seconds and not more than 30 seconds in the future).
- It does not return driver/passenger names, phone numbers, plate number, or account IDs.

The anonymous RPC is required for a passenger's trusted contact to open a shared trip link without signing in. It should not be blindly revoked. Keep token entropy, hashing, expiry, revocation and minimal response tests as release gates. Review rate limiting and abuse monitoring before public scale.

### 2. SECURITY DEFINER warnings for authenticated RPCs

Supabase flags 50 authenticated-callable SECURITY DEFINER functions. This lint is not proof of a vulnerability by itself: user-facing booking, driver and account RPCs deliberately run with elevated database privileges to enforce ownership and workflow invariants centrally.

Read-only checks confirmed:
- All 12 `admin_*` SECURITY DEFINER functions inspected check the signed-in user against `public.admin_users` and `auth.uid()`.
- The sensitive admin operations call `public.assert_admin_mfa()`, or explicitly enforce JWT `aal2` (including the trip-refund approval/submission/list operations).
- Driver document review, vehicle review, driver verification and service-area controls enforce the admin MFA helper in their function bodies.

The platform linter does not follow helper-function calls, so these checks can still appear as warnings. Before release, retain function-level tests for unauthorized users, non-admin users, and admin users without AAL2. Do not revoke authenticated execution wholesale; it would break legitimate app workflows.

### 3. Private schema tables with RLS and no policies

The advisor reports five tables in the `private` schema with RLS enabled and no policies:
- `timovo_booking_pickup_codes`
- `timovo_driver_location_write_guard`
- `timovo_driver_weekly_goals`
- `timovo_trip_share_tokens`
- `timovo_trusted_contacts`

No policies means default deny for ordinary roles. These tables are intended for SECURITY DEFINER functions and private backend workflows, not direct client access. Keep them outside exposed API schemas and confirm no direct grants are present in the final schema replay.

### 4. Auth leaked-password protection is disabled

Supabase Auth currently reports leaked-password protection disabled. This is a real release hardening item. Enable it in Supabase Authentication password/security settings and then verify signup/password-change behavior. This is a project Auth configuration setting, not a SQL migration; it has not been changed by this review.

### 5. Authentication log review

Recent Auth logs include successful token refresh/login activity and a GoTrue deprecation notice for legacy JWT group-name environment variables. The notice is not evidence of a failed login. Review and remove unsupported legacy environment settings through the supported project configuration before a future GoTrue upgrade, after confirming they are no longer needed.

## Release gate

The security advisor must be re-run after isolated migration replay and after enabling leaked-password protection. Triage every remaining warning with function-level evidence; do not chase a zero-warning score by breaking public trip sharing or legitimate authenticated workflows.
