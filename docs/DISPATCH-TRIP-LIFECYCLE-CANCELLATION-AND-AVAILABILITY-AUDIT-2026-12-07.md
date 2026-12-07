# TIMOVO — dispatch, trip lifecycle, cancellation and availability reliability audit

**Date:** 7 December 2026  
**Status:** Read-only audit; no test bookings, production writes or deployment

## Executive summary

TIMOVO has a sound foundation for the central dispatch race: driver offer submission and customer acceptance lock the booking and driver in a consistent order; acceptance reserves the driver, rejects competing offers and moves the booking to accepted. Trip status changes are also serialized by locking the booking.

The remaining risks are operational and lifecycle-related: offers do not have a verified expiry/deadline, cancellation functions permit pre-start cancellation but do not create a distinct safety exit, the driver availability lifecycle is not fully reconciled after cancellation/completion, and booking creation still uses a direct client table insert. There is no verified automatic stale-booking or abandoned-offer cleanup worker. These issues must be addressed before public dispatch.

## Verified current implementation

### Booking creation

- Frontend writes a new row directly to `bookings` through the authenticated Supabase client.
- Client supplies customer_id, service_type, pickup, destination, city, state, vehicle_type, currency and null customer_offer.
- Database RLS and triggers must therefore be the authoritative boundary for customer ownership, allowed service type, valid city, input limits and pending initial state.
- The frontend reports that a request was saved and clearly says no driver has yet been dispatched.
- No server-side booking-creation RPC was identified in the inspected flow.
- Direct client inserts make strict DB constraints/triggers and rate limiting important; client-side form validation is not sufficient.

### Driver offer submission

- A database trigger `validate_driver_offer` verifies the authenticated user is the driver, fare is at least NGN 100, locks the booking first and driver second, checks driver approval/availability, matches operating state/city, requires pending booking and active service city, and forces offer status to pending.
- Unique index `driver_offers_booking_driver_unique` prevents duplicate offers from the same driver for one booking.
- A notification trigger informs the customer of a new offer.
- No expiry timestamp, deadline, or scheduled expiration process was verified.

### Offer acceptance / dispatch

- `customer_accept_driver_offer` locks the booking, checks customer ownership and pending/unassigned status, locks the driver, rechecks approved/available status and active matching service city, then locks and verifies the pending offer.
- In one transaction it assigns the driver, changes booking to accepted, snapshots the agreed fare, accepts the selected offer, rejects other offers for the booking, rejects other pending offers from that driver, and marks the driver unavailable.
- This is a strong transactional foundation for the critical double-acceptance race.
- It does not bind an approved exact vehicle to the offer/booking; that is covered by the separate vehicle approval audit.

### Trip status lifecycle

- `driver_update_trip_status` locks the booking and checks assigned driver identity.
- Allowed progression is accepted → arrived → in_progress → completed.
- Arrival, start and completion timestamps are written.
- It does not permit arbitrary client status jumps.
- No verified customer confirmation or server-side trip-completion dispute window was found.

### Cancellation

- Customer can cancel an unassigned pending booking with a reason between 5 and 300 characters; pending offers are rejected.
- Customer can cancel an assigned trip only while accepted or arrived, with a reason.
- Driver can cancel an assigned trip only while accepted or arrived, with a reason.
- These cancellation functions lock the booking and verify the correct participant.
- Cancellation updates booking and rejects pending offers.
- No distinct safety-exit state, incident hold, cancellation fee/refund decision, driver compensation/reassignment workflow or immutable cancellation event ledger was verified.
- Customer and driver cancellation functions do not visibly restore driver availability. The driver is marked unavailable at offer acceptance; whether a cancelled driver is automatically returned online is not implemented in the inspected functions. A safe default should be offline until the driver explicitly opts back online, rather than silently reactivating.
- A driver cancellation before trip start should not be treated as misconduct automatically; record reason and evaluate patterns fairly.

## Important gaps

### 1. Offer expiry and stale dispatch

There is no verified offer expiry timestamp or server-side expiration worker. A customer may see old offers, and a driver may believe an offer remains active long after circumstances change.

**Required:** server-generated `expires_at`, explicit pending/accepted/expired/rejected state transitions, and a scheduled cleanup process. Acceptance must lock the booking and offer and reject expired offers using database time. A client countdown is display-only.

### 2. Driver online availability and active trip state

A driver is marked unavailable on acceptance. The inspected trip completion and cancellation functions do not explicitly change availability. This is safer than silently putting a driver online, but the system needs an explicit post-trip choice and consistent UI:
- completing a trip should leave the driver offline or present a clear opt-in to go online again;
- cancellation should not automatically expose a driver to new requests while the situation is unresolved;
- safety reports should hold availability until reviewed where necessary;
- driver must be able to choose offline at any time.

**Required:** an explicit server-side availability state machine with reasons and active-trip constraints.

### 3. Cancellation and safety exit are conflated

Customer/driver cancellation is allowed before the trip starts, but an ordinary cancellation is not the same as a safety incident. The existing functions do not preserve a safety hold or stop unsafe reassignment.

**Required:** separate safety-exit workflow for passenger or driver. It must freeze dispatch/reassignment, preserve messages/location/report evidence, notify a staffed operator where available, and handle refund/payment/driver compensation through a separate reviewed workflow. Do not automatically cancel or reassign during an unresolved emergency.

### 4. No cancellation policy accounting

The database stores cancellation reason and actor, but no verified policy version, fee/waiver decision, refund result, compensation, dispute or reason-code history. Avoid arbitrary automatic penalties.

**Required:** publish clear cancellation rules, distinguish no-fault/unsafe/late-cancel cases, and record decisions with appeal path. Any fee or refund must use the financial ledger and provider-confirmed refund process.

### 5. Direct booking insert and abuse controls

Booking creation uses a direct authenticated insert. The database must strictly enforce customer_id = auth.uid(), initial status = pending, driver_id = null, agreed_fare = null, customer_offer = null, valid service area, supported service type, bounded text and allowed vehicle type. Rate limiting and duplicate-submit idempotency are also needed.

**Required:** preferably move creation to a narrow server-side RPC with validation, per-user rate limit and client idempotency key. If retaining direct insert, prove all invariants with constraints, RLS and triggers.

### 6. Realtime, reconnect and notification reliability

Realtime is useful for live updates but cannot be the source of truth. Browser disconnects, app backgrounding and delayed notifications can make status appear stale.

**Required:** on app resume/reconnect, fetch canonical booking/offer/driver state; use server timestamps and version numbers; handle duplicate/out-of-order events; show stale connection clearly; never imply a driver has been dispatched until assignment is confirmed by the server.

### 7. Completion disputes and evidence

Trip completion is currently driver-triggered. The inspected function does not show a customer acknowledgement step or dispute/incident window.

**Required:** preserve a completed event and timestamps; allow passenger/driver to report a completion dispute without reopening the trip; define fare/payment finalization separately; protect evidence and avoid changing completed state based only on client requests.

## Recommended state machines

### Booking

`pending → accepted → arrived → in_progress → completed`

Separate terminal/exception states:
- `cancelled` for ordinary pre-start cancellation;
- `safety_hold` for unresolved safety incident;
- `reconciliation_required` for payment or dispatch inconsistency.

Do not allow transitions backward or silently reassign after accepted. A safety hold should not be represented as ordinary cancellation.

### Offer

`pending → accepted | rejected | expired | withdrawn`

- Deadline set by server.
- Expiry uses database clock.
- One accepted offer per booking.
- One driver cannot hold multiple active assignments.
- Expired offers cannot be accepted even if UI has stale data.

### Driver availability

- `offline`
- `available`
- `reserved` (offer accepted / trip assigned)
- `on_trip`
- `safety_hold`
- `review_hold`

Driver explicitly opts back online after a completed/cancelled trip. Any unresolved safety or verification restriction blocks availability.

## Required acceptance tests

1. Two drivers submit/accept offers concurrently; only one driver is assigned.
2. One driver attempts offers on multiple bookings concurrently; only one active assignment can be accepted.
3. Offer expires while customer acceptance races; expired offer cannot win after its deadline.
4. Duplicate offer submissions are rejected without duplicate notifications.
5. Customer cannot accept an offer for another customer's booking.
6. Driver cannot offer outside active city or while unapproved/unavailable.
7. Direct booking insert cannot forge customer_id, driver_id, status, agreed fare or unsupported service.
8. Customer and driver cancellation races with offer acceptance; exactly one valid transition wins.
9. Cancellation after trip start is blocked from ordinary cancellation and routed to safety/support workflow.
10. Cancellation leaves driver in a safe offline/reserved state until explicit availability choice.
11. Completed trip cannot be reopened or reassigned.
12. Realtime disconnect/reconnect restores canonical state without duplicate dispatch.
13. Safety hold prevents reassignment and preserves evidence.
14. No unjustified driver penalty for safety exit, emergency, passenger misconduct or system failure.
15. Duplicate and out-of-order notifications cannot reverse displayed booking state.

## Free-first implementation order

1. Recover migration source and verified backups before schema work.
2. Build a staging test harness for concurrent booking/offer/accept/cancel operations.
3. Add server-generated offer expiry and scheduled expiry cleanup.
4. Move booking creation to a validated, idempotent server-side RPC or prove equivalent database constraints.
5. Formalize driver availability states and explicit post-trip opt-in.
6. Integrate the separate safety-exit workflow.
7. Add reconnect reconciliation and completion dispute handling.
8. Run real-device iOS Safari and Android Chrome tests before pilot.

## Release decision

**NO-GO for public dispatch.** Core offer acceptance and trip status transitions are transactionally protected, but offer expiry, availability lifecycle, direct booking-insert hardening, safety-exit separation, cancellation/payment reconciliation and reconnect testing are not complete or verified.

No customer or driver records were queried. No test bookings, production writes, schema changes, function deployments, migrations or production releases were performed.
