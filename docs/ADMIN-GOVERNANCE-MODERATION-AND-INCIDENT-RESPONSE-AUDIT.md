# TIMOVO admin governance, moderation and incident-response audit

**Date:** 2026-12-07
**Status:** design/audit only; no production mutation
**Branch:** `feature/timovo-live-trip-map`

## Executive result

Read-only inspection of the live Supabase database and security advisors confirms a usable starting point for admin authorization and trip-safety reporting, but not a complete moderation/incident-response control system. No production settings, policies, data or functions were changed.

## 1. Live controls verified

### Admin membership
- `public.admin_users` currently contains only `user_id` and `created_at`.
- RLS permits an authenticated user to SELECT only their own membership row.
- Authenticated users have SELECT privilege; INSERT/UPDATE/DELETE grants were not found for authenticated. Database owner and service role retain administrative grants.
- The current authorization model is a simple allow-list lookup against `admin_users`, not a role hierarchy. There is no recorded role, permission scope, invitation/approval workflow, expiry, or admin audit history in this table.
- Admin membership changes should remain a trusted owner/service-role operation, never a user self-service action.

### Trip-safety reports
- `public.trip_safety_reports` stores booking, reporter, reported user, category, description, status, admin note, created/reviewed timestamps and reviewer.
- RLS currently allows admins to read all reports and reporters to read their own. No direct authenticated insert/update/delete policy was found; submission and review are performed through RPC functions.
- `submit_trip_safety_report` checks authentication, category allow-list, description length (10–2,000), and that the reporter is a passenger or assigned driver on the booking. It inserts a report and notifies the reporter and all admins.
- `admin_review_trip_safety_report` checks that the caller is in `admin_users`, allows status `under_review`, `resolved`, or `dismissed`, bounds admin note to 2,000 characters, updates reviewer/time and notifies the reporter.

### Existing privileged functions
- `admin_set_driver_verification` requires an allow-listed admin and checks approved document types before driver approval. It forces the driver offline when changing verification status.
- `admin_set_service_city_active` requires an allow-listed admin and forces affected drivers offline when a city is deactivated.
- These functions use SECURITY DEFINER and an empty search_path. They explicitly check `auth.uid()` and `admin_users` membership. The security advisor correctly flags authenticated EXECUTE on SECURITY DEFINER functions as a review warning; this is not, by itself, proof of an authorization bypass because these functions perform internal admin checks. Keep anon EXECUTE revoked and test non-admin calls. Review whether each function needs authenticated EXECUTE at all.

## 2. Gaps and risks to close

1. **No durable admin action audit log.** Current report rows show the latest reviewer/status, but do not preserve every status transition or prior note. Driver verification changes and service-city activation changes likewise need a searchable, append-only event history.
2. **Report review concurrency.** The review function updates by ID without first locking and validating the current state. Concurrent reviewers can overwrite one another. Use `SELECT ... FOR UPDATE`, validate allowed state transitions and return a conflict if already finalized or changed.
3. **No explicit report SLA/escalation.** Open safety reports need queue age, severity, assignment, escalation deadline, and a defined urgent-incident path. A report notification alone is not incident response.
4. **No verified rate-limit/duplicate controls in the report RPC.** Add per-user and per-booking throttling with server-side enforcement, safe duplicate detection, and monitoring. Do not silently discard credible safety reports.
5. **Admin account hardening is not evidenced.** Require MFA for every admin, use separate named accounts, least privilege, session revocation on removal, recovery codes stored securely, and a documented emergency access process. Avoid shared admin logins.
6. **No role separation.** Introduce narrowly scoped roles (e.g., safety reviewer, driver verifier, support, super-admin) only when each permission boundary is clearly defined. Default-deny new permissions.
7. **Sensitive data minimization.** Limit report descriptions, phone numbers, identity documents, and internal notes to staff with a legitimate case need. Never expose private evidence through public storage or customer-facing RPCs.
8. **No retention/closure policy.** Define retention for safety reports, verification documents, admin audit records, and account deletion requests; legal holds and incident records need separate treatment.
9. **Leaked-password protection is disabled.** Supabase Auth security advisor reports this. Enable compromised-password checks when available in the project's current plan/settings, then test signup, password change and recovery flows. This is an account-security improvement, not a replacement for MFA.
10. **Security advisor warning count.** The current advisor reports 17 SECURITY DEFINER functions executable by authenticated users plus the leaked-password warning. Each function needs an intentional exposure decision, explicit caller authorization, least-privilege grants, and negative tests. Do not blanket-revoke all functions: customer/driver RPCs are required by the app. Do not blanket-allow them either.

## 3. Required implementation design

### Admin action ledger
Create an append-only audit table in a protected schema or with strict RLS:
- event ID, actor user ID, action key, target type/ID, timestamp;
- prior/new state for non-sensitive fields;
- bounded reason and correlation/request ID;
- no passwords, tokens, raw identity documents, or unnecessary report contents.

Only trusted server-side admin workflows may append. No authenticated UPDATE/DELETE. Provide a narrowly scoped admin audit reader. Record at least admin membership changes, driver/document/vehicle review, safety report transitions, service-city changes, account restrictions, and payment/refund interventions.

### Report lifecycle
- Define explicit transitions: open → under_review → resolved/dismissed; allow reopen only through a separate audited action with reason.
- Lock the report row before transition; require reviewer identity from auth.uid(), not client input.
- Preserve every transition in the audit ledger.
- Require a meaningful note for dismissal and urgent categories; bound all input.
- Add queue ownership, severity, created/updated timestamps, SLA and escalation metadata.
- Notify the reporter only with safe status updates; do not reveal internal notes or staff identities unnecessarily.

### Admin authorization
- Keep `admin_users` writes owner/service-role controlled.
- Add named role/scope mapping with explicit grants, not broad boolean flags, when operationally needed.
- Enforce MFA at the identity/authentication layer for admin accounts and verify fresh session before high-risk actions where supported.
- On admin removal: revoke active sessions, remove allow-list membership, invalidate cached authorization, and review outstanding cases.
- Use a break-glass process with short-lived access, alerting and mandatory post-event review.

### Rate limits and abuse
- Apply server-side limits to safety report submissions and admin login/action patterns.
- Preserve evidence and return a clear safe message when throttled.
- Alert on repeated reports targeting one account, multiple accounts from one session/device, admin privilege changes, unusual export/read volume, and mass status changes. Treat these as review signals, not automatic proof of abuse.

## 4. Verification plan

Before rollout, test:
- anon cannot execute admin RPCs;
- authenticated non-admin cannot review reports, approve drivers/vehicles or activate service cities;
- an admin can perform only their assigned scope;
- a driver/passenger cannot read another user's report;
- reporter cannot change/delete submitted report or see internal admin notes;
- simultaneous reviewers cannot overwrite a finalized decision;
- all status changes create exactly one audit event;
- report throttling does not suppress urgent incident escalation;
- admin removal immediately blocks subsequent privileged operations and sessions are revoked;
- all public RPC grants are intentional and app-critical RPCs still work;
- MFA enrollment, recovery and device-loss procedures work.

## 5. Current security-advisor interpretation

The live advisor output includes:
- 17 SECURITY DEFINER functions callable by authenticated role (WARN);
- leaked-password protection disabled (WARN).

Several listed admin functions have internal `auth.uid()` + `admin_users` checks and empty search_path; the advisor warning should prompt a per-function review, not a blanket change. Anon execution is currently false for the inspected admin RPCs. Any grant change must be based on actual frontend call sites and negative tests.

## 6. Release decision

No public launch or live payment activation is approved by this audit. Existing P0 blockers remain: full database and private Storage backup plus successful restore, payment concurrency/webhook finalization/refund consistency, vehicle approval enforcement, document upload validation, real-device testing, and staffed safety operations/support.

**Production impact: none.** This file is a design record only. No admin permissions, report records, MFA settings, password policy, SQL, RLS, Edge Functions or deployment settings were changed.
