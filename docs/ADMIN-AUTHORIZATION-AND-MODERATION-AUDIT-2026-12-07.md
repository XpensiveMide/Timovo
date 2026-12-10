# TIMOVO Admin Authorization and Moderation Audit

**Audit date:** 2026-12-07  
**Environment:** Connected production Supabase project, read-only inspection  
**Repository branch:** `feature/timovo-live-trip-map`  
**Status:** Findings and remediation plan only. No production SQL, policy, grant, row, or application changes were made.

## Executive summary

The live database has a useful foundation for admin moderation:

- `admin_users.user_id` is the administrator allow-list and is protected by RLS.
- Authenticated users can read only their own admin membership row.
- The allow-list has no authenticated INSERT, UPDATE, or DELETE table grant.
- Driver-document review and trip-safety report review functions explicitly check `auth.uid()` against `public.admin_users`.
- Review functions record `reviewed_by` and `reviewed_at`.
- Driver-document review updates are restricted by an admin-only RLS policy; driver submissions must begin in pending state with review metadata empty.
- Trip-safety reports are readable by their reporter and admins; the admin review function validates status values and writes a notification to the reporter.

This is a positive baseline, but it is not yet a complete moderation-control system. The main remaining work is to reduce unnecessary table privileges, standardize privileged-operation auditing, and test the complete admin workflow and abuse cases.

## Verified live findings

### 1. Administrator allow-list

Table: `public.admin_users`

- Primary key: `user_id`, foreign key to `auth.users(id)`.
- RLS is enabled.
- Authenticated SELECT policies allow a user to see only their own membership row. Two policies express effectively the same self-read rule; this is redundant but not an authorization bypass.
- Authenticated has SELECT only. The live table grants show no authenticated INSERT, UPDATE, DELETE, or TRUNCATE privilege.
- The table is writable by privileged database/service roles only in the inspected grants.

**Assessment:** Good separation for the admin allow-list. Keep membership changes out of ordinary client-side flows. Require an audited, trusted operator process for adding/removing admins, and verify session revocation when an admin is removed.

### 2. Driver document review

Table: `public.driver_verification_documents`

Columns include document type, private object path, review status, review note, submitted time, reviewed time, and reviewer ID.

- RLS is enabled.
- Drivers can insert their own documents only when status is `pending`, `reviewed_at` and `reviewed_by` are null, and review note is null.
- Drivers can read their own document records.
- Admins can read all document records.
- The admin UPDATE policy requires an admin allow-list row and requires the new row to carry the current admin ID, a non-null review timestamp, and an approved/rejected status.
- A path constraint binds the first object-path segment to the driver ID.
- A unique constraint prevents reusing the same object path.
- Document types and review statuses have database CHECK constraints.

**Important hardening item:** Authenticated has broad table-level privileges, including DELETE and TRUNCATE, while the inspected RLS policy set has no driver/admin DELETE policy. RLS should block ordinary row-level DELETE/UPDATE paths without a matching policy, but TRUNCATE is a table-level operation and is not governed by row policies. PostgREST's ordinary table API does not expose arbitrary SQL/TRUNCATE, so this is not evidence that a normal client can invoke TRUNCATE through the REST API. It is nevertheless unnecessary privilege and should be removed from authenticated, along with any other unused table privileges, after confirming every legitimate client operation.

### 3. Trip safety reports

Table: `public.trip_safety_reports`

- RLS is enabled.
- Reporters can SELECT their own reports.
- Admins can SELECT all reports.
- Constraints validate category, description length, status, and reviewer foreign key.
- The submission RPC checks the authenticated caller is the passenger or assigned driver on the booking, validates category and description, and records the other participant as the reported user.
- The review RPC checks the caller against `admin_users`, permits only `under_review`, `resolved`, or `dismissed`, bounds the admin note, records reviewer and timestamp, and notifies the reporter.

**Important hardening item:** Authenticated has broad table-level grants including DELETE, UPDATE, and TRUNCATE, but the inspected policy set contains no direct authenticated UPDATE or DELETE policy. As above, row-level operations should be blocked by RLS; TRUNCATE is not governed by RLS and should not be granted to authenticated clients. Keep report status changes exclusively in the reviewed admin RPC.

### 4. Privileged function exposure

The following live functions are SECURITY DEFINER with an empty search_path and explicit `auth.uid()`/admin allow-list checks where they perform admin actions:

- `admin_review_trip_safety_report(uuid,text,text)`
- `admin_set_driver_verification(uuid,text)`
- `admin_set_service_city_active(uuid,boolean)`

The report submission function is also SECURITY DEFINER and validates authenticated trip participation.

Inspected ACLs show EXECUTE granted to authenticated, service_role, and postgres; no PUBLIC or anon EXECUTE grant was present in the effective ACLs. This means an ordinary signed-in user can reach these RPC endpoints, but the admin functions' internal allow-list checks are the authorization boundary. Keep those checks in the database even if the UI hides admin controls.

**Hardening recommendation:** Add automated tests proving a non-admin authenticated user cannot call any admin RPC successfully. Consider revoking EXECUTE from service_role only if no server-side caller needs it; do not remove a required caller's permission without tracing Edge Functions and application call sites. Maintain explicit grants in future migrations rather than relying on project-wide defaults.

### 5. Scope and evidence limits

This audit returned live definitions and policy metadata for the admin allow-list, driver verification documents, and trip-safety reports. The filtered query did not return a matching listing-report or buyer-verification table, so no conclusion is made about those workflows. Their exact live table names and application usage must be identified before changing them.

The audit did not inspect Storage object policies, admin UI route guards, MFA/session configuration, audit-log retention, or every privileged function in the database. Those remain separate verification tasks.

## Recommended remediation order

1. **Privilege minimization:** inventory actual client operations for the two reviewed tables, then revoke unused authenticated privileges (especially TRUNCATE and direct DELETE/UPDATE where not needed). Preserve the exact SELECT/INSERT access required by the UI and RPC workflow.
2. **Admin audit trail:** create or confirm an append-only admin action log recording actor, action, target type/ID, timestamp, outcome, and safe metadata. Never copy identity documents, tokens, payment secrets, or full sensitive payloads into the log.
3. **Admin lifecycle:** require MFA for privileged admin accounts where the plan supports it; document admin onboarding/offboarding, revoke sessions after removal, and use least-privilege named admin accounts.
4. **Review workflow:** standardize pending → under_review → approved/rejected/resolved/dismissed transitions, immutable actor/time fields, bounded notes, and user notifications. Avoid allowing admins to silently rewrite submitted evidence.
5. **Rate limits and abuse controls:** rate-limit safety report submission and document upload; prevent duplicate spam without blocking legitimate repeat incidents.
6. **Admin UI:** treat the UI as presentation only. All privileged writes must remain server/database authorized and must fail closed when the user is not an admin.
7. **Coverage:** identify and audit listing moderation, buyer verification, seller verification, account suspension, dispute/refund actions, and admin-user management before launch.

## Required tests before any production remediation

- Anonymous caller cannot read admin tables or invoke admin review RPCs.
- Signed-in non-admin cannot approve/reject a driver, change a service city, or review a safety report.
- Admin can perform only valid status transitions and every successful action records the correct actor and server timestamp.
- Driver cannot set their own document review fields or replace an approved document record's review metadata.
- Reporter cannot change or delete report status, reviewer, or admin note through direct table requests.
- A report participant cannot submit a report for a booking they do not belong to.
- Admin removal immediately blocks new privileged actions; session behavior is verified.
- Notification failure behavior is explicit and does not leave a partially committed review.
- No client-facing role has table-level TRUNCATE or other unused privileges.
- Existing verification and report screens continue to work after privilege minimization.

## Production safety decision

**No production change was made.** Do not apply a blanket revoke or rewrite policies based only on this audit: first trace the live client calls and test against a disposable restored database. The existing full backup and successful restore rehearsal remain outstanding prerequisites. This document is a branch-only audit artifact, not a production migration.

## Documentation reference

Supabase's current API security guidance explains that grants control whether a role can reach a table/function, while RLS controls which rows can be accessed. It also recommends explicit minimal grants and careful review of SECURITY DEFINER functions. See:

- https://supabase.com/docs/guides/api/securing-your-api
- https://supabase.com/docs/guides/database/functions
- https://supabase.com/docs/guides/observability/advisors
