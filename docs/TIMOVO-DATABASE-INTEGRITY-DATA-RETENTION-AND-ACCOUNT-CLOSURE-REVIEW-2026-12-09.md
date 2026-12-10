# TIMOVO Database Integrity, Data Retention and Account-Closure Risk Review

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Scope:** Read-only PostgreSQL metadata, foreign keys, delete triggers, indexes, and existing application lifecycle. No records were deleted, updated, exported, or enumerated. No schema changes were made.

## Executive summary

TIMOVO has useful protections against ordinary authenticated users deleting or directly changing bookings. However, its current foreign-key design mixes CASCADE, RESTRICT, SET NULL, and default NO ACTION behavior across operational, financial, messaging, review, and safety records. There is no unified retention or account-closure workflow visible in the reviewed schema/frontend.

The most serious concern is that safety reports, messages, reviews, notifications, driver documents, offers, and location rows can be removed through certain parent-record deletion paths. At the same time, payment-attempt RESTRICT constraints and booking-to-profile NO ACTION constraints can prevent account deletion in other circumstances. This creates inconsistent and potentially surprising deletion outcomes.

**Recommendation: do not implement self-service account deletion or routine hard deletion of bookings yet.** First define a retention policy, immutable audit history, controlled account deactivation/anonymization, and a tested restore path.

## Inspected surfaces

- Public-schema foreign keys and their `ON DELETE` behavior.
- Non-internal DELETE triggers on public tables.
- Booking-protection trigger function.
- Public functions with names associated with delete, remove, archive, retention, or cancellation.
- Relevant indexes on bookings, payments, safety reports, messages, reviews, notifications, and driver-verification documents.
- Timestamp/status columns and installed extensions relevant to scheduled retention.

No individual customer, driver, booking, payment, message, safety report, or document record was queried.

## Positive integrity controls

1. **Booking deletion protection for ordinary authenticated sessions:** `protect_booking_records()` blocks direct authenticated booking updates/deletes unless an authorized TIMOVO service has set its transaction-local guard. This is a useful defense against direct client manipulation.
2. **Payment records resist deletion:** payment attempts reference bookings and payer accounts with `ON DELETE RESTRICT`. This can preserve financial traceability and prevent some accidental deletions.
3. **Cancellation is a state transition:** customer and driver cancellation functions update booking status and cancellation metadata rather than deleting the booking.
4. **Useful indexes exist:** booking customer/driver/city/status access, payment attempt lookup and provider-reference uniqueness, safety report timelines, trip message chronology, and one-review-per-person uniqueness are supported by indexes.
5. **Review uniqueness:** a unique index prevents the same reviewer from submitting multiple reviews for one booking.

## Findings and risks

### P0 — Safety evidence can cascade away

The following foreign keys use `ON DELETE CASCADE`:
- `trip_safety_reports.booking_id → bookings.id`
- `trip_safety_reports.reporter_id → auth.users.id`
- `trip_safety_reports.reported_user_id → auth.users.id`

A booking or account deletion performed through a sufficiently privileged path can therefore remove incident reports. This conflicts with the need to preserve safety evidence, investigation history, and legal/audit records.

**Required design:** safety reports should survive account closure and ordinary booking cleanup. Preserve pseudonymous reporter/reported-party references where lawful, use nullable references or a durable identity tombstone, and retain a non-identifying incident record under a documented retention schedule. Do not keep unnecessary personal data indefinitely; define restricted access, retention periods, and lawful deletion/anonymization rules.

### P1 — Account deletion behavior is inconsistent

The inspected constraints show:
- `profiles.id → auth.users.id` cascades.
- `drivers.id → profiles.id` cascades.
- `bookings.customer_id → profiles.id` and `bookings.driver_id → drivers.id` use default NO ACTION.
- `trip_payment_attempts.payer_id → auth.users.id` and `booking_id → bookings.id` use RESTRICT.
- Some related operational records cascade from bookings or drivers.

Consequently, deleting an auth user may be blocked by retained bookings or payment attempts. If a privileged process deletes a booking or driver, dependent records may cascade. This is not a predictable account-closure policy; it is an incidental result of individual foreign-key choices.

**Required design:** introduce a formal account state such as active, restricted, closure_requested, deactivated, and anonymized. Revoke sessions and disable new activity first. Resolve open trips, payment disputes/refunds, safety investigations, and verification obligations before anonymization. Keep a stable internal tombstone or pseudonymous actor reference where audit integrity requires it.

### P1 — Trip messages and reviews can be erased

- `trip_messages.booking_id` cascades from bookings.
- `trip_messages.sender_id` cascades from auth users.
- `trip_reviews.booking_id`, `reviewer_id`, and `reviewee_id` cascade.

Deleting a booking or user can therefore remove communications and reputation history. These may be relevant to disputes, misconduct investigations, and fair appeals.

**Required design:** retain the minimum necessary audit record for the approved period. On account closure, remove or pseudonymize direct identifiers where lawful, but do not silently erase the evidence needed to explain a moderation or safety decision.

### P1 — Driver verification documents need a retention and object-cleanup lifecycle

- Verification-document rows cascade when a driver record is deleted.
- The document's `reviewed_by` reference becomes NULL if the reviewing auth user is deleted.
- The Storage bucket is separate from PostgreSQL; deleting a row does not itself prove that the underlying private file object is deleted.

This can leave orphaned private document files, or remove the database review record while a file remains in storage.

**Required design:** define retention by document category and applicable law; keep review decision history; use a controlled storage cleanup job only after retention checks; log each object deletion; and ensure account closure cannot bypass an active investigation or verification appeal.

### P2 — Notifications and location history have broad cascade cleanup

Notifications cascade from both user and booking. Driver locations cascade from driver and booking. This can be appropriate for ephemeral data, but no explicit retention schedule was found in the inspected schema.

**Required design:** define short retention for precise location traces and transient notifications, with longer, access-restricted retention only where needed for safety, dispute, or legal purposes. Ensure the user-facing privacy notice accurately describes this.

### P2 — No database retention scheduler was identified

The inspected installed extensions did not include `pg_cron`. No retention/archive/delete function was found in the public functions inspected. This does not prove there is no external scheduler, but no database-native retention job was identified.

**Required design:** do not add automatic deletion until the retention schedule, legal basis, backup coverage, dry-run report, approval process, and recovery method are documented. A future cleanup job should produce an auditable dry-run and immutable execution log.

### P2 — Booking guard is not a complete archival control

The booking trigger blocks ordinary authenticated direct deletion, but its guard is designed around a transaction-local service flag. It is not a comprehensive retention system and should not be treated as protection against every privileged backend, service-role, migration, or administrative path.

**Required design:** restrict privileged delete capability, route destructive operations through reviewed server-side procedures, and add explicit audit events for booking corrections, anonymization, and any exceptional deletion.

### P2 — Audit history is incomplete

Current records expose timestamps and current statuses, but the reviewed schema does not establish append-only event history for all key lifecycle transitions. A mutable status field alone cannot reliably reconstruct every prior state, actor, reason, and decision.

**Required design:** create append-only event histories for bookings, payments/refunds, driver verification, safety reports, account restrictions, and administrative actions. Record actor, action, timestamp, reason, correlation ID, and safe before/after values. Do not store secrets, payment credentials, or unnecessary sensitive content in the audit log.

## Recommended retention model (policy proposal, not configured)

| Data class | Proposed handling |
|---|---|
| Precise live driver location | Keep only while operationally needed; short, documented expiry after trip completion |
| Notifications | User-facing expiry/cleanup policy; preserve only required operational audit events |
| Trip messages | Restricted retention window; preserve limited dispute/safety evidence under policy |
| Booking and trip records | Retain according to transport, tax, consumer, and dispute obligations; avoid hard deletion as normal workflow |
| Payment attempts and refunds | Retain according to financial/legal obligations; never cascade-delete financial ledger evidence |
| Safety reports and investigations | Restricted retention with documented legal hold and appeal process |
| Driver identity and vehicle documents | Restricted access, explicit expiry/re-verification rules, lawful deletion schedule |
| Admin/security audit events | Append-only, access-controlled retention with tamper-evident backups |

The actual retention durations must be set only after Nigerian legal and regulatory review, including applicable privacy, transport, consumer, tax, and payment obligations. The table is a classification proposal, not a legal conclusion or configured policy.

## Safe implementation sequence

1. Obtain and verify a restorable database backup plus separate Auth and Storage backups before any schema or deletion work.
2. Approve a data inventory and retention schedule, identifying the lawful purpose and retention owner for each data class.
3. Add append-only audit/event tables and preserve safety/payment references independently of mutable user profiles.
4. Add account deactivation and restriction states; revoke sessions and block new bookings before any anonymization.
5. Implement a reviewed closure workflow with checks for active trips, payment attempts, refunds/disputes, safety reports, verification cases, and legal holds.
6. Separate pseudonymization of user-facing profile fields from deletion of the Auth identity. Preserve only the minimum lawful audit linkage.
7. Add a dry-run retention report and an administrator approval gate before any automated cleanup.
8. Test all deletion/closure paths on disposable test accounts and a restored staging copy; verify safety reports, payment history, trip records, and storage objects remain consistent.
9. Only after restore tests pass, consider narrowly scoped retention automation.

## Limitations

This is a read-only metadata review, not a legal opinion, data-protection impact assessment, penetration test, or restore test. It did not inspect actual personal records, Storage object contents, external scheduled jobs, Supabase Auth deletion behavior end-to-end, or every privileged operational path. The absence of a database scheduler extension does not exclude external scheduled automation.

## Overall assessment

**Status: Not ready for account deletion or automated data cleanup.** Existing protections are useful, but retention and deletion behavior is inconsistent. Safety, payment, review, message, and verification records need a deliberate lifecycle before TIMOVO opens to public operations. No code, database, Auth, Storage, or production settings were changed.
