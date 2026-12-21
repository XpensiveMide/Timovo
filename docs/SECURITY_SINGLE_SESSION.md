# TIMOVO single active login policy

TIMOVO requires one active authenticated session per account across every phone, tablet, and browser. This applies equally to passenger and driver accounts.

## Application behavior in this branch

- After a successful password sign-in, TIMOVO calls Supabase Auth `signOut({ scope: "others" })` to revoke other refresh-token sessions while preserving the newly authenticated session.
- If revocation fails, TIMOVO signs out the new local session and stops account entry rather than silently allowing a second login.
- A newly created account that immediately receives a session follows the same rule.
- An explicit user sign-out is local to the current session.

## Current project plan

The connected TIMOVO Supabase organization was checked on 21 December 2026 and is currently on the **Free** plan. Supabase documents its native **Single session per user** setting as available on Pro plans and above, so that project-level setting is not currently available. TIMOVO should not require a paid-plan upgrade if the same security guarantee can be enforced safely at the database and API layers.

Reference: https://supabase.com/docs/guides/auth/sessions

## Server-side enforcement path for the Free plan

Supabase documents that each access-token JWT contains a `session_id` claim matching `auth.sessions.id`. It also documents that sessions affected by sign-out are removed from `auth.sessions`, and that sensitive operations can reject a JWT whose session row no longer exists.

The implementation should therefore:

1. Add a narrowly scoped, non-exposed session-validation helper that checks the authenticated `auth.uid()`, the JWT `session_id`, and the matching `auth.sessions` row. Fail closed when any value is missing or the row no longer exists.
2. Add **restrictive** RLS policies for authenticated access on all user-data tables and private Storage objects, preserving existing ownership, participant, admin-MFA, and public-anonymous access rules.
3. Audit and guard every authenticated-callable `SECURITY DEFINER` RPC, because those functions can bypass ordinary table RLS. The production catalog currently reports **50** public `SECURITY DEFINER` functions executable by the authenticated role; each must be classified as user-facing, internal, or trigger-only and protected appropriately.
4. Add the same live-session validation before any Edge Function uses the service-role client for a user-initiated operation. The current authenticated payment/refund functions call `auth.getUser(token)`, but user identity verification alone does not establish that the session row still exists.
5. Keep webhook and scheduled background functions separate: they use provider signatures or server-side credentials rather than a user's browser session and must not be blocked by a user-session check.
6. Verify that a newly signed-in device can still operate normally and that the displaced device is denied on its next protected database/API operation, even while its old JWT has not expired.

The helper must use a fixed/empty search path, fully qualified object names, minimal grants, and no client-supplied user or session ID. Never expose a service-role key. Do not remove or weaken existing RLS policies.

## JWT limitation

The displaced access-token JWT remains cryptographically valid until its `exp` time. The database session-row check provides immediate rejection for operations that actually consult it; it does not erase cached data already displayed on a device or protect unguarded service-role code. Review every privileged path before claiming complete enforcement. Do not shorten JWT expiry below Supabase's ordinary five-minute minimum recommendation without assessing refresh load and long-running requests.

## Release and verification checklist

1. Implement and test the session helper and restrictive policies in a migration branch; do not apply them directly to production during development.
2. Guard all 50 authenticated-callable `SECURITY DEFINER` functions or document and prove why any specific function is not user-callable.
3. Add session-row validation to each user-authenticated Edge Function that uses service-role access.
4. Confirm the production JWT expiry and document the residual token window.
5. Test passenger: Phone A → Phone B; Phone B → browser; browser → phone.
6. Repeat the same sequence for a driver account.
7. On the displaced device, verify protected reads and writes are rejected immediately by the server, and refresh signs the user out.
8. Verify the new session can still read its own profile, passenger bookings or driver workspace, messages, and permitted actions.
9. Verify ordinary sign-out on one device does not revoke the current account's future login ability.
10. Do not release if a displaced session can still perform protected operations.

No existing account, profile, booking, message, verification record, or financial record needs to be deleted or migrated for this feature.
