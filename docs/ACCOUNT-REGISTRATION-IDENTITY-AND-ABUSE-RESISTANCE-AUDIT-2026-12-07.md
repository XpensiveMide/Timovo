# Account registration, identity, and abuse-resistance audit

**Date:** 2026-12-07  
**Scope:** Read-only review of the TIMOVO registration frontend, profile policies, and account bootstrap functions.  
**Change status:** Documentation only. No account records, Auth settings, SQL, policies, or production deployments were changed.

## Executive summary

The current registration flow creates a Supabase Auth account using email and password only. The database bootstrap trigger creates a customer profile and assigns the initial role as `customer`. This is a useful safe default: users do not self-select administrator or driver roles during public signup.

Profile access is restricted to the authenticated user's own row for normal reads and updates, and database triggers protect role/system fields from profile-editor changes. However, TIMOVO does not yet have a complete, verified account-trust and abuse-response lifecycle for phone verification, duplicate identity handling, passenger restrictions, driver onboarding, account recovery, and administrator access.

## Verified current controls

1. Frontend `register()` calls `db.auth.signUp({email,password})`; it does not submit a user-selected role or public driver approval.
2. The `handle_new_user()` trigger inserts a `profiles` row with the new Auth UUID, supplied full name from user metadata if present, phone from Auth, and hard-coded role `customer`.
3. `protect_profile_role()` rejects role changes through profile updates.
4. `protect_profile_system_fields()` rejects client-side role and account-created timestamp changes when an authenticated user updates their own profile.
5. Profile RLS currently allows authenticated users to select and update only their own profile row.
6. Public driver registration is separately constrained to create a pending, unavailable driver row for the signed-in user's own UUID. Driver approval is an administrative action, not a signup choice.
7. Admin membership is stored in a separate `admin_users` table; users can read only their own membership row through the listed policies.

## Gaps and risks

### P0 — Contact verification is not established by the profile record

A phone value in Auth/profile data is not proof that the user controls that phone number. The reviewed registration call does not request or enforce a phone OTP.

**Required design:** use a verified contact channel before sensitive actions. Keep email confirmation and phone verification status distinct. Do not infer phone verification from a non-empty phone field. Do not expose OTPs or verification secrets in client logs.

### P0 — Account restrictions need a server-side gate

The reviewed profile schema has no passenger/driver conduct status, suspension reason, restriction expiry, reviewer, or appeal lifecycle. A frontend-only disabled button would be bypassable.

**Required design:** create a separate, auditable account safety status model with role/context-specific restrictions, clear effective dates, reason codes, reviewer, and appeal state. Enforce booking creation, driver offers, online availability, trip messaging, and other sensitive actions on the server. Preserve access to support and appeals while restricted. A passenger restriction must not automatically imply a driver restriction, or vice versa, without a documented basis and human review.

### P1 — Duplicate-account handling needs careful identity proof

Supabase Auth uniqueness for an email address does not prevent one person from creating multiple accounts using different email addresses or phone numbers. Automatically merging accounts based on matching names, device fingerprints, IP addresses, or unverified phone strings can wrongly combine different people and expose private trips or messages.

**Required design:** do not auto-merge accounts. Verify ownership of both accounts and use a controlled support/admin process to resolve duplicates. Prevent one verified phone from being attached to multiple active accounts only after OTP proof and a documented recovery path. Preserve booking, payment, safety-report, and evidence ownership during any approved account merge.

### P1 — Account recovery and session revocation need explicit controls

The current frontend supports email/password registration and sign-in flows, but this audit did not establish the live Auth project's confirmation policy, password strength/leaked-password settings, MFA enrollment, rate limits, session lifetime, or compromised-account response.

**Required design:** inspect the actual Auth settings before changing them. Require strong password handling and abuse throttling; require MFA for administrators; revoke sessions on confirmed compromise and serious account takeover; notify users of security-sensitive changes. Never reveal whether a sensitive email/phone is registered through public error messages.

### P1 — Public profile exposure should remain minimal

Normal profile RLS is own-row only. Trip counterpart details are returned through a separate RPC for an assigned active trip. Do not weaken profile RLS to make names or contact details globally searchable. Provide only the minimum trip-specific identity/contact details to the assigned counterpart for the necessary trip period.

### P1 — Admin access must be strongly protected and auditable

Admin membership is separate from user-editable profile roles, which is good. The audit did not establish mandatory MFA, admin session revocation, two-person approval for high-impact actions, or a durable admin action audit trail.

**Required design:** enforce MFA for admin accounts, least privilege, explicit admin membership lifecycle, audit every sensitive action, and require a reason for approvals, rejections, restrictions, refunds, and account merges. Consider dual approval for especially consequential actions.

## Safe implementation sequence

1. Read and record current Supabase Auth settings without changing them.
2. Back up database and Storage and prove restoration before schema or policy changes.
3. Recover exact migration source/history and create a staging test environment.
4. Design verified email/phone state separately from profile contact fields.
5. Design server-enforced account safety restrictions and appeals, with separate passenger and driver contexts.
6. Design account recovery and duplicate-account resolution without unsafe automatic identity matching.
7. Require administrator MFA and audit logging, then test session revocation and role boundaries.
8. Test account signup, email confirmation, OTP verification, duplicate attempts, recovery, locked accounts, restricted passengers, restricted drivers, admin MFA, and data isolation on real devices.

## Explicit non-changes

- No Auth settings were changed.
- No accounts were read or modified.
- No phone numbers, emails, or identity documents were enumerated.
- No SQL or RLS policies were changed.
- No deployment or launch occurred.

## Decision

**NO-GO for treating an email/password signup as a fully verified or trusted identity.** Public signup may remain a basic customer account creation step, but driver activation, administrator access, high-risk account changes, and safety restrictions need stronger verification and server-side enforcement before public launch.