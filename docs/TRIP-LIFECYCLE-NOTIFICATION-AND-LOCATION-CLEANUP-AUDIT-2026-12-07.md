# Trip Lifecycle Closure, Notifications, and Location Cleanup Audit — 2026-12-07

**Status: live read-only audit. Recommendations only; not implemented. No production changes.**

## Scope

This review examined the live booking status notification trigger, the location cleanup trigger, the location write validator, and the booking protection trigger. It focuses on what happens when a trip is accepted, arrives, starts, completes, or is cancelled—especially whether users are notified and whether location sharing stops.

## Verified live behaviour

### Booking status notifications

The live `notify_booking_status_change()` trigger:

- Does nothing when the status value has not changed.
- Creates a customer notification for `accepted`, `arrived`, `in_progress`, `completed`, and `cancelled`.
- Creates a driver notification for those status changes only when `new.driver_id` is not null.
- Uses a generic driver-facing status message for non-cancellation events.
- Includes the cancellation reason in the notification body when status becomes cancelled.
- Does not create a notification for other status values handled by the trigger's default branch.

The trigger is attached to booking updates (previous trigger inventory). It is database-side, so it does not depend on the client remaining open at the moment of the status update.

### Location cleanup

The live `clear_completed_trip_location()` trigger deletes the `driver_locations` row for a booking whenever the new status is not one of:

- `accepted`
- `arrived`
- `in_progress`

This means the row is removed on transition to `completed` or `cancelled`, as well as any other non-active status. This is a useful privacy safeguard, provided every terminal status change passes through the bookings table and the trigger remains enabled.

### Location write validation

The live `validate_driver_location_write()` trigger requires:

- An authenticated user publishing their own location.
- An approved driver record.
- A matching booking assigned to that driver.
- The booking status to be `accepted`, `arrived`, or `in_progress`.

It updates the location timestamp server-side. Writes for a completed/cancelled booking are rejected by the active-trip check.

### Booking update protection

The live `protect_booking_records()` trigger rejects authenticated direct booking changes unless the transaction has the internal `timovo.accept_offer` setting enabled. Authorized state changes therefore need to use the intended server-side service/RPC path; the client must not be given a bypass.

## Risks and remaining verification

1. **Client-side shutdown is not proven by database cleanup alone.** Deleting the location row prevents continued persistence through the validated write path, but the driver app should also stop its geolocation watcher and unsubscribe from location-related channels after a terminal status. That browser lifecycle behaviour was not verified in this database-only review.
2. **Notification delivery is not the same as notification display.** The database trigger inserts rows; push delivery, realtime refresh, unread counts, retry behaviour, and iOS/Android presentation require separate end-to-end verification.
3. **Status coverage needs an explicit state machine.** The trigger handles the listed statuses, but this audit did not establish that every frontend and server path uses only valid transitions or that completion is restricted to the correct assigned driver.
4. **Cancellation and payment are separate state machines.** A cancellation notification does not prove a Paystack transaction was voided or refunded. The payment audit remains a launch blocker.
5. **Chat closure is not established by this trigger.** Message access and sending must be checked against the booking's current active status at the database boundary. Client UI hiding the composer is not sufficient security.
6. **Location retention is intentionally short at the active-booking row level, but no claim is made here about backups, logs, analytics copies, device caches, or other retained data.** Those need a documented retention and deletion policy.
7. **Trigger failure behaviour needs testing.** Because notification insertion and location cleanup are database trigger actions, failures can affect the parent booking update. Test transaction behaviour and recovery under database errors.

## Recommended hardening

### A. Centralize booking transitions

- Define an allowed transition matrix, for example pending → accepted → arrived → in_progress → completed, with narrowly scoped cancellation transitions.
- Use dedicated server-side RPCs for driver arrival, trip start, trip completion, customer cancellation, and driver cancellation.
- Each RPC must authenticate the actor, lock the booking, validate current state and assignment, write the transition and audit event atomically, and return the authoritative result.
- Prevent direct client updates to status, driver assignment, cancellation metadata, fare, and payment state.
- Make transition requests idempotent so retries cannot duplicate side effects.

### B. Close communication safely

- On terminal status, stop the driver's geolocation watcher, stop location writes, unsubscribe trip-location channels, and close active trip communication UI.
- At the database boundary, allow trip messages only for the passenger or assigned driver while the booking is in an explicitly permitted active state.
- Reject new message inserts after terminal status, even if a stale client remains open.
- Preserve historical messages according to a published retention policy; do not silently delete evidence needed for safety disputes.
- Do not expose private location after cancellation or completion. Keep only what is required by a disclosed retention policy and lawful operational need.

### C. Make notifications durable and clear

- Keep notification creation in the same transaction as the authoritative status transition.
- Add a unique event/notification idempotency key so retried transitions cannot produce duplicate notifications.
- Include a safe event reference and timestamp; avoid including unnecessary personal data or precise location in notification text.
- Verify unread/read state, realtime refresh, push retries, and delivery fallback on iOS Safari and Android Chrome.
- If a booking is reassigned, notify the passenger of the new driver and exact approved vehicle only after the new assignment is committed.

### D. Add auditability and operational recovery

- Record status transition events append-only: booking ID, actor ID/role, prior status, new status, reason, request ID, timestamp.
- Monitor failed notification inserts, failed location cleanup, rejected stale location writes, and invalid state-transition attempts.
- Provide an admin incident view without granting broad access to private trip content.
- Define a support escalation path for trips that remain stuck in accepted/arrived/in-progress after connectivity loss.

## Required tests before release

- Each permitted transition creates exactly one customer notification and, when assigned, one driver notification.
- Repeated or concurrent transition calls do not create duplicate notifications.
- Unauthorized users cannot change booking status or assignment.
- A driver cannot mark another driver's booking arrived, started, or completed.
- A terminal transition deletes the active location row.
- A stale driver client cannot recreate location after cancellation/completion.
- The client stops geolocation watches and Realtime subscriptions after terminal status, including after reconnect.
- Passenger and driver cannot send new trip messages after the allowed communication window closes.
- Historical chat remains visible only to authorized participants according to the retention policy.
- Push/realtime delivery failure does not roll back or falsify the authoritative booking status.
- Cancellation does not falsely imply payment reversal; payment state remains consistent with verified provider events.
- iOS Safari and Android Chrome tests cover refresh, background suspension, permission denial, and reconnect.

## Explicit non-claims

- This is not an implementation or deployment.
- No production SQL, RLS policies, triggers, functions, frontend code, or Storage configuration were changed.
- This review does not prove push notification delivery, client-side geolocation shutdown, chat closure, or payment refund behaviour.
- Public launch remains blocked by the wider pre-launch readiness assessment and outstanding payment, backup/restore, vehicle approval, operational safety, and real-device gates.
