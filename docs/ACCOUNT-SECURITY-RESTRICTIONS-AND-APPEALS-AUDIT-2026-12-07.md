# TIMOVO — account identity, verification, restrictions and appeals audit

**Date:** 7 December 2026  
**Status:** Read-only audit and design recommendations; no production changes  
**Branch:** `feature/timovo-live-trip-map`

## Executive summary

The current account foundation uses Supabase email/password registration and creates a customer profile by default. Driver registration is a separate pending application. Driver verification and document review exist, with admin membership checks in the review RPC. However, the inspected schema and frontend do not demonstrate a complete server-enforced account safety status, misconduct restriction/appeal lifecycle, verified phone/contact process, or multi-factor admin access. Public launch should not rely on client-side hiding or warnings to enforce restrictions.

## Verified findings

### Registration and sign-in

- Frontend registration uses email/password; browser checks a password length of at least eight characters.
- Sign-in uses email/password. A resend-confirmation action exists.
- New profile trigger `handle_new_user()` assigns role `customer` regardless of client metadata, which is a safer default than accepting a user-supplied privileged role.
- The frontend's eight-character check is not proof of server-side password policy. Supabase Auth configuration (password strength, leaked-password protection, rate limits, email confirmation, MFA and session controls) must be independently reviewed and tested.
- No phone OTP or verified phone-number workflow was found in the inspected registration flow.
- No account-level restriction status or appeal flow was found in the inspected profile schema.

### Profiles and roles

- `profiles` includes id, full_name, phone, role, avatar_url and timestamps.
- RLS exposes own-profile SELECT and own-profile UPDATE policies. The inspected role table grants showed SELECT for authenticated users; no general UPDATE grant was listed in that result. The exact effective column/table grants and all role-protection triggers should be rechecked before changing profile permissions.
- Role assignment at signup is hardcoded to customer in the database trigger. Driver status is stored separately in `drivers`; admin membership is stored separately in `admin_users`.
- Do not treat profile role text, user metadata, or frontend state as proof of driver/admin authorization. Server-side membership and verified status must remain authoritative.

### Driver onboarding and verification

- Driver applies by inserting their own driver row with `verification_status='pending'` and `is_available=false`.
- Admin driver verification RPC checks admin membership and requires approved identity, driver's licence, vehicle registration and insurance documents, plus at least one registered vehicle before approving.
- Driver verification status and availability are separate; approval forces driver offline.
- Driver availability RPC checks approved driver status, registered vehicle, supported vehicle arrangement and active service city. Vehicle-specific approval remains a separate gap documented in the vehicle audit.
- Driver document RLS allows owner submission and owner read; admin read and review. Authenticated table-level grants include DELETE, UPDATE and TRUNCATE on the document table, although RLS policies may prevent ordinary row-level misuse. TRUNCATE is not controlled by row-level security; this broad grant should be removed through a carefully tested least-privilege migration after authoritative migration history and backups are recovered.
- Admin document UPDATE policy is broad enough to update a document row when admin review conditions are met; a narrower review RPC and immutable submitted metadata are safer.

### Restrictions and appeals

- No dedicated account safety status such as `active`, `temporarily_limited`, `suspended`, `banned`, or `appeal_pending` was found in the inspected profile/driver schema.
- Existing driver verification rejection is not a substitute for misconduct-based restrictions.
- No complete server-side enforcement matrix was verified for preventing restricted customers from creating bookings, restricted drivers from going online/offering fares, or restricted accounts from messaging/calling.
- No durable account restriction history, reason codes, expiry/review timestamp, evidence linkage, appeal record or independent appeal decision workflow was verified.
- Existing safety reporting and admin report review provide a foundation, but are not a complete account enforcement system.

### Admin protection

- Admin membership is stored in `admin_users`, with own-row read policy and no ordinary authenticated insert/update/delete policy shown in the prior audit.
- Sensitive SECURITY DEFINER functions perform admin membership checks.
- MFA enforcement for administrators, role separation, staff access audit and independent approval for high-impact actions were not verified.
- A single admin allow-list is not sufficient by itself to protect against a compromised admin account.

## Required design

### 1. Separate account state from role and verification

Create a server-authoritative account safety state independent of customer/driver role and driver document verification:
- `active`
- `limited` (specific capabilities disabled)
- `temporarily_suspended`
- `permanently_disabled`
- `appeal_pending` as a workflow state, not automatic restoration

Store effective start/end, reason code, plain-language explanation, evidence references, actor, review date and policy version. Never let a user update their own enforcement state.

### 2. Capability enforcement on the server

Every sensitive operation must check current account status server-side:
- Customer booking creation and offer acceptance.
- Driver availability, offer creation and trip status changes.
- Trip messaging, voice media upload and call signalling.
- Profile/contact changes and payment/refund actions where relevant.

The UI should explain restrictions but cannot be the security boundary. Existing active trips need a safe, human-reviewed treatment; do not abruptly abandon a passenger or driver during a trip. Safety incidents must use the dedicated safe-exit design.

### 3. Fair and proportionate enforcement

- Use documented reason codes and severity levels.
- Distinguish verification failure, fraud indicators, repeated service failure and serious safety threats.
- Use warnings or narrow feature limits for lower-risk issues where appropriate.
- Temporary suspensions must have a defined review/expiry date.
- Serious credible threats may justify immediate temporary protective restrictions pending prompt human review.
- Do not punish good-faith safety reports, emergency cancellations, accessibility needs or legitimate driver unavailability.
- Do not use ratings alone as evidence for serious sanctions.

### 4. Appeals and corrections

- Notify the affected account with a clear reason, duration, affected features and appeal method, unless disclosure would create a safety risk.
- Allow evidence submission and correction of inaccurate records.
- Route appeals to a reviewer other than the original decision-maker where feasible.
- Record appeal submission, acknowledgement, reviewer, outcome, reason and timestamps in append-only history.
- Provide an expected response window and a human support fallback.
- Reinstatement must restore only eligible capabilities after server-side checks; never automatically approve a driver or vehicle merely because an appeal succeeds.

### 5. Identity and contact verification

- Keep email confirmation and consider verified phone OTP before high-risk actions or driver activation.
- Verify phone ownership; do not rely on a typed number or caller ID.
- Avoid collecting unnecessary identity data from customers.
- Driver KYC documents remain private, validated by content/signature and reviewed with least privilege.
- Define document expiry/reverification and account recovery controls.
- Avoid biometric collection unless a lawful, proportionate need and secure process are established.

### 6. Account takeover and session security

- Review Auth password policy, breached-password protection, email confirmation, rate limits, MFA, refresh-token/session lifetime and recovery flows.
- Require MFA for all privileged staff; step-up authentication for high-impact admin actions.
- Notify users of sensitive account changes and provide session revocation/recovery.
- Prevent account enumeration in registration/resend responses.
- Rate-limit login, reset, resend, OTP, booking and report endpoints.
- Use secure recovery that does not depend solely on access to a possibly compromised email/phone.
- Pin and test frontend dependencies; avoid unbounded CDN versions.

### 7. Least-privilege database access

- Remove broad authenticated TRUNCATE/DELETE/UPDATE grants from sensitive evidence tables where not required.
- Replace direct client updates to review metadata with narrow, audited RPCs.
- Make submitted document identity/path metadata immutable to the driver after submission; resubmission should create a new version.
- Review every table's grants, RLS policies, triggers and SECURITY DEFINER functions together; RLS does not constrain TRUNCATE.
- Use staging migrations and regression tests; do not make ad hoc production grant changes.

## Minimum acceptance tests

1. New signup always receives customer-level access regardless of forged user metadata.
2. Customer cannot change role, driver verification, account safety status or admin membership.
3. Restricted customer cannot create a new booking through direct API/RPC calls.
4. Restricted driver cannot go online, submit offers or start new trips through direct API/RPC calls.
5. Existing active trips are handled through the documented safe transition, not abruptly orphaned.
6. Restriction reason, scope, duration, actor and evidence reference are recorded and visible to authorized reviewers only.
7. User can submit an appeal and cannot decide their own appeal.
8. Successful appeal restores only the approved capabilities after fresh eligibility checks.
9. Driver cannot modify approved document metadata or erase review history.
10. Non-admin cannot view another driver's private verification documents or alter review status.
11. Auth brute-force, resend and recovery flows are rate-limited and avoid account enumeration.
12. Admin MFA and session revocation are verified with real test accounts.
13. Anonymous, unrelated authenticated, account owner, driver, reviewer and admin roles are tested against direct API calls.

## Free-first implementation order

1. Recover authoritative migrations and take/restore-test database plus Storage backups.
2. Recheck exact effective grants and profile role-protection triggers.
3. Review and harden Supabase Auth settings without weakening existing account access.
4. Design account status, restriction history and appeals tables/RPCs in a disposable staging project.
5. Add server-side checks to every sensitive operation.
6. Add admin MFA and least-privilege review workflow.
7. Test direct API bypasses and existing active-trip safety handling.
8. Pilot only after independent review and support procedures exist.

## Release decision

**NO-GO for public launch.** Email/password registration and driver verification exist, but account safety restrictions, appeals, verified contact and admin MFA are not verified as complete. Broad authenticated privileges on driver verification documents need least-privilege remediation. No production data, Auth settings, SQL, customer/driver accounts or deployment were changed during this audit.
