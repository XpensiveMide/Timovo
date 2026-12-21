# TIMOVO single active login policy

TIMOVO requires one active authenticated session per account across every phone, tablet, and browser. This applies equally to passenger and driver accounts.

## Application behavior

- After a successful password sign-in, TIMOVO calls Supabase Auth `signOut({ scope: "others" })` to revoke other refresh-token sessions while preserving the newly authenticated session.
- If revocation fails, TIMOVO signs out the new local session and stops account entry rather than silently allowing a second login.
- A newly created account that immediately receives a session follows the same rule.
- An explicit user sign-out is local to the current session.

## Required Supabase project setting

In the Supabase Dashboard, open **Authentication → Sessions** and enable **Single session per user**.

Supabase documents this setting as available on Pro plans and above. The setting retains the most recently active session and terminates other sessions when the Auth service next checks/refreshes them. It does not proactively destroy existing sessions at the moment the setting is changed.

Reference: https://supabase.com/docs/guides/auth/sessions

## Important JWT limitation

Revoking refresh tokens does not instantly invalidate access-token JWTs already issued to another device. Those JWTs remain valid until their `exp` time. The Supabase single-session control also takes effect when the old session is checked on refresh. Therefore, do not describe this as instantaneous hard revocation until the project-level setting is enabled and end-to-end tests confirm the configured JWT lifetime and behavior.

For a tighter handoff, review the project's Auth → Sessions JWT expiry setting. Supabase recommends not setting it below five minutes in ordinary deployments. Any change to this setting must be assessed for refresh load and long-running requests.

## Release and verification checklist

1. Confirm the Supabase plan supports **Single session per user** and enable it in Auth → Sessions.
2. Confirm the production JWT expiry and document the maximum residual access-token window.
3. Test passenger: Phone A → Phone B; Phone B → browser; browser → phone.
4. Repeat the same sequence for a driver account.
5. On the displaced device, verify the next token refresh signs the user out and account-scoped content is cleared.
6. Verify the new session can still read its own profile, passenger bookings or driver workspace, messages, and permitted actions.
7. Verify a normal sign-out on one device does not revoke the current account's future login ability.
8. Do not release if a displaced session can still refresh or regain access.

No existing account, profile, booking, message, verification record, or financial record needs to be deleted or migrated for this feature.
