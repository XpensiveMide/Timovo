# TIMOVO — administrator access, privileged actions and auditability review

**Date:** 7 December 2026  
**Scope:** Read-only inspection of live Supabase administrator membership schema, RLS, grants, admin SECURITY DEFINER RPCs, SQL logging settings, and the feature-branch admin frontend.  
**Status:** Audit only. No admin membership, Auth settings, database records, GitHub rules, deployment settings or production resources were changed.

## Executive decision

**NO-GO for public launch until administrator authentication, recovery, action accountability and separation of duties are verified and strengthened.**

The live database does not expose administrator membership management to ordinary authenticated users: `admin_users` has only authenticated SELECT grants and own-row SELECT policies; INSERT/UPDATE/DELETE are granted to service_role and postgres, not authenticated. Privileged application RPCs inspected explicitly check membership in `admin_users`.

These are good foundations. But the admin model is only a UUID allow-list, with no role tiers, no visible MFA enforcement proof, no admin session policy verification, no durable application-level action log, and no separation between a person reviewing an incident and the person making an enforcement decision. Current report and driver approval actions are relatively broad.

## 1. Administrator membership protection

Live `admin_users` contains only:
- `user_id` (UUID);
- `created_at`.

Authenticated has SELECT only. The two SELECT policies allow a user to see their own membership row. No authenticated INSERT, UPDATE or DELETE grant/policy was found. service_role and postgres hold management grants.

**Positive:** a normal logged-in customer cannot grant themselves admin membership through the exposed table permissions inspected.

**Limit:** service-role and database owner credentials remain highly privileged secrets. Their custody, rotation and access history cannot be verified from this database schema audit.

## 2. Privileged RPC checks

The inspected admin SECURITY DEFINER functions check that `auth.uid()` is non-null and exists in `admin_users` before proceeding:
- `admin_set_driver_verification`;
- `admin_review_trip_safety_report`;
- `admin_set_service_city_active`.

These functions use an empty search_path and schema-qualified object references, which is a positive hardening pattern.

However:
- driver approval/rejection accepts a target ID and status, with no mandatory decision reason or independent second approval;
- safety report review accepts under_review/resolved/dismissed and an optional note, without a strict transition graph or mandatory resolution/dismissal reason;
- service-area activation/deactivation has no durable application-level actor/reason event;
- no admin action event table or immutable audit stream was found in the inspected public schema.

## 3. Admin frontend

The admin dashboard:
- checks the signed-in user's own `admin_users` row before loading admin content;
- lists driver applications and offers approve/reject controls;
- opens document signed URLs for review;
- lists safety reports and offers status controls;
- manages service-area activation.

The frontend membership check is useful for presentation, but it is not the security boundary. The database RPC membership checks and RLS are the actual authorization controls.

No MFA enrollment/challenge flow, TOTP/WebAuthn check, step-up authentication, privileged session timeout, dual approval, or admin action history was found in the inspected `index.html`.

## 4. Authentication and MFA verification limits

The frontend uses Supabase email/password sign-in and sign-out. No explicit MFA/TOTP/WebAuthn client flow was found.

The SQL inspection does not establish the live Supabase Auth project settings, whether MFA is required by policy, whether all administrator accounts have enrolled factors, password/confirmation requirements, session lifetime, refresh-token rotation, or recovery settings. These must be checked in the Auth dashboard and with a controlled admin test account before launch.

Do not assume MFA is enabled or disabled based only on the absence of frontend code. Treat administrator MFA enforcement as **not verified**.

## 5. Database logging and auditability

The live PostgreSQL settings inspected show:
- `ssl = on`, minimum TLS protocol TLS 1.2;
- `log_statement = ddl`;
- `pgaudit.log = none`;
- no application-level append-only admin action history table was found in the inspected public schema.

DDL logging does not provide a complete record of who approved a driver, opened a document, dismissed a safety report, or changed a service area. PostgreSQL server logs and provider audit logs require separate review; this audit did not retrieve or inspect those logs.

## 6. Least privilege and separation of duties

Recommended role tiers:
1. **Support:** can view limited customer support context, cannot approve drivers or alter safety outcomes.
2. **Document reviewer:** can view assigned verification evidence and submit a review decision, but cannot change account enforcement.
3. **Safety investigator:** can review incident evidence and record findings, but cannot erase evidence or silently reinstate an account.
4. **Enforcement approver:** can approve proportionate restrictions with a reason and linked case; high-impact/permanent removal requires a second authorized reviewer.
5. **Platform owner:** tightly limited break-glass access, strongly authenticated and independently logged.

For a small early-stage operation, these can initially be assigned to a small number of trusted people, but sensitive actions should still be logged, and high-impact decisions should require a second review where practicable.

## 7. Required admin security controls

P0:
- require MFA for every administrator, preferably phishing-resistant passkeys/WebAuthn where supported, with a tested recovery process;
- use separate everyday and privileged accounts;
- require fresh step-up authentication for high-risk actions;
- define short privileged session duration and rapid revocation;
- log every privileged action in append-only events: actor, action, target, before/after state, reason, linked case, timestamp, request ID and outcome;
- prevent admins from editing/deleting audit events through normal application roles;
- require mandatory reasons for safety report resolution/dismissal, driver approval/rejection and account restrictions;
- use second-person approval for permanent removal, high-risk reinstatement, payout/refund overrides and admin membership changes;
- alert on new admin membership, repeated failed privileged actions, unusual document access and mass changes;
- periodically review active admins and immediately revoke departing staff.

P1:
- use assigned-case access for sensitive identity documents;
- log document view/download events without recording the document contents;
- add break-glass access with expiry, reason and after-action review;
- test backup/restore for the audit log;
- ensure user-facing messages never reveal internal investigation notes or reporter identity.

## 8. Required tests before release

1. Ordinary authenticated user cannot insert/update/delete/truncate admin membership.
2. A non-admin cannot invoke any admin RPC successfully.
3. A removed admin loses access immediately, including existing sessions and Realtime subscriptions.
4. Every admin has MFA enrolled and required by project policy; recovery is tested.
5. High-risk action requires fresh authentication.
6. Every admin action writes a durable immutable audit event, including failed attempts where appropriate.
7. Admin cannot edit/delete their own audit history.
8. Sensitive documents are visible only to assigned authorized reviewers and access is logged.
9. A reviewer cannot silently change their own decision history.
10. Permanent removal and high-risk reinstatement require second approval.
11. Service-role and database credentials are stored outside client code, access-limited and rotated.
12. Incident report and driver approval workflows remain secure under concurrent admin actions.

## 9. Safe implementation sequence

1. Verify exact Auth MFA, session and recovery settings in the Supabase dashboard without changing production.
2. Verify current GitHub branch protection and Cloudflare production access separately; this database audit does not prove those external controls.
3. Establish a verified backup and staging restore.
4. Design append-only admin action events and least-privilege role tiers.
5. Add server-side mandatory reasons, dual control for high-impact decisions and document access logging.
6. Require admin MFA and step-up auth with tested recovery.
7. Run authorization, session revocation, audit integrity and incident workflow tests.
8. Train the people who will operate support and safety review before launch.

## Release decision

**NO-GO.** Admin membership is better protected than a client-editable role flag, and the inspected admin RPCs check allow-list membership. But administrator MFA/session policy is not verified, privileged actions lack a durable application audit trail and mandatory reasons, and the admin workflow lacks sufficient separation of duties.

No production migration, database write, Auth setting change, admin membership change, GitHub ruleset change, deployment or live trip was performed.
