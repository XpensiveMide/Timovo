# TIMOVO Authentication, Signup and Account-Protection Review — 2026-12-09

## Executive summary
Read-only inspection of the Supabase security advisor, Auth-related documentation, the `auth.users` signup trigger, profile policies and profile-protection triggers.

Confirmed:
- Supabase Security Advisor reports leaked-password protection is disabled.
- The Auth documentation says leaked-password protection uses HaveIBeenPwned Pwned Passwords and is available on the Pro plan and above. TIMOVO is being kept on a zero-cost approach; this review does not recommend upgrading or enabling any paid feature.
- New Auth users trigger creation of a corresponding `public.profiles` row.
- The signup trigger assigns the initial application role as `customer` in server-side SQL, rather than trusting a role supplied in user metadata.
- Profile reads and updates are restricted to the authenticated user's own profile.
- Two separate BEFORE UPDATE triggers protect the profile role; another protects role and created_at fields.

Not confirmed from the available read-only connector:
- Email confirmation setting and current provider configuration.
- Password minimum length and character requirements.
- Auth endpoint rate-limit values and CAPTCHA/bot protection state.
- User MFA enrollment/enforcement settings.
- Session lifetime, refresh-token rotation and password-change reauthentication settings.
- SMTP configuration and redirect allow-list.
- Whether any account-specific Auth settings differ from Supabase defaults.

No user rows, password hashes, email addresses, sessions, refresh tokens, MFA factors, or secrets were queried.

## 1. Auth advisor result

Supabase Security Advisor currently reports:
- `auth_leaked_password_protection`: warning — leaked-password protection disabled.

Supabase documentation states that the feature checks passwords against the HaveIBeenPwned Pwned Passwords service and is available on the Pro plan and above. Because TIMOVO must remain on the free/zero-cost path, do not upgrade solely for this feature. Treat the limitation as a known risk and mitigate with strong password requirements where available, rate limits, email confirmation, safe recovery flows, and MFA for privileged administrators if supported without additional cost.

The advisor also reports 17 SECURITY DEFINER functions executable by authenticated users. This is a separate database/API warning already covered by prior TIMOVO reports. It must not be addressed by bulk revocation: several functions are intended passenger, driver or admin application RPCs and contain authorization checks. Review individually in an isolated restored environment.

## 2. Signup trigger and initial role

The database contains an enabled trigger:
- Table: `auth.users`
- Trigger: `on_auth_user_created`
- Timing: AFTER INSERT
- Function: `public.handle_new_user()`

The trigger function:
- Inserts a profile with the new Auth user's ID.
- Copies only `full_name` from `raw_user_meta_data`.
- Copies the Auth phone field.
- Hardcodes the initial application role to `customer`.
- Does not use user-editable metadata to assign a privileged role.

The function is SECURITY DEFINER and sets an empty search_path; referenced application table is schema-qualified as `public.profiles`. The function is trigger-oriented, not intended as a user-callable RPC. Its grants and ownership must remain narrowly scoped.

Operational consideration: if profile insertion fails (for example, a schema constraint or unexpected duplicate), Auth user creation may fail as part of the same transaction. Test signup, confirmation, retry and rollback behavior with synthetic identities in an isolated environment.

## 3. Profile authorization

Current `public.profiles` RLS policies inspected:
- SELECT: authenticated user can read only the row where `id = auth.uid()`.
- UPDATE: authenticated user can update only their own row, and the updated row must still have `id = auth.uid()`.
- No direct authenticated INSERT policy was found in the inspected policy list; profile creation is performed by the Auth signup trigger.

Profile update triggers:
- `protect_profile_role_trigger` blocks changes to `role`.
- `trg_protect_profile_system_fields` blocks authenticated changes to `role` and `created_at`.
- `trg_touch_profile_updated_at` updates the timestamp.

The two role-protection triggers overlap for authenticated updates. Do not remove either in production without testing trigger ordering and legacy behavior; this is a cleanup candidate only after backup and isolated regression testing.

## 4. Required Auth configuration review

The available Supabase connector does not expose the project's Auth provider/configuration settings. Database catalog inspection cannot reliably reveal all Auth GoTrue runtime settings. Therefore the items below remain unverified and require read-only review in the Supabase Dashboard:

1. Authentication → Providers → Email:
   - Email confirmation enabled.
   - Password minimum length at least 8; consider stronger requirements compatible with user accessibility.
   - Secure password recovery and approved redirect URLs.
2. Authentication → Rate Limits:
   - Confirm limits for signup, sign-in, OTP, password recovery and verification endpoints.
3. Authentication → Bot and Abuse Protection:
   - Check CAPTCHA support and whether the application can integrate it without a paid dependency.
4. Authentication → Multi-Factor Authentication:
   - Review available TOTP support; prioritize administrator accounts and other privileged roles rather than forcing a costly or burdensome flow on every passenger.
5. Authentication → Sessions:
   - Review access-token lifetime, refresh-token rotation/reuse detection and session revocation behavior.
6. Authentication → URL Configuration / SMTP:
   - Confirm production site URL, allow-listed redirects and reliable email sender configuration. Do not add paid SMTP or external services without explicit budget approval.

Do not change these settings until current values, compatibility with the existing sign-in and email flows, and recovery behavior are understood.

## 5. Zero-cost mitigation priorities

- Keep the project on its current plan; do not upgrade for leaked-password protection.
- Review and strengthen password length/complexity settings if available on the current plan.
- Confirm email confirmation and safe redirect allow-list.
- Verify rate limits and CAPTCHA availability without adding paid services.
- Protect owner/admin GitHub and Supabase accounts with MFA.
- Add an admin-only step-up/MFA requirement if supported at no extra cost and compatible with the existing admin flow.
- Keep service-role credentials and secret keys server-side.
- Test signup/profile creation, duplicate/retry behavior, confirmation, login, logout, password recovery, password change, session revocation and role escalation attempts with synthetic accounts.
- Ensure profile role and privileged authorization are sourced from trusted server/database state, never user-editable `raw_user_meta_data`.

## 6. No-change statement
Read-only advisor, documentation and database catalog/function-definition review only. No Auth settings, passwords, user records, sessions, refresh tokens, MFA factors, profile rows, grants, policies, triggers, functions, secrets, Storage objects, Edge Functions, deployments or infrastructure were changed. No test accounts were created. No backup or restore was executed.
