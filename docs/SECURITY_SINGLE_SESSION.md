# TIMOVO single active login policy

TIMOVO requires one active authenticated session per account across every phone, tablet, and browser. This applies equally to passenger and driver accounts.

## Application behavior in this branch

- After a successful password sign-in, TIMOVO calls Supabase Auth `signOut({ scope: "others" })` to revoke other refresh-token sessions while preserving the newly authenticated session.
- If revocation fails, TIMOVO signs out the new local session and stops account entry rather than silently allowing a second login.
- A newly created account that immediately receives a session follows the same rule.
- An explicit user sign-out is local to the current session.

## Current project plan and native setting

The connected TIMOVO Supabase organization was checked on 21 December 2026 and is currently on the **Free** plan. Supabase documents its native **Single session per user** setting as available on Pro plans and above. Therefore, this native project-level control is not currently available to this project.

If the project later moves to a supported plan, enable it in **Authentication → Sessions**. Supabase says it keeps the most recently active session and enforces the change when sessions are checked/refreshed; it does not proactively destroy already-issued access tokens.

Reference: https://supabase.com/docs/guides/auth/sessions

## Important JWT limitation and release status

Revoking other refresh-token sessions does not instantly invalidate access-token JWTs already issued to another device. Those JWTs remain valid until their `exp` time. Because this project is on the Free plan and cannot currently enable the native single-session control, this branch alone does **not** guarantee that a displaced device immediately loses access to every protected operation.

Before claiming strict one-device-only access or releasing this as complete, TIMOVO needs a server-enforced session fence for sensitive reads and writes (including database policies and Edge Functions), followed by end-to-end testing. Client-side sign-out alone is not a security boundary. Do not weaken existing RLS policies or expose service-role credentials to implement this.

Review the project's Auth → Sessions JWT expiry before release. Do not shorten it below Supabase's ordinary five-minute minimum recommendation without assessing refresh load and long-running requests.

## Release and verification checklist

1. Implement a server-enforced session fence that rejects protected operations from superseded sessions; review every affected RLS policy and Edge Function.
2. Confirm the production JWT expiry and document the maximum residual access-token window.
3. Test passenger: Phone A → Phone B; Phone B → browser; browser → phone.
4. Repeat the same sequence for a driver account.
5. On the displaced device, verify protected reads and writes are rejected immediately by the server, and refresh signs the user out.
6. Verify the new session can still read its own profile, passenger bookings or driver workspace, messages, and permitted actions.
7. Verify a normal sign-out on one device does not revoke the current account's future login ability.
8. Do not release if a displaced session can still perform protected operations.

No existing account, profile, booking, message, verification record, or financial record needs to be deleted or migrated for this feature.
