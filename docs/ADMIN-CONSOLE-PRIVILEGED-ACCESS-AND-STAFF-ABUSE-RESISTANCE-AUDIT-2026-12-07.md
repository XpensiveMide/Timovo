# TIMOVO admin console, privileged permissions, and staff-abuse resistance audit

**Date:** 2026-12-07  
**Scope:** Read-only review of the development-branch admin UI and live Supabase policies, table privileges, triggers, and privileged RPC definitions.  
**Change status:** Documentation only. No staff account, approval, report, document, service area, database record, or production setting was changed.

## Executive assessment

**Admin membership is protected against ordinary self-service escalation, and the privileged RPCs inspected check membership server-side. However, the admin workflow is not yet sufficiently accountable or hardened for public operations.** The largest gaps are missing immutable administrative audit history, overly broad document-row mutation capability for admins, weak separation of staff duties, and incomplete operational controls around sensitive data.

This is a focused source/database review, not a penetration test or certification.

## Controls verified

1. **Admin membership table:** authenticated users can read only their own admin membership row. Authenticated table-level INSERT, UPDATE, and DELETE privileges on `admin_users` are false. This prevents ordinary users from simply inserting themselves as admins through the exposed client API.
2. **Privileged RPC membership checks:** inspected `admin_set_driver_verification`, `admin_review_trip_safety_report`, and `admin_set_service_city_active` are SECURITY DEFINER functions that independently check `auth.uid()` against `admin_users`. They set an empty search_path and use schema-qualified references.
3. **Driver approval checks:** `admin_set_driver_verification` only accepts approved/rejected, requires the four document types (identity, driver's licence, vehicle registration, insurance) to have approved review status before approving, and requires at least one vehicle. It forces the driver offline on status update.
4. **Document review RLS:** document SELECT and UPDATE policies require admin membership; drivers can insert only their own pending document row and view their own rows.
5. **Safety report visibility:** admins can read reports; reporters can read their own reports. The reviewed admin RPC validates allowed report states and limits admin-note length.
6. **Service-area activation:** the reviewed RPC checks admin membership, limits the operation to Nigerian service-city rows, and takes drivers in a deactivated city offline.
7. **Admin UI check:** the browser checks for a matching `admin_users` row before loading the admin console. This is only a UI gate; the database policies and RPC checks are the actual security boundary.

## Findings and risks

### P0 — No durable administrative audit log was found

The inspected schema search found no audit/admin-action log table. The reviewed RPCs update driver status, safety report status, and service-city activation, but do not create a durable before/after record identifying the staff actor, target, reason, timestamp, and request/correlation ID.

**Risk:** after a disputed driver approval, document decision, safety report outcome, or service-area change, TIMOVO may not be able to reconstruct who did what and why. Notifications are not an audit trail.

**Required control:** append-only audit events written in the same transaction as each privileged mutation. Include actor ID, action, target type/ID, old/new values (with sensitive fields redacted), reason, timestamp, and correlation ID. Ordinary admins must not update/delete audit events. Restrict audit reads to a separately authorized oversight role. Alert on unusual admin activity.

### P0 — Admin document-row UPDATE is broader than the review action

The current admin document UPDATE policy checks that the actor is an admin and that the resulting row has a valid review status, reviewer ID, and review timestamp. The client review action intends to update only `review_status`, `review_note`, `reviewed_at`, and `reviewed_by`. The policy itself does not establish immutability for document identity fields such as `driver_id`, `document_type`, `object_path`, or `submitted_at`.

**Risk:** a compromised or mistaken admin client could alter the metadata that ties a sensitive file to a driver or document type. The Storage object is separate from the database row, so changing metadata could confuse the evidence chain.

**Required control:** move review into a narrow SECURITY DEFINER RPC that updates only the permitted review fields, validates allowed state transitions, records the actor and reason, and writes an audit event. Make submission identity fields immutable after insert. Avoid broad direct UPDATE for authenticated staff.

### P1 — No clear staff role separation

The UI and database checks use membership in a single `admin_users` table. The reviewed workflow does not demonstrate separate permissions for document reviewers, safety case handlers, service-area operators, finance staff, and super-admins.

**Risk:** one compromised staff account may have more access and power than required, including viewing identity documents and confidential safety reports while changing operational settings.

**Required control:** least-privilege roles and scoped permissions. Separate sensitive document access, safety case handling, service-area configuration, finance operations, and staff administration. Require two-person approval for especially consequential actions such as granting/revoking admin access, reactivating a suspended staff member, or approving high-risk operational changes.

### P1 — Admin console exposes sensitive data and needs access discipline

The admin UI loads up to 100 safety reports including descriptions and participant IDs, and creates five-minute signed links to private driver documents. This is useful for review but highly sensitive. A five-minute link is still a bearer link while valid.

**Required control:** require MFA for every admin, short session lifetime and reauthentication for sensitive actions, minimal per-case access, access logging for every document view/download, no copying signed URLs into tickets or chat, and a defined retention/deletion schedule. Do not expose unnecessary personal data in list views.

### P1 — UI action confirmation is not sufficient protection

The admin UI uses browser confirmation prompts and client-side button states. These improve usability but do not provide transaction safety, two-person approval, reason capture, or immutable evidence. A browser prompt can be bypassed.

**Required control:** server-side authorization and state validation for every action, reason required for rejection/override, idempotent action requests, audit record, and explicit approval workflow for high-impact changes.

### P1 — Safety report review state is permissive

The reviewed RPC accepts `under_review`, `resolved`, and `dismissed`, but the inspected function does not enforce a strict transition graph or require a resolution/dismissal rationale. It overwrites the current status and note.

**Required control:** enforce transitions (for example, submitted → under_review → resolved/dismissed), preserve prior decisions in an append-only case history, require rationale for resolution/dismissal, support reopening and appeal, and prevent an administrator from silently rewriting a prior outcome.

### P1 — Direct table privileges need continued RLS review

The authenticated role has table-level UPDATE/DELETE privileges on `driver_verification_documents` and `trip_safety_reports`, while the currently inspected RLS policy set does not expose general driver/report-owner update or delete policies. RLS currently blocks operations without a matching policy, so this is not a confirmed bypass. However, broad grants make future policy mistakes more dangerous.

**Required control:** after backup and migration provenance are established, replace broad table grants with least-privilege column/RPC access. Test anonymous, ordinary customer, driver, admin, and revoked-admin behavior against the live policies. Do not blanket-revoke privileges without reviewing all dependent app flows.

### P1 — Admin identity and MFA status must be verified

The UI identifies drivers and reports primarily by UUID rather than a useful verified staff review identity. Prior readiness review noted that MFA enrollment was not confirmed for configured accounts.

**Required control:** enforce MFA at the Auth/session layer for staff, verify enrolled factors and assurance level server-side for sensitive RPCs, display only the minimum verified identity information required, and alert on role changes and new admin sessions.

## Important non-findings

- No evidence was found that ordinary authenticated users can insert themselves into `admin_users`.
- No evidence from this review proves an ordinary user can invoke the inspected privileged RPCs successfully without admin membership.
- The presence of table-level UPDATE/DELETE grants alone does not bypass RLS. The current policy set must be considered alongside grants.
- This review did not test stolen admin sessions, compromised email accounts, social engineering, provider dashboard access, or Cloudflare/GitHub owner access.

## Required admin abuse test plan

1. Anonymous and ordinary customer call each admin RPC.
2. Driver calls each admin RPC.
3. Former admin whose membership was revoked calls each RPC using an old session.
4. Ordinary user attempts INSERT/UPDATE/DELETE on `admin_users`.
5. Admin tries to rewrite document driver ID, type, object path, and submission time while reviewing.
6. Driver attempts to change or delete an already submitted document record.
7. Admin changes a safety report directly from submitted to resolved/dismissed and omits rationale.
8. Two admins concurrently review the same document/report.
9. Admin accesses a document URL after expiry and after permission revocation.
10. Admin session without MFA attempts sensitive actions.
11. Admin changes a service city without a reason or required readiness evidence.
12. Audit log records every allowed and denied privileged action without storing raw document contents or secrets.

## Safe remediation order

1. Complete database and Storage backup and prove restoration to a disposable environment.
2. Recover exact migration history before designing production DDL.
3. Design append-only audit events and least-privilege staff roles.
4. Replace direct document review UPDATE with a narrow audited RPC and immutable submission fields.
5. Add strict safety case transitions, rationale, appeal/reopen history, and access logs.
6. Verify MFA and session assurance for all staff accounts.
7. Run the abuse test plan in staging using separate customer, driver, admin, and revoked-admin test accounts.
8. Obtain explicit approval before any production migration or staff-role change.

## Explicit non-changes

- No admin membership was added, removed, or changed.
- No driver, document, safety report, or service city was approved, rejected, or modified.
- No document was opened or downloaded.
- No database policy, grant, function, or trigger was changed.
- No staff account, MFA setting, secret, deployment, or production configuration was changed.

## Release gate

**TIMOVO should not open public driver onboarding or sensitive operational administration at scale until privileged actions are auditable, staff access is least-privilege and MFA-protected, and sensitive document metadata cannot be rewritten during review.**