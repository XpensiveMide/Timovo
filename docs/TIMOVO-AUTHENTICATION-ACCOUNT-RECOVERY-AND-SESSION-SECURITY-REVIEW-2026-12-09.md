# TIMOVO Authentication, Account Recovery and Session Security Review

**Date:** 2026-12-09  
**Scope:** Read-only review of the feature branch frontend and live Supabase database metadata/functions. No authentication settings, accounts, passwords, sessions, secrets, or production data were changed or enumerated.

## Executive summary

The current client implements email/password registration, sign-in, confirmation resend, password-reset request, password update after recovery, and sign-out. It relies on Supabase JS client defaults for session persistence and token refresh. The database has useful role-protection controls: new profiles are assigned the customer role by a database trigger; profile role changes are blocked; driver approval and protected driver fields are guarded; and admin functions check membership against the admin allow-list.

This is a useful baseline, but the audit cannot certify the live Auth project's security configuration from the connected database interface. Dashboard-level controls such as password policy, email confirmation, SMTP, rate limits, CAPTCHA, MFA enrollment/enforcement, session lifetime, and redirect allow-list were not exposed through the available project metadata tools. These must be checked in the Supabase dashboard before launch.

## What was inspected

- Feature branch `feature/timovo-live-trip-map`, `index.html` (read-only).
- Supabase project metadata (healthy, PostgreSQL 17).
- Public database function definitions, relevant triggers, and RLS policies for `profiles`, `admin_users`, and `drivers`.
- No user list, credential, secret, auth token, or individual session data was accessed.

## Positive controls observed

1. **Role assignment on registration:** `handle_new_user()` creates a profile with role `customer`; it does not trust a role supplied in user metadata.
2. **Profile role protection:** update triggers reject changes to `profiles.role`. The profile update RLS policy restricts updates to the authenticated user's own profile.
3. **Driver approval protection:** driver registration is constrained to the caller's own ID, pending verification, and offline status. Update policies restrict a driver to their own row or an administrator. Triggers protect verification status and other sensitive fields.
4. **Admin authorization:** inspected SECURITY DEFINER admin functions check `auth.uid()` against `public.admin_users`; admin membership is not derived from user-editable profile metadata.
5. **Password-reset messaging:** reset requests use a generic success message ("If an account exists..."), reducing direct account-enumeration disclosure in the UI.
6. **Recovery flow:** the frontend handles the `PASSWORD_RECOVERY` auth event and calls `updateUser({password})` only after the recovery flow is active.
7. **Sign-out:** the client calls Supabase `signOut()` and reports success only when the call returns without error.

## Findings and launch implications

### P1 — Auth security settings remain unverified

The live Auth configuration was not available through the connected project metadata/database tools. This review therefore cannot confirm:
- Email confirmation is enabled and correctly configured.
- Minimum password length and password complexity policy enforced server-side.
- Leaked-password protection status.
- Email/SMS OTP and password-reset rate limits.
- CAPTCHA / bot protection.
- MFA availability and whether privileged/admin accounts are required to enroll.
- Access-token lifetime, refresh-token rotation, and single-session policies.
- Site URL and redirect allow-list restrict recovery links to trusted TIMOVO origins.
- Production SMTP deliverability and sender-domain configuration.

**Action before launch:** inspect the Supabase Authentication settings and record the actual values. Do not assume client-side validation enforces server-side password rules. Keep secrets private; do not paste service-role keys or SMTP passwords into chat or frontend code.

### P1 — MFA is not implemented in the visible application

No MFA enrollment, challenge, recovery-code, or step-up authentication flow was found in the inspected frontend. The database review also does not establish an MFA requirement for admin accounts.

**Action before launch:** require MFA for administrators and any staff who can review identity documents, safety reports, payments, or driver approvals. Prefer supported Supabase Auth MFA mechanisms and test recovery carefully. Do not make MFA mandatory for all passengers until enrollment and recovery UX is ready.

### P1 — Password reset redirect depends on dashboard allow-list

The client requests password reset with `redirectTo: window.location.origin`. This is convenient across environments, but it is safe only when Supabase's configured Site URL and redirect allow-list are deliberately restricted to TIMOVO's approved production and preview origins. A broad wildcard redirect configuration would weaken recovery-link safety.

**Action before launch:** explicitly allow only the known TIMOVO origins needed for production and controlled preview testing. Avoid arbitrary wildcard domains.

### P2 — Client-side password length check is not the security boundary

The frontend checks for at least eight characters on registration and password update. This is useful UX, but a user can bypass browser validation and call Auth APIs directly.

**Action:** configure and verify password requirements in Supabase Auth itself. Confirm the password-update endpoint enforces them server-side.

### P2 — Auth errors are deliberately generic, but operational support is thin

Registration, login, resend, reset, and update flows replace many underlying errors with generic text. This reduces disclosure but makes it difficult for a legitimate user to distinguish a network failure, SMTP delay, rate limit, password-policy rejection, or configuration issue. No support/contact recovery path is visible in the inspected account panel.

**Action:** preserve generic public messages while recording safe diagnostic categories in operational logs; add a clear support route before launch. Never log passwords, OTPs, access tokens, or recovery URLs.

### P2 — Session behavior relies on Supabase JS defaults

The client initializes Supabase with `createClient(URL, publishableKey)` and no explicit auth options. This means session persistence and token-refresh behavior are delegated to the installed Supabase JS defaults. The code listens for `onAuthStateChange`, calls `getUser()`, and refreshes the account UI. No explicit "log out all devices", session list, or session-revocation interface was found.

**Action:** verify the deployed Supabase JS version and current default session behavior. Decide whether sensitive driver/admin actions need shorter sessions or reauthentication. Test sign-out, token expiry, refresh, and recovery on iPhone Safari and Android browsers. Do not implement custom token storage.

### P2 — Account deletion and deactivation lifecycle is not present in the reviewed account UI

No self-service account deletion/deactivation path was found in the inspected account panel. The wider schema review also found safety-report records cascading with related account/booking deletion, which makes an unplanned deletion workflow risky.

**Action:** design an account closure process with identity verification, session revocation, payment/refund handling, legal retention, safety evidence preservation, and appeal/support routes before adding deletion. Do not simply delete a user row or cascade away incident evidence.

### P3 — Signup profile metadata is currently limited

The signup call sends only email and password. The database trigger creates the customer profile and accepts optional full name from user metadata, but the current signup call does not supply it; the user completes their profile later. This is not an authorization flaw, but it can leave new profiles incomplete until onboarding is finished.

**Action:** make profile completion an explicit onboarding step before a customer can submit a booking, while keeping all role and verification decisions server-controlled.

## Recommended verification checklist (dashboard / controlled test accounts)

- [ ] Confirm email confirmation policy and test a fresh account from signup through confirmation.
- [ ] Confirm password policy server-side, including rejection of weak or compromised passwords where supported on the current plan.
- [ ] Confirm recovery links work only on approved TIMOVO domains and expire as expected.
- [ ] Verify OTP/reset rate limits and bot protection without attempting abusive traffic.
- [ ] Require MFA for admin/staff accounts; test enrollment, challenge, lost-device recovery, and removal.
- [ ] Verify token refresh and sign-out behavior on iPhone Safari and Android.
- [ ] Test a user cannot change their profile role, driver verification status, or admin membership through ordinary client requests.
- [ ] Confirm admin access is granted only through a controlled administrator process and is promptly revoked when staff leave.
- [ ] Define a safe account closure and evidence-retention policy.
- [ ] Add support escalation for login, email confirmation, and recovery failures.

## Limitations

This was a static code and database-metadata review, not a penetration test. No cross-account login attempts, password spraying, OTP abuse, account enumeration, session hijacking, or destructive account actions were performed. Supabase dashboard-only Auth configuration remains unverified. The review does not establish that an email was delivered or that a recovery link works end-to-end.

## Overall assessment

**Status: Not launch-ready for identity-sensitive public operations until dashboard Auth controls, admin MFA, recovery redirects, and real-device session/recovery tests are verified.** The database role and driver-approval protections are positive foundations. No code or configuration changes were made in this review.
