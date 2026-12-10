# Trip Lifecycle, Cancellation, Completion and Reassignment Integrity Review
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Target branch: feature/timovo-live-trip-map
Status: Read-only live function review and repair design; NOT applied to production.

## Executive summary

The current booking lifecycle has a useful server-side transition function, but cancellation, completion, safety exit, and driver availability are not yet governed by one complete lifecycle policy. The current functions preserve the driver as unavailable after acceptance, cancellation, and completion unless the driver explicitly opts back in; this is the safer default. However, the current customer and driver cancellation RPCs only permit cancellation before the trip starts, leaving no dedicated safe-exit transition for an in-progress incident. There is also no audited reassignment workflow identified in the inspected public functions.

The trip lifecycle must be made explicit before dispatch launch. The system must never silently transfer a passenger to a different driver or vehicle, and it must never release a driver from an active trip through a client-side status edit.

## Scope and evidence

Read-only inspection of live public PostgreSQL function definitions and booking schema on 2026-12-08. No personal booking or driver rows were inspected beyond an aggregate booking-status count. No SQL DDL, DML, migrations, application deployment, Auth, Storage or Cloudflare settings were changed.

## Verified current lifecycle behaviour

### Offer acceptance
`customer_accept_driver_offer(p_offer_id)`:
- Locks the booking, then driver, then selected offer.
- Validates customer ownership, pending booking, approved/available driver, operating city/state, active service city and pending offer.
- Assigns driver, sets booking status to `accepted`, records agreed fare, rejects pending competing offers, and sets driver unavailable.
- Does not currently check for another active booking assigned to the driver; the separate one-active-trip design addresses this with a database unique partial index and RPC checks.
- Does not bind a specific approved vehicle to the booking.

### Driver trip status
`driver_update_trip_status(p_booking_id,p_next_status)` permits only:
- `accepted` -> `arrived`
- `arrived` -> `in_progress`
- `in_progress` -> `completed`

It locks the booking and verifies the authenticated driver is the assigned driver. It writes arrival/start/completion timestamps. It does not set the driver online after completion, which is a good safe default. It currently has no explicit completion receipt/confirmation workflow or append-only trip event history evidenced in this function.

### Customer cancellation
`customer_cancel_assigned_booking` permits only assigned bookings in `accepted` or `arrived`; it records cancellation timestamp, actor and reason, and rejects pending offers. It refuses cancellation after `in_progress`.
`customer_cancel_pending_booking` permits only an unassigned pending booking and rejects pending offers after marking it cancelled.

### Driver cancellation
`driver_cancel_assigned_booking` permits only the assigned driver to cancel in `accepted` or `arrived`; it records actor/time/reason and rejects pending offers. It refuses cancellation after `in_progress`.

### Availability and service-area changes
- `driver_set_availability(true)` checks driver approval, arrangement, a registered vehicle and active service city, but does not check for an active booking. It should refuse online status while any active trip exists.
- `driver_set_service_area` changes the operating area and sets availability false. It does not itself cancel or reassign an existing booking.
- `driver_set_vehicle_arrangement` sets availability false only when changing to `no_vehicle`; it does not itself change an existing booking.
- `admin_set_service_city_active(false)` sets matching drivers offline. It does not cancel active bookings, which is preferable to silently terminating passengers already on a trip.

### Passenger vehicle details
`customer_get_assigned_driver_details` currently returns the latest vehicle row for the assigned driver (ordered by `created_at desc`), not a vehicle ID bound to the booking. This confirms the vehicle identity gap documented separately.

## Required canonical state machine

The intended lifecycle should be explicit and enforced only by authenticated database RPCs:

- `pending`: booking has no assigned driver; customer may cancel.
- `accepted`: driver and exact approved vehicle are atomically assigned; pre-trip cancellation is possible under policy.
- `arrived`: assigned driver has arrived; pre-start cancellation remains possible with reason and fair cancellation rules.
- `in_progress`: trip is active; ordinary cancellation is disallowed. Use a separate safety-exit / incident workflow.
- `completed`: terminal successful trip; immutable assignment snapshot remains for receipts, disputes and reviews.
- `cancelled`: terminal cancelled trip; retain actor, reason, timestamp and assignment history if previously assigned.

Do not treat a status string supplied by a browser as authorization. Validate actor, current status, transition, and trip ownership in the server-side RPC.

## Required repairs

### 1. One canonical active-trip definition
Use a single reviewed active set for all dispatch, location, communication, availability and safety functions. The currently observed active states are `accepted`, `arrived`, and `in_progress`. Before migration, inventory all status values and all functions/triggers that write them. The database unique partial index and every RPC must use the same reviewed set.

### 2. In-progress safety exit
Do not add a generic cancel button that simply sets `in_progress` to `cancelled`. Add a dedicated safety-exit workflow that:
- authenticates the trip participant;
- records who initiated the exit, timestamp, reason/category and optional evidence references;
- freezes new driver assignment and vehicle substitution while the incident is being handled;
- preserves the assigned driver/vehicle snapshot and trip location/evidence under a defined retention policy;
- creates an incident requiring real staffed escalation; UI must say “report recorded” unless delivery/acknowledgement is actually verified;
- defines safe continuation, safe termination and authorized closure outcomes;
- releases the driver from the active-trip invariant only after a controlled, auditable terminal resolution;
- never sends sensitive incident details to the reported person.

### 3. Cancellation fairness and refunds
Before implementing cancellation fees or refunds:
- define separate customer and driver cancellation reasons and policy windows;
- make fare/payment state and cancellation atomic or use a durable event/outbox pattern;
- distinguish a booking cancellation from payment reversal/refund status;
- prevent a payment success webhook from silently reactivating a cancelled booking;
- ensure an in-progress incident exit does not automatically charge a passenger or penalize a driver without review.

### 4. Explicit reassignment
No general reassignment RPC was identified among the inspected public booking functions. A safe reassignment flow must:
- only be available when the original assignment is validly released under policy (e.g., pre-trip cancellation or reviewed safety resolution);
- atomically clear/close the previous assignment and create a new assignment event;
- require the passenger to be informed and explicitly accept the replacement driver and exact vehicle before the replacement is treated as accepted;
- never overwrite the historical original driver/vehicle snapshot;
- ensure the new driver has no other active booking and has an approved vehicle in the correct active service area;
- record actor, reason, timestamps and old/new assignment IDs in an append-only audit trail.

### 5. Trip event history
Add an append-only trip event record for every meaningful transition: booking created, offer submitted, offer accepted/rejected/expired, driver arrived, trip started, cancellation requested/approved, safety exit opened/resolved, reassignment proposed/accepted, trip completed. Events should include actor, event type, server timestamp, booking ID and minimal structured metadata. Restrict writes to trusted RPCs; prevent participants from rewriting or deleting events.

### 6. Driver release and availability
- Keep driver unavailable from successful assignment until the active booking reaches a valid terminal state.
- After completion/cancellation/safety resolution, leave driver offline by default; driver must explicitly opt in.
- The availability RPC must reject online=true while an active booking exists.
- Do not set availability true automatically from a cancellation or completion trigger.
- A driver must not be able to directly update protected availability or booking status outside the guarded RPC path.

## Required test cases

1. Pending customer cancellation: no driver assigned, pending offers rejected.
2. Accepted passenger cancellation: actor/reason/timestamp recorded; driver remains offline.
3. Arrived cancellation: transition permitted only under reviewed policy; driver remains offline.
4. In-progress ordinary cancellation: rejected; safety exit required.
5. Safety exit opened by passenger: no reassignment or identity change; incident recorded.
6. Safety exit opened by driver: same protections; no unsafe disclosure to the other participant.
7. Safety resolution: explicit authorized outcome; active slot released only after terminal resolution.
8. Completion: only assigned driver can complete after `in_progress`; driver remains offline.
9. Duplicate completion/cancel requests: idempotent or safe rejected response; no contradictory terminal states.
10. Driver attempts online=true during accepted/arrived/in_progress: rejected.
11. Admin disables a city during an active trip: driver may not accept new work, but current trip is preserved and resolved safely.
12. Reassignment: passenger sees replacement identity and explicitly consents; original assignment history remains intact.
13. Payment webhook races cancellation: no cancelled booking is resurrected; ledger/reconciliation remains consistent.
14. Two concurrent acceptance attempts: one active booking per driver, enforced by the database unique index.
15. Direct client updates to status/driver_id/availability: blocked by RLS, triggers and grants.

## Release gate

**NO-GO for public dispatch and live payments** until:
- Phase 0 backup and migration provenance are satisfied;
- canonical status values and all transition writers are inventoried;
- one-active-trip database invariant is implemented and concurrency-tested on a restored staging copy;
- in-progress safety exit and audited reassignment workflows are implemented;
- exact approved vehicle is bound to the booking and remains immutable during the trip;
- payment/cancellation race tests pass;
- operational incident escalation is staffed and accurately represented in the UI.

## Safety statement

This is a read-only audit and design. No production SQL, bookings, driver availability, payments, Auth, Storage, Cloudflare settings or deployments were changed.
