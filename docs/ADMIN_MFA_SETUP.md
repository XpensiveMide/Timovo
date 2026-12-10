# TIMOVO administrator security — phone setup guide

This guide separates protection of the Supabase control panel from protection of TIMOVO app administrators.

## 1. Protect the Supabase dashboard account now

The Supabase organization connected to TIMOVO currently reports the Free plan. No paid upgrade has been made.

Using your iPhone:
1. Open Safari and sign in to the Supabase Dashboard at https://supabase.com/dashboard.
2. Open your account/profile menu.
3. Open **Account settings** → **Security**.
4. Find multi-factor authentication (MFA) and enable an authenticator-app / TOTP factor.
5. Add a backup authenticator factor if Supabase offers the option. Keep the backup on a separate, secure device or in a trusted password manager.
6. Sign out and sign back in to confirm that the second factor is requested.

Do not send your QR code, authenticator secret, one-time code, password or recovery material to anyone, including ChatGPT.

This protects the Supabase dashboard account used to manage the project. It does **not** automatically require TIMOVO passengers, drivers or app administrators to use MFA.

Official guide: https://supabase.com/docs/guides/platform/multi-factor-authentication

## 2. Leaked-password protection

The live Supabase Auth advisor reports this feature is disabled. Supabase's current documentation says leaked-password protection is available on the Pro plan and above. The connected organization currently reports Free, so this feature is not eligible on the present plan. No upgrade has been initiated.

If the organization later upgrades to Pro or above, the project owner can open the project in Supabase Dashboard → Authentication → Settings / Password Security and enable leaked-password protection.

Official guide: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection

## 3. TIMOVO app-admin MFA — not yet enforced

This is separate from Supabase dashboard-account MFA.

Before calling TIMOVO app-admin MFA active, the application and database must:
- Provide TOTP factor enrollment for each user in the `admin_users` allow-list.
- Require a TOTP challenge after primary sign-in when an admin has enrolled a factor.
- Require a verified session with JWT assurance claim `aal2` before every privileged admin RPC and admin-only data access path.
- Prevent an `aal1` session from using admin screens, private applicant contact lookup, document review, safety report review, service-area activation or driver approval.
- Test with separate admin and non-admin accounts, including an admin who has not enrolled MFA, an admin at `aal1`, and an admin at `aal2`.

This implementation has not yet been completed or tested. Do not treat the current admin allow-list as MFA enforcement.

Official guide: https://supabase.com/docs/guides/auth/auth-mfa

## 4. Release boundary

Do not use the live production database as a test environment. TIMOVO currently has no isolated Supabase staging project. No MFA enforcement, plan upgrade, production migration, PR merge or production deployment was performed while preparing this guide.
