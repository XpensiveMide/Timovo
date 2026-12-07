# Vehicle Dispatch Function and Trip Snapshot Review — 2026-12-07

## Scope

Read-only review of the live definitions for `driver_set_availability`, `validate_driver_offer`, `customer_accept_driver_offer`, and `customer_get_assigned_driver_details`, plus triggers on vehicles, bookings and driver verification documents.

No database objects, application code, grants, or production records were changed.

## Confirmed server-side behavior

### Availability

`driver_set_availability(true)` checks that the driver is approved, has a supported vehicle arrangement, has at least one vehicle row, and serves an active city. It does not test a vehicle approval state because none exists.

### Offer creation

`validate_driver_offer()` checks the authenticated driver identity, minimum fare, pending booking, approved/available driver, matching location and active service city. It locks the booking first and then the driver. It does not lock or validate a specific vehicle row.

### Offer acceptance

`customer_accept_driver_offer()` locks the booking, then the driver, then the selected offer. It rechecks driver approval, availability and service area, and snapshots the agreed fare from the driver's offer. It does not identify, lock or record which vehicle is being assigned to the trip.

### Passenger assigned-driver details

`customer_get_assigned_driver_details()` verifies the caller owns the booking and that the trip is active. It returns the driver's latest vehicle row ordered by `created_at DESC`. It does not return a vehicle ID or confirm that the vehicle was the vehicle used when the trip was accepted.

## Newly confirmed design risks

1. **No trip-to-vehicle binding:** the accepted booking stores the driver but not a specific vehicle ID. A later vehicle registration could become the "latest" vehicle returned to the passenger even though it was not the vehicle intended for that trip.
2. **No vehicle row lock in dispatch:** offer creation and acceptance lock booking/driver/offer records, but not a vehicle row. A future approval/revocation implementation must define a consistent lock order and lock the selected vehicle when accepting an offer.
3. **No specific vehicle selection:** when a driver has multiple vehicles, the current data model does not express which one is assigned to an accepted booking.
4. **Vehicle details are mutable trip context:** returning the latest vehicle at read time is not a durable trip snapshot. A passenger's vehicle details should remain tied to the assigned trip's selected vehicle.
5. **No vehicle-specific audit trigger was found:** the inspected trigger inventory showed no trigger on `vehicles` to record material changes or automatically invalidate approval.

These are structural gaps inferred from the inspected functions and schema, not proof of an active misuse incident.

## Required design adjustments before implementation

1. Add a nullable `vehicle_id` reference to bookings (or a dedicated immutable trip-vehicle assignment table if preserving booking schema is safer). Backfill must not guess historical vehicle assignments.
2. At offer acceptance, choose an eligible approved vehicle deterministically or require the driver to nominate one before offering. Store that exact vehicle ID with the booking.
3. Lock records in a single documented order across offer creation, acceptance, vehicle review/revocation and cancellation. The intended order must avoid deadlocks and close approval-change races.
4. On acceptance, re-check that the selected vehicle belongs to the driver, is approved, matches the trip's supported service class and remains eligible; lock the selected vehicle row during the transaction.
5. Assigned-driver details must return the booking's bound vehicle, never "latest vehicle". Fail closed if the assigned vehicle is missing, belongs to another driver, or is no longer valid under the agreed active-trip policy.
6. Define revocation during an active trip separately from new dispatch: block new offers immediately, but do not silently substitute another vehicle mid-trip. Trigger an operations/safety review for an active trip.
7. Preserve an audit history of status transitions and material vehicle edits. Drivers must not write approval fields directly.
8. Add tests for adding a second vehicle after acceptance, changing vehicle data, concurrent revocation and acceptance, two drivers offering simultaneously, and active-trip revocation.

## Rollout prerequisites

- Recover authoritative migration SQL/provenance.
- Complete a database and Storage backup and a successful restore rehearsal.
- Build and test in a disposable/staging database before production.
- Reconcile existing active bookings before enforcing the new gate.
- Do not backfill historical booking vehicle IDs by assuming the newest vehicle was used.

## Status

**AUDIT AND DESIGN ADDENDUM ONLY — NOT IMPLEMENTED.** This review identifies a separate requirement beyond vehicle approval: every accepted trip needs a durable, auditable link to the exact vehicle assigned to it.
