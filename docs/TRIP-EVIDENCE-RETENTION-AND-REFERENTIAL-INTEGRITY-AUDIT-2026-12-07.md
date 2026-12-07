# TIMOVO Trip Evidence Retention and Referential Integrity Audit — 2026-12-07

**Status: live read-only inspection. No production schema, data, or application changes were made.**

## Executive finding

The live database uses cascading foreign keys from bookings and user accounts into operational trip records. Deleting a booking can cascade-delete its trip messages, reviews, safety reports, and booking-linked notifications. Deleting a user can also cascade-delete records where that user is the sender, reviewer, reviewee, reporter, reported person, or notification recipient.

This creates a material evidence-retention risk. In particular, a safety report may disappear when a booking or participant account is deleted. A completed/cancelled booking should not be physically deleted in a way that silently destroys safety or dispute evidence.

## Live schema facts verified

### Foreign-key deletion behaviour

- `trip_messages.booking_id` references `bookings(id) ON DELETE CASCADE`.
- `trip_messages.sender_id` references `auth.users(id) ON DELETE CASCADE`.
- `notifications.booking_id` references `bookings(id) ON DELETE CASCADE`.
- `notifications.user_id` references `auth.users(id) ON DELETE CASCADE`.
- `trip_reviews.booking_id` references `bookings(id) ON DELETE CASCADE`.
- `trip_reviews.reviewer_id` and `reviewee_id` each reference `auth.users(id) ON DELETE CASCADE`.
- `trip_safety_reports.booking_id` references `bookings(id) ON DELETE CASCADE`.
- `trip_safety_reports.reporter_id` and `reported_user_id` each reference `auth.users(id) ON DELETE CASCADE`.
- `trip_safety_reports.reviewed_by` references `auth.users(id) ON DELETE SET NULL`.

### Existing constraints and indexes

- Trip message body is constrained to 1–1,000 trimmed characters.
- Reviews enforce rating 1–5, comment length up to 1,000 characters, no self-review, and unique (booking_id, reviewer_id).
- Safety reports enforce an allowed category, 10–2,000 trimmed description characters, and status in open/under_review/resolved/dismissed.
- Messages have a booking/created_at index and sender index.
- Notifications have user/created_at DESC and booking indexes.
- Safety reports have booking, created_at, reporter, reported user, and reviewer indexes.
- RLS is enabled on all four inspected tables; FORCE ROW LEVEL SECURITY is false. Table owners and SECURITY DEFINER functions may operate under different enforcement conditions, so owner/function behaviour needs separate review.

### Realtime publication

- `trip_messages`, `notifications`, and `trip_safety_reports` are in `supabase_realtime`.
- `trip_reviews` was not in the inspected publication list.
- Publication membership does not itself prove that a client can read an event; table grants, RLS, filters, and client subscriptions still matter.

## Risk assessment

### P0 — Safety evidence can be cascaded away

A booking deletion can remove its safety reports and messages. Account deletion can remove a safety report if the account is either reporter or reported user. This is not a suitable default for incident evidence, serious safety complaints, payment disputes, or property-damage claims.

### P1 — Notification history is coupled to booking/account deletion

Booking-linked notifications cascade with booking deletion, and all notifications cascade with account deletion. This may be acceptable for ordinary disposable notifications, but the retention policy should distinguish operational alerts from evidence or legally relevant records.

### P1 — Reviews may be lost with booking or account deletion

Review records cascade with booking and both participant accounts. Decide whether reviews are ordinary profile content that can be removed, or whether a de-identified aggregate/audit record must survive under a documented policy.

### P2 — Publication and retention controls need explicit ownership

Realtime publication membership, RLS and indexes are present, but there is no retention schedule or archive lifecycle evidenced by this inspection. A growing messages/notifications table will also need a bounded retention and pagination strategy.

## Recommended design

1. **Do not physically delete trip bookings as a routine account-closure or cancellation action.** Prefer account deactivation/soft deletion and restricted access.
2. Preserve safety reports and associated incident metadata under a defined retention policy, including when either participant requests account deletion.
3. Replace direct identity foreign keys in retained evidence with nullable references or controlled pseudonymous identifiers where appropriate, while preserving the minimum evidence needed for safety, fraud, legal and dispute handling.
4. Consider a separate append-only incident evidence/audit record with stable incident ID, booking snapshot, participants-at-the-time, timestamps, status history, and restricted admin access.
5. Define legal hold and escalation rules so evidence is not purged while a report, chargeback, investigation, or dispute remains open.
6. Separate ordinary notifications from critical safety/incident notifications. Critical notices should link to retained incident records, not depend solely on the booking row.
7. Define a retention matrix for messages, notifications, reviews, reports, payment records, and location history. Specify retention start, deletion trigger, legal hold, anonymization, and responsible role.
8. Use soft deletion and a reviewed purge job for eligible records. Purge must check for open incidents/disputes and write an audit event before deletion.
9. Before changing foreign keys, inventory every dependent table, trigger, RPC, admin screen, export, and account-deletion path. Avoid changing a cascade to RESTRICT without first implementing a safe closure workflow.
10. Ensure backups include the retained evidence and test restoration in an isolated environment.

## Required tests

- Deleting or deactivating a passenger account does not silently destroy an open safety report.
- Deleting or deactivating a driver account does not silently destroy an open safety report.
- A booking with an open report or unresolved dispute cannot be hard-deleted.
- A closed booking with no retention hold follows the approved retention schedule.
- A safety report remains accessible to authorized investigators after participant deactivation.
- De-identified records do not expose personal information to other passengers/drivers.
- Ordinary users cannot delete or alter incident evidence.
- Admin evidence access is logged and restricted by role.
- Booking closure, account closure, and retention purge are idempotent and concurrency-safe.
- Realtime subscriptions do not leak report or notification content to non-authorized users.

## Deployment safeguards and limitations

- This is an audit and design recommendation only.
- No records were deleted or modified; no foreign keys or RLS policies were changed.
- Exact historical migration SQL is not currently recovered in the repository. Do not invent a migration from table names or current definitions.
- Require verified database and Storage backup, restore rehearsal, exact migration review, staging tests, and approval before any production schema change.
- Public launch remains blocked by the broader readiness gates documented elsewhere, including payment integrity, exact approved vehicle binding, backup/restore, operational safety, and real-device testing.
