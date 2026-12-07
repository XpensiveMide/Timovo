# TIMOVO Authentication and Account Security Review

Date: 2026-12-07
Repository: XpensiveMide/Timovo
Production frontend reviewed: `main` at `e160c0f9df3e8fdf79c5b615e2fd3b11eb83a13a`
Supabase project: `xgtqeoeuxlvqwyqyolki` (ACTIVE_HEALTHY)

## Scope and safety

Read-only review of the production `index.html`, relevant database triggers and Auth schema metadata, and available project status. No user passwords, access tokens, refresh tokens, email addresses, identity payloads, or document contents were queried or disclosed. No production data, Auth settings, database schema, policies, functions, or deployments were changed. No login, password reset, confirmation email, or payment was attempted.

## Confirmed strengths

1. The frontend uses Supabase Auth password sign-up, password sign-in, email confirmation resend, password recovery, password update, and sign-out methods.
2. Password recovery uses `resetPasswordForEmail` and displays a non-enumerating success message: it says a link was requested if an account exists, rather than confirming account existence.
3. The password reset panel is only revealed on the Supabase `PASSWORD_RECOVERY` auth event. The new-password UI enforces at least 8 characters.
4. The database has an `AFTER INSERT ON auth.users` trigger calling `public.handle_new_user()`. The function is SECURITY DEFINER with an empty search_path and assigns the profile role as the literal `customer`; it does not trust client-provided role metadata.
5. Profile update triggers prevent ordinary authenticated users from changing the role or account creation timestamp. This complements the previously reviewed column grants and profile RLS.
6. The app listens for `onAuthStateChange`, tracks the current session user, and clears trip-chat Realtime channels when the signed-in user changes.
7. The production Supabase project is currently ACTIVE_HEALTHY.
8. An aggregate-only Auth check returned two accounts, both email-confirmed, with no currently banned accounts. No account identifiers or email addresses were inspected. The MFA-factor aggregate returned no enrolled factors.

## Findings and risks

### A1 — Inconsistent password minimums (frontend confirmed)

- Sign-up accepts a password of 6 or more characters.
- Password recovery requires 8 or more characters.
- This creates inconsistent account security and may conflict with the Auth provider's server-side password policy.
- Recommendation: standardize the frontend on at least 8 characters and verify/enforce the matching server-side minimum in Supabase Auth. Do not change the project setting until the current configuration and recovery impact are confirmed.

### A2 — Leaked-password protection disabled (previous project security lint)

- The earlier Supabase security review reported `auth_leaked_password_protection` as disabled.
- This is an important account-takeover risk because users may choose passwords known from previous breaches.
- Supabase's current documentation says leaked-password protection is available on Pro and above. Since this project must remain free, do not upgrade or enable a paid feature. Keep the limitation documented and compensate with a server-enforced minimum of at least 8 characters, sensible Auth rate limits, email confirmation, and user guidance against password reuse. Revisit only if the project can later fund the feature.

### A3 — Sign-out result is ignored (frontend confirmed)

- `logout()` awaits `db.auth.signOut()` but does not inspect its returned error.
- It then sets the local `currentUser` to null and refreshes the account UI regardless of whether the server-side sign-out succeeded.
- Recommendation: inspect and handle the sign-out error before presenting a successful sign-out state. Do not falsely report success when the Auth request fails. Also verify local UI cleanup on error without assuming the remote session was revoked.

### A4 — Auth callback and recovery redirect configuration not independently verified

- Password recovery redirects to `window.location.origin`.
- This is a reasonable same-origin target only if the exact production and intended preview origins are correctly configured in Supabase's Auth redirect allowlist.
- The available project connector does not expose the full hosted Auth configuration, URL allowlist, email templates, or provider toggles.
- Recommendation: inspect Supabase Dashboard > Authentication > URL Configuration and Email Templates; allow only exact required TIMOVO origins and avoid broad wildcard production redirects. Verify the recovery link returns to the correct deployed app and fires `PASSWORD_RECOVERY` on iPhone Safari and Android Chrome.

### A5 — Email confirmation and CAPTCHA settings are not proven by frontend code

- The frontend handles the no-session sign-up response as a confirmation-email flow and offers resend confirmation.
- That UI behavior does not prove that server-side email confirmation is enabled.
- No CAPTCHA token or CAPTCHA widget is wired into the reviewed sign-up, sign-in, or password-reset calls.
- Recommendation: verify server-side email confirmation is required before accounts can create authenticated bookings, and evaluate Supabase Auth CAPTCHA support for sign-up, sign-in, and recovery. CAPTCHA configuration requires coordinated frontend and dashboard changes and must be tested before deployment.

### A6 — No MFA enrollment observed

- The aggregate query against `auth.mfa_factors` returned no enrolled factors at review time.
- MFA is not necessarily mandatory for ordinary customers, but privileged administrators and support operators should have stronger account protection.
- Recommendation: establish MFA for all admin accounts before launch; ensure admin actions enforce the intended assurance level rather than merely showing an MFA option. Do not force MFA on all customers without a tested recovery/support process.

### A7 — Session lifetime and revocation policy not confirmed

- The frontend creates the Supabase client without explicit Auth options, so it relies on supabase-js defaults for browser session storage and refresh behavior.
- The app responds to auth-state changes, but this code review cannot establish the hosted project's JWT expiry, refresh-token reuse settings, session timeout policy, or whether all devices are revoked after a credential compromise.
- Supabase documentation states default sessions can persist until sign-out or another terminating event. Time-boxed sessions, inactivity timeout, and single-session enforcement are Pro-plan features according to current documentation.
- Since TIMOVO must remain free, do not upgrade for these controls. Retain safe refresh-token reuse detection, use the default practical JWT expiry unless the dashboard shows a safe free setting, and document manual account-compromise response and password-change/session-revocation behavior.

### A8 — Account deletion and recovery support process not found in reviewed frontend

- No self-service account deletion or clear account-recovery/support escalation path was identified in the reviewed authentication section.
- Recommendation: define a privacy-safe account closure process that preserves legally/operationally necessary trip, payment, dispute, and safety records while removing or anonymizing data where appropriate. Do not cascade-delete trip/payment evidence or active-trip records simply to remove a profile.

### A9 — Client-side auth error messages need consistent handling

- Some Auth errors are shown directly to users, while invalid credentials and unconfirmed email receive custom messages.
- Network failures and unexpected exceptions are not consistently wrapped in user-friendly handling in the reviewed functions.
- Recommendation: add guarded try/catch/finally handling, prevent duplicate submissions while requests are in flight, and avoid exposing internal provider details or account-existence signals.

## Recommended remediation order

1. Verify free-tier Auth dashboard configuration (email confirmation, server-side password minimum, exact redirect allowlist, rate limits, email templates, and available MFA options). Do not enable paid-only leaked-password protection or session-lifetime features.
2. A frontend-only hardening patch has now been committed to the existing feature branch: sign-up minimum raised from 6 to 8 characters, password input minlength updated, Auth request exceptions handled with generic user-safe messages, and sign-out now checks the returned error before reporting success.
3. Test new sign-up, confirmation, resend, valid/invalid sign-in, recovery link, expired/reused recovery link, password update, logout under network failure, refresh/reopen persistence, and concurrent sessions on iPhone Safari and Android Chrome.
4. Add admin MFA requirements only after confirming the free-tier approach and recovery process; separately protect the Supabase and GitHub owner accounts with MFA.
5. Re-run RLS and security tests. Do not merge or deploy until a recoverable database backup and tested restore path exist.

## Release status

NOT READY for public launch on the basis of this review. This is a code/configuration audit, not a penetration test or end-to-end Auth test. The frontend hardening patch is on the feature branch only and has not been browser-tested, merged, or deployed. No production Auth settings, database objects, or user accounts were changed.
