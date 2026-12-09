# TIMOVO Admin Access and Moderation Controls Review — 2026-12-09

## Scope

Read-only inspection of current Supabase RLS policies, grants, and definitions for admin membership, driver approvals, verification-document reviews, safety-report review, and service-area activation. This is not a penetration test. No records, policies, code, storage settings, or deployments were changed.

## Confirmed controls

### Admin membership

- `admin_users` has RLS enabled.
- Authenticated users have SELECT only; no anon grant and no authenticated INSERT, UPDATE, or DELETE grant were found.
- The SELECT policy allows a signed-in user to read only their own admin-membership row.
- The admin UI checks the current user's membership before showing the dashboard. This UI check is not the security boundary; the database policies and RPC checks are.

### Privileged admin RPCs

The following SECURITY DEFINER functions are executable by authenticated users but not by anon or PUBLIC:
- `admin_set_driver_verification`
- `admin_review_trip_safety_report`
- `admin_set_service_city_active`

Each function independently checks `auth.uid()` against `admin_users` before performing its action. The functions use an empty search_path and schema-qualified object references.

### Driver approval

- Driver records are visible to the driver and admins; updates are limited by the corresponding RLS policy to the driver or an admin.
- Driver registration requires the new row to belong to the caller, be pending, and be unavailable.
- Admin approval requires approved records for all four required document types (identity, driver's licence, vehicle registration, insurance) and at least one registered vehicle.
- Approval/rejection forces the driver offline.

**Assessment:** The core approval gate is present. Approval still depends on the correctness and quality of human document review; no independent document authenticity check was demonstrated.

### Verification-document review

- Drivers can submit and read their own document rows.
- Admins can read all document rows and update review rows.
- The update policy requires an admin, `reviewed_by = auth.uid()`, a non-null review timestamp, and an approved/rejected status.

**Gap:** The direct admin UPDATE policy does not constrain every other column to remain unchanged. A privileged admin can potentially alter document identity metadata such as driver_id, document_type, or object_path while reviewing. This is an admin-trust/least-privilege concern, not an unauthenticated access path. Prefer a narrow review RPC that accepts only document ID, decision, and review note, and writes an append-only review event.

### Safety-report moderation

- Safety reports are readable by the reporter and admins.
- The reviewed admin moderation function checks admin membership, restricts status to under_review/resolved/dismissed, limits admin_note to 2,000 characters, and records reviewer and review time.
- It notifies the reporter of the status update.

**Gaps:**
- No SLA, acknowledgement deadline, escalation process, or staffed-response evidence is encoded in the reviewed database workflow.
- The report update and notification are in the same database transaction; if notification insertion fails, the moderation update can roll back. Decide whether notification failure should block the underlying safety case update.
- No append-only moderation history was found in the reviewed function/table fields; the latest status/note overwrites the previous review state.

### Service-area administration

- Service-area rows are publicly readable, which is appropriate for displaying the coverage directory.
- Activation/deactivation is admin-RPC-only.
- Deactivation also takes drivers in that city/state offline.
- Activation is a single admin toggle; the database does not prove that support, verified drivers, emergency handling, or local operations are ready.

**Gap:** Activation needs an operational readiness checklist and recorded approval, not only a toggle.

## Priority recommendations

1. **P0 — Safety operations:** Before accepting real trips, define who monitors safety reports, response hours, acknowledgement targets, escalation, emergency handling, and evidence retention. Do not describe the app as having emergency dispatch unless staffed dispatch is actually operating.
2. **P1 — Verification review RPC:** Replace broad direct document-row updates with a narrow admin review RPC and append-only review history; preserve the original driver/document/object identity fields.
3. **P1 — Safety case history:** Add immutable status-transition events, reviewer identity, timestamps, and notes. Separate the case update from outbound notification delivery with a retryable outbox/queue so a notification outage does not erase the moderation action.
4. **P1 — City activation governance:** Require documented readiness checks and an authorized sign-off before activation; record who activated the city and why.
5. **P1 — Admin account security:** Require strong individual admin accounts, MFA where available, short sessions for privileged work, and periodic removal of former admins. Do not share admin credentials.
6. **P2 — Audit and monitoring:** Alert on admin membership changes, repeated document rejections/approvals, service-area toggles, and safety-case status changes.

## Required tests

- Non-admin cannot call any of the three admin RPCs or update admin-only rows.
- Admin membership cannot be self-created or self-modified through the Data API.
- Admin review cannot silently change a document's driver, type, or object path.
- Driver cannot approve their own documents or driver account.
- Driver approval fails if any required document is missing/rejected or no vehicle exists.
- Deactivating a city takes its drivers offline; activating it requires the documented readiness process.
- A safety-report status change remains recorded even if notification delivery is unavailable, with notification retry tracked separately.
- Every moderation transition is attributable and auditable.

## Change log

- Report only. No database, storage, user data, source code, branch deployment, or production setting changed.
