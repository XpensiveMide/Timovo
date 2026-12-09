# TIMOVO Driver Verification and Document Storage Safety Review — 2026-12-09

## Scope

Read-only review of the TIMOVO feature branch driver registration and document upload UI, Supabase driver verification schema and RLS policies, Storage bucket configuration and Storage object policies, and the administrator approval function. No code, database, storage objects, user accounts, verification decisions, or production settings were changed.

## Confirmed safeguards

- The `driver-documents` Storage bucket is private.
- Drivers can upload under a folder whose first path segment must equal their authenticated user ID.
- Drivers can read only their own files; administrator reads are limited to users listed in `admin_users`.
- The `driver_verification_documents` table has RLS policies for driver-owned submissions and administrator review.
- Submission records are constrained to the four supported types: identity, driver's licence, vehicle registration, and insurance.
- Review states are constrained to pending, approved, or rejected.
- The object path must begin with the owning driver's UUID, and object paths are unique.
- The administrator approval function checks that all four document types have an approved record and that the driver has at least one registered vehicle before approving the driver. It forces the driver offline on approval/rejection.
- A database trigger sends the driver an in-app notification when a document review status changes.

## Findings requiring attention

### 1. Storage bucket has no server-side upload limits

The private `driver-documents` bucket currently has no configured `file_size_limit` and no `allowed_mime_types`. The browser upload handler accepts PDF, JPEG, and PNG and checks a 10 MB maximum, but browser checks can be bypassed by a modified client or direct API request.

Recommended fix: configure the bucket to allow only PDF, JPEG, and PNG and enforce the intended maximum size server-side. Confirm the chosen maximum is compatible with real identity/vehicle documents and mobile uploads. Keep the client-side check for a helpful user experience, but do not rely on it as the security boundary.

### 2. Failed database insert can leave an orphaned private file

The current upload sequence is:
1. Upload the file to private Storage.
2. Insert the metadata row into `driver_verification_documents`.
3. If the metadata insert fails, attempt to remove the uploaded file.

The Storage object policies currently provide driver INSERT and SELECT, and administrator SELECT. There is no DELETE policy for `driver-documents`. Therefore the browser's cleanup attempt after a failed metadata insert is not authorized and can leave an orphaned private file.

Recommended fix: use a narrowly scoped trusted cleanup path or a server-side upload/metadata workflow with compensating cleanup. Do not solve this by giving all drivers broad delete access to the bucket. Add an orphan-file reconciliation process for authorized administrators/service operations.

### 3. Broad SQL table grants exceed the intended driver workflow

The `authenticated` role currently has table-level DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, and UPDATE privileges on `driver_verification_documents`. RLS policies still restrict ordinary row-level operations, but PostgreSQL TRUNCATE is not governed by row-level security. This table should not grant ordinary authenticated users TRUNCATE or TRIGGER privileges.

Recommended fix: review and reduce table grants to the minimum required by the actual client workflow and administrator review path. Preserve the driver INSERT/SELECT and administrator SELECT/UPDATE behavior through explicit least-privilege grants and RLS. Review default privileges separately so future tables do not inherit broad grants. Do this only after backup and in an isolated environment, then test every role.

### 4. Review history is not a separate audit trail

The current document row stores the latest `review_status`, `review_note`, `reviewed_at`, and `reviewed_by`. The notification trigger informs the driver when status changes, but the schema inspected does not provide a separate immutable history of every review decision or replacement.

Recommended fix: add an append-only review event/audit table in a later additive migration. Record document ID, driver ID, old/new status, reviewer ID, timestamp, and a non-sensitive reason. Avoid copying document contents or identity numbers into the audit log. Define retention and access rules before implementation.

### 5. Sensitive document retention and replacement need a defined lifecycle

The document record references a private Storage path. The current driver UI lists type, status, date, and review note, but no self-service replacement/deletion workflow was identified. The driver-documents Storage policies do not provide driver deletion. This avoids casual removal of evidence, but rejected/expired documents need a clear resubmission and retention process.

Recommended fix: design an explicit resubmission workflow that creates a new immutable file/record version, links it to the prior record, and preserves the review trail. Define how expired, superseded, duplicate, or wrongly uploaded documents are retained or securely deleted under a documented policy. Do not automatically delete records that may be needed for safety, fraud review, legal compliance, or disputes.

### 6. Admin approval gate is valuable but needs end-to-end verification

The approval function checks all four approved document types and at least one registered vehicle before changing driver status. Keep this as a server-side gate. Tests must confirm:
- a driver cannot approve themselves;
- non-admin users cannot review documents or approve drivers;
- a driver cannot change their own review status, reviewer, or review timestamp;
- one approved document cannot satisfy a different document type;
- a rejected/expired document cannot satisfy approval;
- approval leaves the driver offline;
- the driver cannot go online until all required eligibility conditions are met;
- review notification failure behavior is understood and tested.

## Recommended implementation order

1. Complete a full database, Auth, and Storage backup and verify an isolated restore.
2. In a non-production environment, configure bucket MIME/size limits and test uploads from iPhone and Android.
3. Design a trusted orphan-cleanup mechanism; test failed metadata insert and cleanup behavior.
4. Reduce broad table grants and review default privileges; verify RLS and role behavior after each change.
5. Add an append-only document review audit trail and explicit replacement/retention rules.
6. Test the full driver application and admin review lifecycle using separate test accounts.
7. Only after recovery, security, and mobile tests pass should any production rollout be considered, with explicit approval.

## Current decision

No implementation changes were made. Existing driver documents and verification decisions were left untouched. The next safe milestone remains full backup and restore readiness before security migrations or production changes.