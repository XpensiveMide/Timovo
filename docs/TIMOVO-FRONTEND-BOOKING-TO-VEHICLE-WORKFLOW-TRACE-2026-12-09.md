# TIMOVO Front-End Booking-to-Vehicle Workflow Trace
**Date:** 2026-12-09  
**Status:** Read-only source inspection; no code changed  
**Branch inspected:** `feature/timovo-live-trip-map`  
**Source:** `index.html`

## Executive result

The current customer/driver workflow does not bind a specific registered vehicle to a booking or driver offer. The customer accepts a driver's fare offer; after assignment, the customer UI asks `customer_get_assigned_driver_details` for driver/vehicle details. That RPC currently selects the driver's most recently created vehicle.

This confirms the high-priority mismatch described in the database code review. It is not yet safe to implement a migration or change the live app: a complete backup/restore and isolated tests remain outstanding.

## Existing workflow traced

### 1. Customer creates a booking
The `bookingForm` submit handler inserts a `bookings` row with:
- `customer_id`
- `service_type`
- pickup and destination
- state and city
- requested `vehicle_type`
- `customer_offer: null`
- currency

It does not include a vehicle ID because the inspected booking schema has no booking-specific vehicle reference. It also does not select or reserve a particular driver vehicle.

### 2. Driver sees local pending requests
`loadDriverOpenBookings()` loads pending bookings in the driver's operating state/city, then loads that driver's existing offers. It displays route/service and allows the driver to submit a fare.

The offer insert contains:
- `booking_id`
- `driver_id`
- `offered_fare`

It does not include a vehicle ID or a vehicle choice. The database trigger validates driver eligibility, fare and area, but cannot bind a selected vehicle when the offer has no vehicle reference.

### 3. Passenger accepts a fare
`loadBookings()` loads offers for the customer's bookings. For a pending booking with a pending offer, the UI calls `customer_accept_driver_offer({p_offer_id})`.

The UI does not request a vehicle-specific confirmation at offer acceptance. The database function assigns the driver and agreed fare.

### 4. Passenger sees driver identity after assignment
For accepted/arrived/in-progress bookings, `loadBookings()` calls `renderAssignedDriverIdentity()`, which calls `customer_get_assigned_driver_details({p_booking_id})`.

The UI displays driver name, phone, make, model, vehicle type and plate. However, the database RPC obtains the latest vehicle belonging to the driver, not a vehicle linked to that booking. The customer sees the result after assignment; there is no explicit passenger acknowledgement that the displayed vehicle is the one they expect before pickup.

### 5. Driver vehicle management
The driver dashboard allows the driver to register one or more vehicles. It lists vehicle type, make, model and plate, but the inspected registration form does not collect colour or a vehicle photo. It does not mark a specific vehicle as selected for a particular offer/trip.

## Confirmed gaps

| Gap | Evidence in inspected flow | Why it matters |
|---|---|---|
| No vehicle selected on offer | Offer insert only includes booking, driver and fare | Cannot know which vehicle is being offered |
| No booking-to-vehicle link | Booking/offer flow contains no vehicle ID | Assignment cannot preserve exact vehicle identity |
| Latest-vehicle lookup | Assigned-driver RPC selects newest vehicle by creation date | Passenger can be shown a different vehicle |
| No passenger vehicle acknowledgement | UI renders identity details after assignment, with no confirm/reject step | Passenger cannot formally verify the arriving vehicle |
| Missing colour/photo in driver form | Vehicle form collects type, make, model and plate only | Less reliable visual identification |
| No substitution workflow | No visible booking-specific vehicle substitution/reconfirmation path | A changed vehicle may not trigger fresh passenger consent |

## Recommended target workflow (design only)

1. Driver registers each vehicle with make, model, type, colour, plate, and (where supported) a clear vehicle photo. Verification state for the vehicle and required documents must be explicit.
2. Driver chooses one eligible, approved vehicle when submitting a fare offer.
3. The offer stores that vehicle reference. Server-side validation checks that the vehicle belongs to the offering driver, is approved/eligible, and matches the requested service/vehicle type.
4. When the passenger accepts the fare, the same transaction assigns driver, agreed fare and the exact offered vehicle to the booking. Locking and uniqueness rules prevent a race or vehicle/driver mismatch.
5. Before pickup, the passenger sees the exact booking-bound vehicle details and photo, plus driver identity. The passenger can confirm the vehicle matches or report a mismatch.
6. If the driver needs to substitute the vehicle, the original assignment is invalidated or held; a new eligible vehicle is attached through an auditable server-side operation, and the passenger must confirm again before the trip proceeds.
7. Driver trip start should be blocked until required identity/vehicle confirmation is satisfied, unless an explicitly documented safe exception process exists for accessibility or operational emergencies.
8. Completed/cancelled bookings retain a historical snapshot of the vehicle identity used for that trip, subject to privacy/retention policy.

## Compatibility and migration considerations

- Do not drop or rename existing `bookings.vehicle_type`, `bookings.driver_id`, existing offers, vehicles, or user data.
- Any new nullable vehicle reference should be additive and backward-compatible at first.
- Existing historical bookings will have no vehicle reference; the UI must label historical/legacy vehicle identity as unavailable rather than guessing from the driver's current vehicle list.
- Existing drivers with multiple vehicles need a safe selection and review path.
- Define what happens to already pending offers when a schema change is introduced. Do not silently invalidate or mutate them.
- Ensure server-side validation is authoritative; frontend checks are usability only.
- Add tests for multiple vehicles, unapproved vehicles, vehicle type mismatch, vehicle substitution, concurrent offer acceptance and legacy bookings.

## Release gates

1. Complete database, Auth and Storage backup.
2. Restore into an isolated environment and verify it.
3. Confirm the complete schema and all relevant RPC/trigger/policy definitions in that environment.
4. Implement an additive proposal on the feature branch only.
5. Run synthetic authorization and booking tests, including old-account and legacy-booking regression tests.
6. Review privacy, audit trail, retention, rollback and customer support workflow.
7. Obtain separate explicit approval before any production migration or deployment.

## Status

- Front-end booking-to-vehicle source trace: **completed**.
- Database/trigger/RLS read-only review: **completed for scoped objects**.
- Vehicle-to-offer/booking binding: **not present in inspected flow**.
- Runtime tests: **not run**.
- Production code/schema/data changed: **no**.
- Backup/restore: **not completed**.
