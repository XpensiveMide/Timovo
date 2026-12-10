# TIMOVO Account Closure, Data Retention and Deletion Review — 2026-12-09

## Scope
Read-only review of the current `index.html` on `feature/timovo-live-trip-map`, public table metadata, selected foreign-key delete actions, and RLS policies. No account rows, booking details, messages, safety report contents, payment records, private documents, object bytes, or secrets were read. No delete operation was attempted. No SQL writes, code edits, migrations, deployments, account changes, or storage changes were performed.

This is a static review, not a legal opinion or a deletion test. The project has no verified backup/restore yet.

## Executive summary
The current front end has a sign-out flow but no account deletion or account-closure request flow was found in the inspected HTML. The inspected core operational tables expose creation/update/status timestamps but no general-purpose `deleted_at`, `retention_until`, or expiry field in the queried columns. No confirmed automated retention/deletion job was found. The available cron catalog relation `cron.job` was absent in the project connection, so scheduled-job inventory remains unverified.

A direct hard delete of an Auth user would be unsafe as a generic account-closure mechanism: the inspected foreign keys show that it can cascade-delete some evidence, while payment history can block deletion.

## Findings

### RET-01 — No user-facing account deletion or closure request
**Priority: High — must be designed before launch.**

The application source contains a `logout()` function calling Supabase Auth sign-out and refreshing the UI. A search of the inspected source found no `deleteUser`, `auth.admin.deleteUser`, account deletion handler, or account-closure request workflow. No matching public account deletion/removal function was found in the selected database function inventory.

**Recommendation:** Add an authenticated account-closure request process, not a client-side direct Auth deletion. Explain consequences before submission; require re-authentication or other appropriate identity confirmation; immediately prevent new bookings/offers and mark the account for closure; handle active trips, open complaints, payment/refund/dispute obligations, and driver verification; then apply an approved retention/deletion schedule. Provide a status and appeal/contact path. A user must not be trapped in an account they cannot close.

### RET-02 — Auth-user deletion can erase safety and dispute evidence
**Priority: Critical — do not hard-delete users until retention design is implemented.**

The inspected foreign-key delete actions include:
- `trip_safety_reports.reporter_id` → `auth.users.id`: CASCADE
- `trip_safety_reports.reported_user_id` → `auth.users.id`: CASCADE
- `trip_reviews.reviewer_id` and `reviewee_id` → `auth.users.id`: CASCADE
- `trip_messages.sender_id` → `auth.users.id`: CASCADE
- `driver_locations.driver_id` → `auth.users.id`: CASCADE
- `profiles.id` → `auth.users.id`: CASCADE
- `notifications.user_id` → `auth.users.id`: CASCADE
- `trip_payment_attempts.payer_id` → `auth.users.id`: RESTRICT

Consequences:
- Deleting an account can erase incident reports and review/chat evidence associated with that account, including records that may be needed to investigate another person's complaint.
- It can erase location history, profile and notifications.
- A payment attempt referencing the user can block Auth deletion entirely.
- Other FK relationships and triggers must be inventoried before any deletion workflow is designed; this review is not a complete deletion dependency graph.

**Recommendation:** Preserve necessary financial, safety, fraud, and dispute records using a documented lawful basis, access controls, minimisation, and a defined retention period. Where appropriate, pseudonymise or detach identity fields instead of deleting the evidence row. Keep the identity-to-case mapping restricted to authorised reviewers. Never retain more personal information than necessary. The exact retention periods and legal bases must be confirmed for Nigerian operations and any future countries before launch.

### RET-03 — No retention/expiry fields identified in selected operational tables
**Priority: High — data governance gap.**

The queried metadata for core tables included operational timestamps such as booking creation/completion, payment attempt creation/update, document review, message creation, report creation/review, and profile update. No general `deleted_at`, `retention_until`, or expiry field was identified among the selected relevant columns. This is a metadata observation, not proof that no retention controls exist anywhere in the platform.

**Recommendation:** Create a data inventory and retention schedule by category:
- Auth credentials and account identifiers;
- profiles and profile photos;
- driver identity, licence, vehicle, and insurance evidence;
- bookings, offers, payments, refunds, receipts and reconciliation;
- trip messages and location traces;
- safety complaints, investigations, appeals and evidence;
- reviews, notifications, logs and support records.

For each category define purpose, lawful basis, data owner, access roles, retention start event, retention duration, deletion/anonymisation method, legal hold exception, and evidence that deletion completed. Avoid inventing retention periods before legal and operational review.

### RET-04 — Driver verification documents need a separate closure and retention path
**Priority: High.**

The inspected source allows drivers to upload private documents and allows administrators to review them. Drivers can view their own document status; admins can view and review records. No driver-side document removal/replacement flow or user-facing retention notice was found in the inspected source. Driver documents are sensitive identity evidence and should not be treated like ordinary profile photos.

**Recommendation:** Define what happens to rejected, superseded, expired, and approved documents. Restrict access to authorised verification reviewers. Delete or securely expire raw document bytes when the approved purpose/retention period ends, while retaining only a minimal verification outcome where justified. Build a safe replacement process and orphan-file cleanup with server-side authorization. Never give a driver unrestricted deletion of reviewed evidence.

### RET-05 — Trip chat and location data need explicit retention controls
**Priority: High.**

The inspected RLS policies allow trip participants to read trip messages after the trip ends; inserts are limited to active trips. Driver location reads allow a driver to read their own rows, while a passenger's access is limited to their own active assigned trip. The selected table metadata did not show a clear expiry/retention field for either category.

**Recommendation:** Publish a clear retention policy for chat and location history. Keep location data for the shortest period needed for trip operation, safety review, or a documented dispute hold. Consider limiting routine access to completed-trip chat while preserving controlled case access for an active complaint. Ensure deletion stops access and removes associated storage/realtime/cache copies where applicable.

### RET-06 — Payment history needs preservation and a deletion-safe identity model
**Priority: High.**

The foreign key from `trip_payment_attempts.payer_id` to `auth.users.id` uses RESTRICT. That protects payment records from disappearing through a simple Auth-user delete, but it also means account closure may fail unless the payment history and user identity relationship are deliberately handled.

**Recommendation:** Keep a durable financial ledger/reconciliation trail and an appropriately restricted, pseudonymised payer reference. Do not delete or alter successful payment evidence just to close an account. Define how refunds, chargebacks, disputes, statutory accounting, and reconciliation are completed before closure. No refund or payment operation was executed in this review.

### RET-07 — Scheduled cleanup automation not verified
**Priority: Medium.**

An attempt to inspect `cron.job` returned that the relation does not exist in the current connection. Therefore, this review cannot confirm whether a scheduler is enabled elsewhere or whether any external cleanup runs. No cleanup job was confirmed from the available evidence.

**Recommendation:** Inventory Supabase Cron, Edge Functions, external schedulers, and storage lifecycle rules through supported read-only interfaces. If no scheduler exists, design a low-cost, auditable retention worker only after backup/restore and isolated testing. The worker must support dry-run, per-category counts, legal holds, retries, audit records, and a kill switch.

## Recommended account-closure lifecycle
1. User requests closure and sees what will be retained/deleted and why.
2. Re-authenticate and verify account ownership.
3. Set a closure-pending state; prevent new bookings, offers, driver availability and new personal-data collection.
4. Resolve or safely hand off active trips, payment attempts, refunds, complaints, appeals and legal holds.
5. Separate operational identity from evidence records; pseudonymise case/payment references where appropriate.
6. Delete or anonymise eligible profile fields, public photo objects, stale notifications, and expired location/chat/document data according to approved schedules.
7. Preserve only the minimum required financial/safety evidence with strict role-based access and audit.
8. Revoke sessions and credentials and complete Auth deletion only when dependencies and legal holds permit.
9. Notify the user of completion, retained categories and reason, and provide a contact/appeal route.
10. Produce a deletion audit record without retaining unnecessary personal data.

## Mandatory gates before implementation
- Complete verified database, Auth, and Storage backups and test an isolated restore.
- Build the complete FK/deletion dependency graph, including all schemas, triggers, Storage objects, Edge Functions, logs, exports, and external processors.
- Confirm Nigerian data-protection and financial-record requirements with qualified counsel/compliance support; revisit for each future country.
- Decide retention periods and legal-hold rules per data category.
- Implement a reversible closure-pending state before any destructive operation.
- Test synthetic passenger, driver, admin, open-payment, completed-trip, open-safety-case, and appealed-case scenarios in an isolated restored project.
- Prove deletion/anonymisation, access revocation, evidence preservation, idempotency, auditability, and rollback.
- Obtain explicit owner approval before production changes.

## Status
- Read-only static review.
- No account deletion, data mutation, SQL write, migration, code edit, deployment, payment action, or storage change.
- No user records, documents, messages, report contents, payment contents, or storage bytes accessed.
- Full database/Auth/Storage backup and isolated restore remain incomplete.
- No implementation is authorised or safe yet; production remains untouched.
