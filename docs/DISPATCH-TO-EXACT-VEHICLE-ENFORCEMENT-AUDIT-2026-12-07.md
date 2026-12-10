# Dispatch-to-Exact-Vehicle Enforcement Audit — 2026-12-07

## Scope

Read-only review of live `drivers`, `vehicles`, `driver_offers` schemas and definitions of `validate_driver_offer()`, `driver_set_availability()`, `customer_accept_driver_offer()`, and `customer_get_assigned_driver_details()`. No production changes were made.

## Confirmed data model

- `driver_offers` stores offer ID, booking ID, driver ID, offered fare, status and creation time. It has no vehicle ID.
- `bookings` stores the assigned driver ID but no vehicle ID.
- `vehicles` stores driver ID, type, make, model, plate and creation time. It has no approval state or colour/photo fields.
- `drivers` stores driver verification and availability, plus vehicle arrangement details. There is no vehicle approval flag.

## Dispatch function findings

### Driver availability
`driver_set_availability(true)` requires an approved driver, eligible vehicle arrangement, at least one registered vehicle and an active service city. It does not require an approved vehicle.

### Driver offer validation
`validate_driver_offer()` validates the authenticated driver, fare minimum, driver approval/availability, booking location and active service area. It does not identify, lock, or validate a specific vehicle.

### Passenger offer acceptance
`customer_accept_driver_offer(p_offer_id)` locks the booking, driver and offer, verifies customer ownership and driver eligibility, then writes the driver ID, accepted status and agreed fare to the booking. It does not bind a vehicle ID or check vehicle approval.

### Passenger assigned-driver details
`customer_get_assigned_driver_details(p_booking_id)` correctly checks that the signed-in user owns the booking and that the trip is active. However, it obtains the driver's newest vehicle row by `created_at desc limit 1`, not a vehicle selected for the accepted offer or booking.

## Critical failure scenario

1. Driver has Vehicle A and Vehicle B registered.
2. Driver sends an offer without identifying which vehicle will perform the trip.
3. Passenger accepts; booking stores only the driver ID.
4. Driver registers another vehicle, or vehicle rows are otherwise reordered/changed.
5. Passenger RPC may show the newest vehicle even though it was never selected for this trip.

This is a data-integrity and passenger safety problem. A vehicle card cannot be considered reliable until the exact vehicle is bound to the offer/booking.

## Required safe design

- Add a required vehicle reference to the offer, selected by the driver from their own eligible vehicle list.
- Validate ownership and vehicle approval server-side when the offer is created.
- At offer acceptance, lock and revalidate the selected vehicle together with the booking, driver and offer; ensure the vehicle belongs to that driver and remains approved.
- Persist the exact `vehicle_id` on the accepted booking (and preserve the accepted offer's vehicle reference for audit).
- Prevent editing or deleting a vehicle while it is bound to an active booking; material changes should suspend approval and require re-review.
- Passenger details RPC must join through `bookings.vehicle_id`, never select the latest vehicle.
- If a vehicle substitution is required, use a controlled server-side reassignment flow with audit trail and passenger notification/confirmation before pickup.
- Keep driver approval and vehicle approval as separate states.

## Concurrency and integrity requirements

- Lock rows in a documented, consistent order to avoid deadlocks.
- Recheck the selected vehicle after acquiring the relevant locks; a frontend dropdown alone is not a security control.
- Add appropriate foreign keys and constraints after reconciling actual existing data and migration history.
- Handle legacy bookings with no vehicle reference explicitly; do not silently guess a vehicle.
- Test concurrent vehicle edits, offer acceptance, cancellation, and driver availability transitions.

## Acceptance tests

- A driver with multiple vehicles must choose one for each offer.
- Offer creation fails for another driver's vehicle, a pending/rejected vehicle, or a vehicle not available to the driver.
- Passenger acceptance persists the same vehicle ID selected on the accepted offer.
- Registering a newer vehicle after acceptance does not change the active booking's vehicle card.
- Vehicle plate/colour/photo changes cannot bypass re-review.
- Passenger RPC returns only the exact booking-bound vehicle and only to that booking's customer.
- Concurrent acceptance/edit/cancellation cannot leave an accepted booking bound to an unapproved or foreign vehicle.

## Status

**AUDIT ONLY — NOT IMPLEMENTED.** Current offer and booking schemas do not identify a vehicle. The acceptance RPC does not bind one, and the passenger details RPC selects the latest vehicle row. This must be fixed in the database transaction and authorization model before any frontend display change is trusted.
