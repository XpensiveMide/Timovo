# TIMOVO — Booking-Bound Vehicle Identity and Passenger Confirmation Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project reviewed:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of live table columns, foreign keys and passenger-facing RPC definitions. No database writes, migrations, deployments, or production configuration changes.

## Executive finding

TIMOVO currently assigns a driver to a booking, but the inspected schema does not bind a specific vehicle record to that booking. The passenger-facing RPC retrieves the driver's most recently created vehicle record. This is not a safe substitute for an explicit booking-to-vehicle assignment.

The current `vehicles` table also has no colour or vehicle-photo column in the inspected schema. The `bookings` table has no `vehicle_id` column or foreign key to `vehicles`. Therefore the passenger cannot be guaranteed that the displayed vehicle is the exact approved vehicle the driver will use for this booking.

## Verified database evidence

### 1. Current relationship structure

Foreign keys inspected:
- `bookings.driver_id` → `drivers.id`
- `vehicles.driver_id` → `drivers.id`
- `drivers.id` → `profiles.id`

No foreign key from `bookings` to `vehicles` was found.

The inspected `bookings` columns include booking identity, customer, service, pickup/destination, city/state, vehicle type, driver, status, fare and timestamps. There is no booking-bound vehicle identifier.

The inspected `vehicles` columns are:
- `id`
- `driver_id`
- `vehicle_type`
- `make`
- `model`
- `plate_number`
- `created_at`

No vehicle colour, photo URL, inspection status, approval status, or current-use status column was present in this table's inspected column list.

### 2. Passenger-facing RPC selects the latest vehicle

The live `customer_get_assigned_driver_details(p_booking_id)` function:
- requires an authenticated user;
- selects the booking only when it belongs to that user;
- requires an assigned driver and active trip status;
- checks that the assigned driver is approved;
- joins the driver's profile;
- uses a lateral query against `vehicles` filtered by `driver_id`, ordered by `created_at DESC`, limited to one row.

It returns driver name and phone, vehicle make/model/type/plate and a verified flag. It does not select a vehicle by a booking-specific vehicle ID.

This means adding or registering another vehicle for the same driver can change which vehicle the passenger sees, even though the booking's driver assignment has not changed.

### 3. Offer acceptance assigns driver, not vehicle

The inspected `customer_accept_driver_offer(p_offer_id)` function updates the booking with:
- `driver_id`
- `status = 'accepted'`
- `agreed_fare`

It does not select or persist a vehicle record for that booking.

## Risk

A passenger may be shown a vehicle record that is not the actual vehicle arriving. The current data model cannot reliably enforce:
- exact vehicle identity per trip;
- passenger approval of that vehicle before pickup;
- re-confirmation when a vehicle changes;
- audit evidence of which vehicle the passenger approved;
- a vehicle-specific inspection/approval gate.

This is a design gap confirmed by schema and function inspection. It is not evidence of a reported vehicle substitution incident.

## Recommended target design

Do not patch the passenger RPC alone. The assignment and confirmation lifecycle must be booking-bound.

### A. Vehicle readiness record

Extend the vehicle lifecycle in a migration proposal to include:
- vehicle colour;
- vehicle photo reference(s), stored in a private or appropriately controlled bucket with signed/authorized retrieval;
- plate number and vehicle class/type;
- inspection status, reviewer, timestamps and expiry;
- roadworthiness/insurance evidence references and expiry where legally appropriate;
- active/suspended status;
- audit timestamps and change history.

Do not treat a driver as vehicle-approved merely because the driver's account is approved.

### B. Booking-bound assignment

Add a nullable `bookings.vehicle_id` reference in an isolated migration design, with integrity rules ensuring the selected vehicle belongs to the assigned driver. Consider a composite constraint or a controlled assignment RPC so a vehicle belonging to another driver cannot be attached.

At offer acceptance, either:
1. the offer must identify a specific eligible vehicle and the acceptance transaction locks and assigns that exact vehicle; or
2. a separate dispatch step assigns a specific eligible vehicle before the passenger is told the driver is fully confirmed.

Do not infer the vehicle from `created_at DESC`.

### C. Passenger confirmation gate

For each booking, record:
- the assigned vehicle ID and immutable snapshot of key displayed identity fields;
- when the vehicle details were presented;
- the passenger's explicit accept/reject response and timestamp;
- the identity of the authenticated passenger who responded;
- any vehicle-change reason and prior/new vehicle snapshots.

A trip must not transition into pickup/arrival completion or `in_progress` until the assigned vehicle has been confirmed by the passenger. If the vehicle changes, invalidate the prior confirmation and require a fresh passenger decision. Define a safe cancellation/support path when the passenger rejects the vehicle.

### D. Authorization and privacy

- Keep vehicle assignment and confirmation writes behind authenticated, ownership-checked RPCs or server-side functions.
- Do not expose private vehicle inspection documents or raw storage paths.
- Show the minimum passenger-facing vehicle identity needed to identify the arriving vehicle.
- Keep driver phone disclosure behind the existing active-booking authorization boundary.
- Add audit records for administrative approval, suspension and reassignment.

## Isolated regression tests required

| Scenario | Expected result |
|---|---|
| Driver has one approved vehicle | Booking references that exact vehicle |
| Driver registers a second vehicle after offer acceptance | Existing booking still references the original assigned vehicle |
| Vehicle belongs to another driver | Assignment rejected |
| Vehicle is suspended or inspection expired | Vehicle cannot be assigned |
| Vehicle identity is incomplete | Passenger confirmation cannot proceed |
| Passenger rejects assigned vehicle | Trip cannot start; defined reassignment/cancellation path is used |
| Vehicle changes after passenger approval | Old approval invalidated; new vehicle requires fresh approval |
| Passenger attempts to confirm another customer's booking | Denied |
| Driver attempts to substitute vehicle without authorization | Denied and audited |
| Booking completes | Vehicle assignment and confirmation history remain available for legitimate dispute/safety review |

## Rollout boundary

- Read-only database inspection only.
- No live table, function, policy, or row was changed.
- No deployment or migration was run.
- Existing driver and vehicle counts previously inspected were both zero; there is currently no real fleet data in the inspected project to validate this flow end-to-end.
- Do not apply schema changes to production until a restorable backup and isolated test environment are available.

## Next recommended work

Review the frontend's passenger booking/trip screen and driver arrival/start-trip transitions against this target contract. Then prepare a migration proposal, RPC contract and test plan as code/docs on the feature branch only. Do not enable a trip-start path that bypasses explicit vehicle confirmation.
