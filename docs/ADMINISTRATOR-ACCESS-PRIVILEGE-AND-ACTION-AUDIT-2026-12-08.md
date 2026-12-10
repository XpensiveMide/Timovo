# TIMOVO Administrator Access, Sensitive Operations and Auditability Review

**Review date:** 8 December 2026  
**Scope:** Read-only review of the current Supabase project and the feature-branch frontend.  
**Production impact:** None. No accounts, permissions, database rows, schema, secrets or deployments were changed.

## Executive summary

The administrator membership boundary is comparatively well protected at the database layer: authenticated users can read only their own membership row, cannot insert/update/delete administrator membership through ordinary table grants, and the driver-document and safety-report read policies check membership against `admin_users`. The driver-document storage bucket also has an explicit administrator-only read policy.

However, the review found important weaknesses in the way sensitive administrator work is performed and recorded:

1. The frontend reviews driver documents by directly updating the document row. The RLS policy checks that the caller is an administrator and that the resulting review fields are populated, but authenticated users have broad table UPDATE privileges. This is wider than a narrow review command and leaves document metadata and other columns within the update surface.
2. Driver document review writes only the latest reviewer/time/note to the document row. There is no append-only review history or general administrator action log identified.
3. The safety-report review RPC checks admin membership and restricts the allowed status values, but updates only the current report row. No immutable event history was identified.
4. The frontend's driver-document review success message says the driver has been notified. A database trigger does create an in-app notification row when review status changes; this review did not verify push, SMS, email delivery or human acknowledgement.
5. The administrator dashboard's ability to alter service-city configuration was not established in the reviewed frontend section. Database grants show authenticated users have SELECT, not UPDATE, on `service_cities`; a separate privileged backend mechanism would be needed to change it.
6. The admin membership table has two equivalent own-row SELECT policies. This is redundant, not an elevation path.

**Release position:** Do not treat administrator controls as fully production-ready until the direct document-update surface is narrowed, admin MFA/step-up protection is verified, and an immutable administrator action history is implemented and tested.

## What was verified

### 1. Administrator membership

- `admin_users` has row-level security enabled.
- The two SELECT policies both constrain access to `user_id = auth.uid()`. They are functionally equivalent and redundant.
- Authenticated users have SELECT privilege on `admin_users`; no authenticated INSERT, UPDATE or DELETE table grants were present.
- The table grants show INSERT/UPDATE/DELETE for the database owner and service role. These are privileged server-side roles and must remain confined to trusted backend operations and secret handling.
- Admin checks in the inspected security-definer routines query `admin_users` for the current `auth.uid()`.

This supports the conclusion that an ordinary signed-in user cannot simply add themselves to the administrator list through the exposed table API. It does not independently prove that the Supabase dashboard, service-role credentials, deployment secrets or human administrator accounts are secure.

### 2. Driver document review

The frontend's `loadAdminDriverDocuments` flow:

- Lists recent document rows.
- Creates a five-minute signed URL from the private `driver-documents` bucket when an administrator chooses to view a document.
- Offers Approve and Reject actions for pending documents.
- Directly updates `review_status`, `review_note`, `reviewed_at` and `reviewed_by` using the browser's authenticated Supabase client.
- Reloads the document list after a successful update.

Database protections observed:

- Drivers can insert only their own document rows in pending state, with reviewer fields and note unset.
- Drivers can read their own document rows.
- Administrators can read all document rows and update them.
- The administrator UPDATE policy requires current admin membership and requires the resulting row to have an approved/rejected status, the caller as reviewer and a non-null review timestamp.
- The private storage bucket has a policy allowing authenticated administrators to read driver documents, and separate own-folder upload/read policies for drivers.

Important limitation:

- Authenticated has broad table-level UPDATE privilege on `driver_verification_documents`. RLS narrows which rows and resulting values pass, but the browser still uses a general table update operation rather than a purpose-built review RPC.
- The policy does not itself establish immutable document identity or immutable review history. Review fields are stored as the latest state on the same row.
- A narrow server-side review RPC should accept only document ID, decision and note; derive the reviewer from `auth.uid()`; validate the pending-to-final transition; set review timestamp/reviewer; and append an immutable event in the same transaction. Revoke unnecessary direct UPDATE privileges after compatibility testing.
- The UI's signed URL is short-lived, which is preferable to exposing a permanent public URL. The review did not test browser download controls, screenshot prevention (which cannot be guaranteed), or document redaction.

### 3. Driver approval protection

- Driver registration is constrained to the caller's own user ID, pending verification status and unavailable state.
- The driver row update policy permits a driver to update their own row or an administrator to update rows.
- Database triggers protect key driver fields: non-admin callers cannot change verification status, ID or creation timestamp; availability changes are guarded by the driver availability setting and approved status.
- The approval status trigger independently requires administrator membership when verification status changes.

This is useful defence in depth. It does not replace a dedicated administrator action endpoint with explicit transition rules, reason capture and history.

### 4. Safety-report review

The inspected `admin_review_trip_safety_report` security-definer function:

- Derives the acting user from `auth.uid()`.
- Rejects callers who are not in `admin_users`.
- Allows only `under_review`, `resolved` or `dismissed`.
- Limits the administrator note to 2,000 characters.
- Updates the current report row with status, note, reviewer and review time.
- Inserts an in-app notification row for the reporter.

The function uses an empty search path and schema-qualified table references, which is a good hardening practice for a security-definer routine.

The report table has no authenticated UPDATE policy in the inspected policy set, so direct authenticated table updates are not enabled by RLS. The reviewed RPC is the intended review path. However, the function overwrites the current review fields; no append-only review event or administrator action log was found.

### 5. Service-city configuration

- Authenticated and anonymous roles have SELECT access to `service_cities`.
- No authenticated UPDATE table grant was found for `service_cities`.
- The inspected administrator frontend area did not establish a working service-city editing action.
- No administrator audit/event table was found by the reviewed table-name search.

Do not assume service areas can be safely changed from the current admin dashboard. If this control is added, it should be a dedicated admin-only server-side operation with validation, active-trip impact checks, confirmation, and an immutable before/after audit event.

### 6. Notifications and acknowledgement

The `notify_driver_document_review` trigger inserts an in-app notification when review status changes. The notification includes the document type and whether it was approved or needs attention, including the review note for a rejection.

This verifies creation of an in-app notification row only. It does not establish successful delivery to a device, push/SMS/email transport, that the driver opened it, or that a staff member acknowledged any safety report. User-facing wording should distinguish **recorded**, **in-app notification created**, **delivered**, and **acknowledged**.

### 7. Auditability

The reviewed schema search did not identify a dedicated administrator audit/event table. The inspected review paths retain only the latest reviewer, note and timestamp on the primary record.

Recommended immutable event fields:
- event ID and database timestamp;
- actor user ID and authenticated role;
- action name and target entity/ID;
- prior and resulting status or safe before/after values;
- mandatory reason for rejection, suspension or sensitive changes;
- request/correlation ID where available;
- source channel (admin UI or trusted backend);
- no raw identity-document contents, passwords, tokens or unnecessary sensitive data.

The event table should be append-only for application roles, readable only by appropriately authorized administrators, and protected from UPDATE/DELETE by ordinary admin users. High-impact actions should require a second approver where practical.

## Prioritized repair plan

### P0 — before public launch

1. Replace browser-side driver-document UPDATE with a narrow, transactional admin review RPC.
2. Revoke broad authenticated UPDATE privileges that are no longer needed, only after confirming every legitimate write path and preparing rollback.
3. Add immutable administrator action events for driver document decisions, driver approval/rejection, safety-report decisions and any future service-area changes.
4. Verify MFA is required for every administrator account; add step-up authentication for viewing identity documents and high-impact decisions where supported.
5. Test negative cases using a normal customer account, a pending driver, an approved driver and an administrator: direct API calls, forged reviewer IDs/timestamps, cross-user document access, invalid status transitions and attempts to modify service cities.
6. Correct UI wording so it never implies a human team or external notification has received/acknowledged an event unless delivery and acknowledgement are independently confirmed.

### P1 — before expanding administrator operations

1. Add a controlled service-area administration RPC with active-trip safeguards and a before/after audit event.
2. Add two-person approval for administrator membership changes and other high-impact actions.
3. Add report evidence access controls, retention rules and audit events without exposing sensitive evidence broadly.
4. Define administrator access reviews, account offboarding, emergency credential revocation and a documented support rota.
5. Add automated alerts for unusual administrator activity and failed access attempts, without exposing sensitive report contents.

## Explicitly not verified

- Whether MFA is enabled and enforced for every administrator account.
- The full security of dashboard owners, service-role keys, Cloudflare/GitHub secrets or human administrator devices.
- A complete browser/UI audit of every admin screen and every possible action.
- Push/SMS/email delivery or human acknowledgement.
- A real-world adversarial penetration test or concurrency test.
- Whether external operational procedures exist outside the repository/database.

## Safety and change-control note

This was a read-only review. No production permissions, accounts, records, schema, secrets, storage objects or deployments were modified. Findings are based on the inspected feature-branch frontend and live database metadata/function definitions at review time. Recheck before implementing fixes because production schema and feature-branch code can change independently.
