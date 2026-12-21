# TIMOVO single active login policy

TIMOVO requires one active authenticated session per account across every phone, tablet, and browser. This applies equally to passenger and driver accounts.

## Application behavior in this branch

- After successful password sign-in and phone OTP verification, TIMOVO calls Supabase Auth `signOut({ scope: "others" })` to revoke other refresh-token sessions while preserving the newly authenticated session.
- A newly created account that immediately receives a session follows the same rule.
- On page restoration, an existing `INITIAL_SESSION` is fenced before the account workspace is loaded. This also covers an email-confirmation link that returns an authenticated session.
- If session revocation/validation fails during these entry paths, TIMOVO signs out the local session and stops account entry rather than silently allowing an unverified login.
- Social sign-in remains disabled until its callback path can enforce the same policy.
- An explicit user sign-out is local to the current session.

## Current project plan

The connected TIMOVO Supabase organization was checked on 21 December 2026 and is currently on the **Free** plan. Supabase documents its native **Single session per user** setting as available on Pro plans and above, so that project-level setting is not currently available.

Reference: https://supabase.com/docs/guides/auth/sessions

## Server-side enforcement work in this branch

Supabase JWTs contain a `session_id` claim matching `auth.sessions.id`. A session revoked by sign-out is removed from `auth.sessions`; protected operations can therefore reject old, unexpired JWTs by checking that their session row still exists.

A new migration has been added to this branch only:

`supabase/migrations/20261221000100_enforce_live_auth_session_for_rls.sql`

It:
- creates `private.timovo_session_is_active()`, a narrowly scoped SECURITY DEFINER helper with a fixed search path and minimal execute grant;
- checks `auth.uid()`, the JWT `session_id`, and the matching `auth.sessions` row, failing closed for missing or malformed claims;
- exposes a minimal authenticated-only `public.timovo_validate_active_session()` RPC for user-authenticated Edge Functions to validate the caller's JWT;
- adds a **restrictive** authenticated-only RLS policy to every RLS-enabled table in the public schema and to `storage.objects`. Restrictive policies are ANDed with existing permissive policies and do not grant access themselves; public anonymous profile-photo reads remain public.

The production catalog currently has 25 public tables with RLS enabled, and 14 Storage object policies were inspected. Both migrations have been executed successfully in CI against an isolated synthetic PostgreSQL 16 fixture. This is not a full copy of the TIMOVO production schema. Neither migration has been applied to production.

## Remaining security work before release

1. A second branch-only migration now adds a live-session guard to all **49** authenticated-callable public `SECURITY DEFINER` RPCs other than `get_public_trip_share(text)`. That one is deliberately excluded because it is a bearer-token trip-sharing endpoint intended for a recipient who is not signed in. The migration preserves the existing function bodies and authorization checks, inserts the guard into PL/pgSQL functions, and wraps the three SQL table-returning functions with equivalent PL/pgSQL guards. The migration and assertions pass against the synthetic PostgreSQL 16 fixture in CI; execution against a disposable copy of the complete production schema is still required before release.
2. Add live-session validation before each user-authenticated Edge Function uses a service-role client. The three user-authenticated payment/refund Edge Functions now call `public.timovo_validate_active_session()` after validating the user token. These changes are branch-only and require the migration to be applied before they can work. Review any future user-authenticated Edge Function for the same requirement.
3. The branch migration adds a restrictive authenticated-only session policy to `storage.objects`, preserving public anonymous profile-photo reads. Verify each of the 14 existing object policies still permits only its intended owner, trip participant, or MFA-verified administrator after the new restrictive condition.
4. Keep Paystack webhooks and scheduled background functions separate: they use provider signatures or server-side credentials, not a user's browser session.
5. CI has type-checked the three changed Edge Functions, parsed the migrations, and executed the migrations/assertions against the synthetic PostgreSQL 16 fixture. Still test the migrations and all privileged paths against a disposable Supabase environment before any production application.

The helper uses fully qualified object names, a fixed search path, and no client-supplied user or session ID. Never expose a service-role key. Do not remove or weaken existing RLS policies.

## Production catalog compatibility audit (read-only)

A read-only inspection of the connected production catalog found 49 authenticated-callable public SECURITY DEFINER functions in scope: 46 PL/pgSQL functions and 3 SQL functions. All 3 SQL functions return TABLE and their generated definitions contain the expected `LANGUAGE sql` clause used by the wrapper. Among the 46 PL/pgSQL bodies, 45 have a newline before the executable `BEGIN`; one compact function (`admin_set_service_city_active(uuid,boolean)`) has its executable `BEGIN` on the declaration line and is covered by the migration's compact-body fallback.

This audit confirms the production function-language/return-shape assumptions, but it is not a migration execution. The dynamic rewrite still must run against a disposable copy of the full production schema before release.

## JWT limitation

The displaced access-token JWT remains cryptographically valid until its `exp` time. The database session-row check rejects operations that actually consult it; it does not erase cached data already displayed on a device or protect unguarded RPCs, Storage policies, or service-role code. Review every privileged path before claiming complete enforcement. Do not shorten JWT expiry below Supabase's ordinary five-minute minimum recommendation without assessing refresh load and long-running requests.

## Release and verification checklist

1. Run the migration in a disposable Supabase environment and test valid, missing, malformed, and revoked session claims.
2. Guard all authenticated-callable SECURITY DEFINER functions or document why a specific function is not user-callable.
3. Add and test the session check for private Storage access and every user-authenticated service-role Edge Function.
4. Confirm the production JWT expiry and document the residual token window.
5. Test passenger: Phone A → Phone B; Phone B → browser; browser → phone.
6. Repeat the same sequence for a driver account.
7. On the displaced device, verify protected reads and writes are rejected immediately by the server, and refresh signs the user out.
8. Verify the new session can still access its own profile, bookings/workspace, messages, and permitted actions.
9. Verify ordinary sign-out on one device does not revoke a later login.
10. Do not release if a displaced session can still perform protected operations.

No existing account, profile, booking, message, verification record, or financial record needs to be deleted or migrated for this feature.
