# TIMOVO dispatch, driver offers, booking concurrency, and connectivity resilience audit

**Date:** 2026-12-07  
**Scope:** Read-only review of live booking/offer schema, indexes, and the server-side offer-validation, offer-acceptance, and driver-availability functions.  
**Change status:** Documentation only. No booking, offer, driver availability, vehicle, or customer record was read or changed. No dispatch RPC, SQL, or deployment was modified.

## Executive assessment

**The core offer-acceptance path has meaningful concurrency protections: it locks the booking and driver rows, checks the passenger owns the booking, verifies the driver remains approved and available, and rejects competing pending offers when one is accepted. However, dispatch is not yet launch-ready for real-world network failures and vehicle identity guarantees.** Offer expiry, explicit retry semantics, exact vehicle binding, and a complete timeout/reconnect lifecycle need to be designed and tested.

## Controls verified

### Booking and offer structure
- Bookings store customer, service type, pickup, destination, city/state, requested vehicle type, status, assigned driver, agreed fare, and lifecycle timestamps.
- Driver offers store booking, driver, offered fare, status, and creation time.
- A unique index prevents more than one offer row for the same booking/driver pair.
- Indexes support city/status/time booking searches and booking/driver offer lookups.
- The inspected schema has no explicit offer expiry timestamp or booking dispatch deadline field.

### Driver offer validation
The `validate_driver_offer` trigger function:
- Requires the authenticated user to be the driver submitting the offer.
- Requires a minimum fare of NGN 100.
- Locks the booking first and driver second.
- Requires a pending booking, not owned by the offering driver.
- Requires an approved, available driver operating in the booking's active service city/state.
- Forces new offer status to pending.

This provides useful server-side eligibility checks and a consistent lock order.

### Passenger acceptance and competing offers
The `customer_accept_driver_offer` function:
- Requires a signed-in passenger and locks the booking.
- Confirms the passenger owns it, it remains pending, and no driver has already been assigned.
- Locks the candidate driver and checks approval, availability, operating city/state, and active service-city status.
- Locks and verifies the selected offer remains pending.
- Assigns the driver and accepted fare to the booking.
- Marks the selected offer accepted and other pending offers for that booking rejected.
- Marks other pending offers for that driver rejected and makes the selected driver unavailable.

This is a strong foundation against two passengers accepting different offers for the same booking and against one driver being accepted on two bookings concurrently, provided all relevant code paths follow the same lock discipline.

### Driver availability
The `driver_set_availability(true)` function requires an approved driver, an active service city, an accepted vehicle-arrangement type, and at least one registered vehicle. It updates availability through a SECURITY DEFINER function.

**Important cross-audit gap:** the function checks for any registered vehicle, but the previously reviewed schema has no vehicle approval status. A registered but unreviewed vehicle can therefore satisfy this part of the online eligibility check. This must be fixed together with exact vehicle approval and booking binding.

## Findings and required controls

### P0 — Accepted booking does not bind an exact approved vehicle
The booking and offer schema do not contain a vehicle ID snapshot. The acceptance function selects a driver, not a specific approved vehicle. A driver may have multiple vehicles, and the customer-facing details lookup can return the latest vehicle row rather than the exact vehicle that will arrive.

**Risk:** the passenger may see one vehicle while a different vehicle is used. Vehicle approval, insurance, registration, colour/plate/model identity, and partner/rental permission cannot be reliably tied to that trip.

**Required control:** add an approved vehicle lifecycle and bind an exact vehicle ID to the booking in the same transaction as offer acceptance. Freeze a trip-specific snapshot of make, model, type, colour, registration/plate, and relevant verification status. Any substitution must require a new approved vehicle and explicit passenger acceptance before pickup; retain the old and new values in an audit trail.

### P0 — No offer expiry or booking dispatch deadline is visible in the schema
Offers have `created_at` and status, but no expiry field. Bookings have `created_at`, but the inspected schema has no dispatch deadline or explicit timeout reason.

**Risk:** old offers can remain pending indefinitely unless another code path cleans them up. Passengers and drivers may see stale availability, and a delayed acceptance can surprise a driver who thought the offer was no longer active.

**Required control:** define server-owned offer expiration and dispatch deadlines. Acceptance must check the expiry timestamp while holding the booking/offer locks. Expire offers idempotently, notify both parties, and define whether the passenger can request another dispatch round.

### P1 — Unique booking/driver offer index blocks a second offer row
The unique index on (booking_id, driver_id) ensures one offer row per driver per booking.

**Risk/decision:** if a driver changes their fare or needs to resubmit after an expired/rejected offer, the application cannot simply insert another row for the same pair. This may be intentional, but the product needs an explicit counter-offer/revision design rather than accidental duplicate-key errors.

**Required control:** either permit controlled offer revisions with an immutable offer history and a single current offer, or provide a server-side update/reopen operation with versioning and audit. Do not remove the unique index without a replacement invariant.

### P1 — Reconnect and retry behavior needs a server-authoritative state machine
Database row locks protect the acceptance function, but do not by themselves guarantee the browser handles lost responses, repeated taps, reconnects, or stale realtime events correctly.

**Required control:** every booking/offer action should have an idempotency key or stable action ID. After a timeout, clients must fetch authoritative booking and offer state before retrying. The UI must not create duplicate bookings or claim a driver is assigned based only on a stale local event. Realtime is a notification channel, not the source of truth.

### P1 — Cancellation and acceptance race needs exhaustive concurrency tests
The acceptance function locks booking then driver. The offer trigger also locks booking then driver. This is a good consistent order, but the full cancellation and safety-exit functions must be checked for the same order and compatible status transitions.

**Required control:** test cancellation, acceptance, driver going offline, city deactivation, and safety exit at the same time. Each operation must either win atomically or return a clear conflict; never leave a booking assigned to an unavailable driver with a stale accepted offer.

### P1 — Offer visibility and fairness need explicit dispatch rules
The inspected database functions establish eligibility but do not by themselves prove the client dispatch algorithm is fair, timely, or resilient across low driver supply and poor network conditions.

**Required control:** define transparent offer visibility/radius/timeout rules, avoid repeatedly targeting unavailable drivers, handle no-driver-found honestly, and prevent location precision from being disclosed to drivers or passengers before it is needed. Do not promise a pickup ETA until based on fresh location and reliable routing data.

### P1 — Driver availability and active booking state must be reconciled
The acceptance function marks a driver unavailable, but the system needs a documented transition back to available after completion/cancellation, with safeguards against reactivation while another active booking exists.

**Required control:** derive availability from verified driver status plus active assignments and explicit driver intent. Use server-side transitions and reconciliation rather than trusting stale browser state.

## Required dispatch test plan

1. Two passengers concurrently accept different offers for the same booking.
2. One driver is concurrently accepted for two separate bookings.
3. Driver goes offline while passenger accepts an offer.
4. Service city is deactivated during offer submission and acceptance.
5. Offer expires immediately before acceptance.
6. Passenger taps accept repeatedly and loses the response.
7. Driver submits the same offer twice after a timeout.
8. Driver changes fare after submitting an offer.
9. Driver has multiple vehicles and one becomes suspended or unapproved.
10. Vehicle substitution is attempted after passenger sees the original vehicle details.
11. Passenger cancels while driver offer is being accepted.
12. Driver cancels or loses connectivity after acceptance but before arrival.
13. Passenger app reconnects and receives stale realtime messages out of order.
14. Driver app reconnects after the booking has been cancelled or reassigned.
15. No eligible drivers are available in the selected city.
16. Two workers attempt to expire the same offer simultaneously.
17. Booking is safety-exited while offer/acceptance or driver location update is in flight.

Tests must use isolated staging accounts and assert final database state, not merely UI messages.

## Safe implementation order

1. Complete database and Storage backup and prove restoration to a disposable environment.
2. Recover exact migration provenance before changing constraints or dispatch functions.
3. Finish approved vehicle review and exact trip vehicle binding.
4. Add server-owned offer expiration, dispatch deadlines, and immutable offer revision history.
5. Define idempotent booking/offer action semantics and authoritative reconnect refresh.
6. Review cancellation, safety-exit, and availability functions for lock order and legal state transitions.
7. Add a dispatch reconciliation process for stale offers, orphaned assignments, and unavailable drivers.
8. Run concurrency and network-failure tests in staging.
9. Obtain explicit approval before production migrations, function changes, or deployment.

## Explicit non-changes

- No booking, offer, customer, or driver rows were read or modified.
- No live driver location was accessed.
- No availability state or vehicle record was changed.
- No SQL function, index, policy, trigger, or table was modified.
- No deployment, launch, or payment action occurred.

## Release gate

**Do not open public-scale dispatch until exact approved vehicle binding, offer expiry, idempotent reconnect behavior, and cancellation/acceptance concurrency are implemented and tested.**