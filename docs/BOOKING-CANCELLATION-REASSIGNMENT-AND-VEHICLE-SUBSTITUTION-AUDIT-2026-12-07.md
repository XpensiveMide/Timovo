# Booking Cancellation, Driver Reassignment, and Vehicle Substitution Safety Audit — 2026-12-07

**Status: live read-only audit and implementation recommendations only. Not implemented. No production code, schema, policies, or settings were changed.**

## Executive summary

The live database has separate customer and driver cancellation RPCs for pending and assigned bookings. The assigned-booking cancellation functions only allow cancellation before the trip starts (accepted/arrived). They mark the booking cancelled and reject pending offers. The inspected functions do not implement reassignment, a controlled vehicle substitution, or restoration of driver availability after cancellation.

The current acceptance path assigns a driver to a booking but does not bind a vehicle. The passenger details RPC selects the driver's most recently created vehicle, not a vehicle recorded against the booking. Therefore, a cancellation/reassignment or a driver adding another vehicle can leave the passenger with a vehicle identity that is not demonstrably the one allocated to that trip.

This is a safety and correctness gap. Do not solve it only by changing the passenger UI.

## Live facts verified

### Booking and offer structure

- `public.bookings` has `driver_id`, `status`, `cancelled_at`, `cancelled_by`, `cancellation_reason`, `agreed_fare`, and trip lifecycle timestamps.
- It has no `vehicle_id`, replacement-driver reference, reassignment counter, or vehicle identity snapshot columns in the inspected schema.
- `public.driver_offers` has `booking_id`, `driver_id`, `offered_fare`, and `status`; it has no `vehicle_id`.
- `public.vehicles` currently contains driver, type, make, model, plate number, and created timestamp only. It has no colour, photo, approval state, or review metadata.
- The inspected live function inventory did not reveal a dedicated reassignment or vehicle-substitution RPC.

### Cancellation RPC behaviour

- `customer_cancel_pending_booking(p_booking_id, p_reason)`: locks the booking, verifies customer ownership, requires pending/unassigned status, sets cancelled metadata, and rejects pending offers.
- `customer_cancel_assigned_booking(p_booking_id, p_reason)`: locks the booking, verifies customer ownership, requires an assigned booking in accepted/arrived status, sets cancelled metadata, and rejects pending offers.
- `driver_cancel_assigned_booking(p_booking_id, p_reason)`: locks the booking, verifies the assigned driver, requires accepted/arrived status, sets cancelled metadata, and rejects pending offers.
- All three validate a 5–300 character reason.
- The assigned cancellation functions do not themselves clear `bookings.driver_id`, create a replacement request, or set the driver available again.
- No inspected cancellation function releases a reserved vehicle, because there is currently no booking-to-vehicle relationship.
- A booking status-change notification trigger exists. Its exact notification coverage and client presentation still require a separate end-to-end test.

### Acceptance and passenger identity

- `customer_accept_driver_offer` locks the booking, driver and offer, then assigns the driver, sets accepted status and agreed fare, accepts the chosen offer and rejects competing pending offers.
- It does not bind a vehicle to the accepted offer or booking.
- `customer_get_assigned_driver_details` returns driver details and selects the latest vehicle row for that driver by `created_at desc limit 1`.
- This is not a reliable trip vehicle identity. Adding or editing a vehicle after acceptance can change what the passenger sees without a controlled substitution process.

## Required target behaviour

1. A cancellation is a terminal, auditable event for that assignment; it must not silently mutate an active trip into another driver or vehicle.
2. A replacement driver must make a fresh offer. The passenger must explicitly accept that offer and see the replacement driver's verified identity and exact approved vehicle before pickup.
3. A vehicle change after acceptance must be a separate, authenticated substitution request. It must capture old and proposed vehicle IDs, actor, reason, timestamp, and review/approval outcome.
4. The passenger must be notified of any proposed change and must explicitly accept it before the replacement vehicle is treated as assigned, except where an emergency/safety policy defines a clearly disclosed cancellation-and-rebook path.
5. Once a trip is in progress, driver or vehicle substitution must be blocked through ordinary cancellation RPCs. Safety support/admin intervention must use a separately authorized, audited emergency process.
6. Never automatically mark a cancelled driver available. Availability must be recalculated against active assignments, approved driver status, approved vehicle eligibility, city/service eligibility, and any safety hold.
7. The passenger's vehicle identity card must come from the exact booking-bound vehicle snapshot, appear before the map, and remain available if GPS or map services are unavailable.

## Recommended implementation sequence

### Phase 0 — Preserve and prove recovery

- Recover the exact historical migration source or formally reconstruct the schema changes after reviewing the live schema.
- Obtain a complete database export and a separate Storage object backup.
- Perform and document a successful restore into a disposable environment.
- Create a staging environment with production-like RLS, Storage, Auth, and Edge Function configuration.
- Do not begin DDL or policy changes until backup and restore are proven. The current project has no verified restore in the audit record.

### Phase 1 — Establish immutable assignment identity

- Add nullable `bookings.vehicle_id` referencing `vehicles.id`; keep nullable for historical rows and do not guess a vehicle for existing trips.
- Add nullable `driver_offers.vehicle_id` referencing `vehicles.id`.
- Add an assignment snapshot on the booking (or a normalized immutable trip-vehicle snapshot table) containing the passenger-safe identity fields: vehicle type, make, model, colour, plate number, and approved display-photo reference.
- Store the selected vehicle ID and snapshot atomically at offer acceptance.
- Enforce that the offer's driver owns the selected vehicle and that the vehicle is approved, active, eligible for the requested service, and not suspended.
- Ensure booking driver and vehicle ownership agree with a composite constraint or locked server-side validation; a foreign key alone cannot prove matching ownership.
- Make the accepted assignment immutable to ordinary client writes. Corrections must use the audited substitution workflow.

### Phase 2 — Cancellation and release lifecycle

- Keep the current pending and pre-trip cancellation paths, but harden them to be idempotent and to write a cancellation event/audit record in the same transaction.
- Introduce explicit assignment lifecycle events such as offer accepted, customer cancelled, driver cancelled, substitution requested, substitution accepted/rejected, and trip started.
- On pre-trip cancellation, atomically release the driver and vehicle reservation only after confirming no other active assignment uses them.
- Recompute availability server-side; never trust a client to set a driver online merely because a booking was cancelled.
- Preserve the cancelled driver/vehicle on the historical booking or event record for dispute and incident review. Do not erase assignment history.
- Define payment handling separately: if a payment attempt exists, cancellation must route through the verified payment/refund state machine. Do not assume that cancelling a booking cancels a Paystack charge or creates a refund.

### Phase 3 — Safe reassignment

- Reassignment starts only after the original pre-trip assignment is formally cancelled/released.
- Create a new pending offer with a fresh offer ID and a selected approved vehicle ID.
- Re-run all driver, service-city, vehicle approval, vehicle ownership, and availability checks inside the acceptance transaction.
- Passenger explicitly accepts the new offer; no silent driver reassignment.
- Notify passenger and both drivers with the outcome, without exposing private driver documents or internal review notes.
- Apply rate limits and prevent repeated rapid reassignment loops; preserve a clear reason and support escalation route.

### Phase 4 — Controlled vehicle substitution

- Create a dedicated substitution request record with booking ID, original vehicle ID, proposed vehicle ID, requesting actor, reason, status, timestamps, passenger decision, and admin decision where required.
- Require proposed vehicle to be owned/authorized by the assigned driver and fully approved for the trip's service.
- Keep the original vehicle as the authoritative identity until the passenger accepts the replacement and server-side validation commits the switch.
- Revalidate that the trip has not started and lock the booking and both vehicle rows during the final decision.
- Notify the passenger with the replacement colour, make/model, type, plate and approved photo. Require explicit acceptance; if declined, provide a safe cancellation/support path.
- After trip start, disallow ordinary substitution. Escalate to a safety operator and use a separately audited emergency protocol.

### Phase 5 — Passenger and driver experience

- Passenger active-trip screen order: driver identity and exact vehicle identity card first; trip status and safety actions next; map/location below.
- The identity card must work without location permission, GPS updates, or map provider availability.
- Show the approved vehicle photo, colour, type, make/model and plate number in readable text; never rely on colour alone.
- If the vehicle changes, show a prominent “Vehicle changed” state and require passenger acknowledgement before pickup.
- Driver screen must clearly show which approved vehicle is attached to the accepted trip and prevent changing it in place.
- Provide accessible text and a low-bandwidth fallback; do not make the image the only identifier.

## Security and data boundaries

- Vehicle evidence and registration/insurance documents belong in a private evidence bucket, not a public bucket.
- Passenger display photos should be a separate approved, sanitized asset with a narrowly scoped read path. Do not expose registration documents, identity documents, private owner agreements, or internal admin notes.
- Use server-side RPCs/Edge Functions for offer acceptance, cancellation, availability release, reassignment, and substitution. Revoke direct client write paths that could bypass the state machine.
- Validate all state transitions against an explicit allowed-transition matrix. Use row locks and deterministic lock order (booking, offer, driver, vehicle) to reduce race conditions and deadlocks.
- Keep audit events append-only for normal application roles. Record actor, timestamp, prior/new state, reason, request ID, and affected driver/vehicle IDs.
- Avoid leaking precise driver location or private contact information after cancellation. Active-trip location access must end according to the trip lifecycle and retention policy.
- Ensure idempotency for repeated taps, network retries, duplicate notifications, and concurrent accept/cancel attempts.

## Required test matrix before rollout

- Customer cancels pending booking while multiple offers are pending.
- Customer cancels accepted booking before driver arrival.
- Driver cancels accepted booking before arrival.
- Customer and driver cancellation race at the same time; exactly one valid terminal outcome wins.
- Cancellation after trip start is rejected by ordinary RPCs.
- Cancelled driver does not become available while another active assignment or safety hold exists.
- Reassignment requires a fresh offer and passenger acceptance.
- A driver cannot offer another driver's vehicle.
- An unapproved, rejected, suspended, expired, or edited vehicle cannot be offered or substituted.
- A new vehicle added after acceptance does not change the passenger's displayed trip vehicle.
- Passenger cannot read another customer's assignment or vehicle snapshot.
- A substitution cannot commit if the passenger rejects, the trip starts, or the original assignment changes during the request.
- Duplicate cancellation/substitution calls are idempotent.
- Payment/refund state remains consistent across cancellation and webhook retries.
- Passenger identity card remains usable with GPS denied, map unavailable, and poor connectivity.
- Test on iOS Safari and Android Chrome, including refresh/reconnect and low-bandwidth conditions.

## Deployment gates and rollback

- No production migration until exact schema provenance is recovered, backup/restore is verified, and staging tests pass.
- Deploy additive nullable schema first; do not backfill historical bookings with guessed vehicle IDs.
- Deploy server-side enforcement before enabling new client UI.
- Backfill only records with authoritative evidence; otherwise keep vehicle identity explicitly unavailable for legacy trips.
- Roll out behind a feature flag to internal test accounts, then one controlled city after operational readiness is proven.
- Roll back by disabling the feature flag and reverting application behaviour. Do not drop new columns or audit records during an incident rollback.
- Public launch remains blocked until the wider launch-readiness gates, safety support, payment consistency, and real-device tests are independently passed.

## Explicit non-claims

- This document is an audit and implementation plan, not a deployed fix.
- No production SQL, policies, functions, Storage settings, frontend code, or deployment was changed for this audit.
- Cancellation does not currently imply an automatic refund.
- No live reassignment or passenger-approved vehicle substitution capability has been verified.
