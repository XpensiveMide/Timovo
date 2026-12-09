# TIMOVO Booking-to-Vehicle Approval Gate — Backend and Frontend Gap Review — 2026-12-10

## Scope and non-actions
Read-only review of the live Supabase booking/offer/trip functions and RLS, plus the feature-branch frontend. No live rows, schema, policies, functions, settings, driver availability, bookings, offers, payments or deployments were changed.

## Confirmed current flow
1. Passenger creates a pending booking. The database forces `customer_offer = null`; the product flow is driver-proposed fare, not passenger bidding.
2. Driver inserts an offer. The database validates authenticated driver identity, approved verification, `is_available=true`, matching operating state/city, pending booking and active service city.
3. Passenger accepts using `customer_accept_driver_offer`. The function locks the booking and driver, rechecks approval/availability/area, accepts one offer, rejects competing pending offers, assigns the driver and marks the driver unavailable.
4. Driver progresses accepted → arrived → in_progress → completed through `driver_update_trip_status`.
5. Passenger frontend calls `customer_get_assigned_driver_details` to display assigned driver and vehicle information.

## Critical verified gaps

### A. Assigned vehicle is not bound to the booking
The `bookings` table has no `vehicle_id`. The `customer_get_assigned_driver_details` function selects the driver's most recently created vehicle row using `ORDER BY created_at DESC LIMIT 1`. This is not a stable booking-specific vehicle identity:
- The driver may have more than one registered vehicle.
- A new vehicle row can change which vehicle is shown for an already assigned booking.
- The function does not check any vehicle-specific verification or approval state.
- The result can show a vehicle that was not the vehicle intended at assignment.

### B. Driver offer and acceptance checks do not revalidate vehicle eligibility
The offer validation trigger and customer acceptance function check approved driver status, availability and service area, but do not require a currently approved, evidence-backed vehicle linked to the offer/booking. Availability activation does check for at least one vehicle row, but the later offer/acceptance paths do not independently revalidate vehicle eligibility. This is insufficient as a security boundary, especially while vehicle approval is not implemented.

### C. Trip-start RPC has no passenger vehicle approval gate
`driver_update_trip_status` checks that the caller is the assigned driver and enforces the state order accepted → arrived → in_progress → completed. It does not check:
- A booking-bound vehicle ID.
- Vehicle approval/current evidence.
- Passenger approval of the vehicle.
- Whether a replacement vehicle was made after assignment.

The frontend exposes the “Start trip” action when the booking status is arrived and calls this RPC directly. Therefore, the passenger cannot currently block trip start until the exact assigned vehicle has been approved.

### D. Frontend identity display is informational only
The passenger identity panel displays driver name, make/model/type and plate number, and labels the driver verified based on driver account approval. It does not request passenger consent or create an auditable approval event for a specific vehicle. “Verified driver” must not be interpreted as “this exact vehicle has been verified.”

### E. Offer RLS is not the whole authorization layer
The insert policy for `driver_offers` checks that `driver_id=auth.uid()`. The trigger supplies the important server-side checks. Keep those trigger checks and strengthen them; do not rely on the RLS insert policy alone.

## Required target workflow
1. Driver registers each vehicle independently.
2. Each vehicle receives its own evidence set and admin review state.
3. Only a currently eligible vehicle may be selected for a trip.
4. When an offer is accepted, the backend atomically binds the selected vehicle to the booking and confirms it still belongs to the assigned driver and is approved/current.
5. Passenger sees that exact booking-bound vehicle, including type/make/model/colour/plate and relevant safe vehicle photo where available.
6. Passenger explicitly approves or reports a mismatch. Persist the exact vehicle ID, passenger ID, approval timestamp and approval state in an auditable booking-linked record.
7. Driver may mark arrival, but cannot start the trip until passenger approval is recorded for the same vehicle ID.
8. Any vehicle replacement invalidates the prior approval and requires fresh passenger approval.
9. Vehicle revocation, expired evidence, driver suspension, or booking reassignment must fail closed and trigger a defined support/reassignment/cancellation process.

## Recommended acceptance tests
- Driver has two vehicles; assignment binds the intended one and passenger sees that same one.
- Add a newer vehicle after assignment; existing booking display remains unchanged.
- Vehicle not approved, expired or revoked; offer/acceptance fails.
- Driver's availability flag is stale; offer and acceptance fail after the availability-lease feature is implemented.
- Passenger declines the assigned vehicle; trip start remains blocked.
- Passenger approves vehicle A, driver attempts to switch to B; approval is invalidated and trip start remains blocked.
- Passenger approval is duplicated or replayed for another booking; server rejects it.
- Driver attempts to call trip-start RPC directly without approval; server rejects it.
- Two customers/driver race to accept offers; only one assignment and one vehicle binding succeeds.

## Implementation order
1. Finish restorable backup and isolated test environment.
2. Add vehicle-specific evidence/approval and expiry model.
3. Add booking-bound vehicle reference and audit-backed passenger approval.
4. Strengthen offer validation, offer acceptance, assigned-driver detail RPC and trip-start RPC together in one tested migration plan.
5. Update frontend to show a clear pending approval state and block the Start Trip action until server confirmation.
6. Run migration, RLS, race, regression and rollback tests in isolation before any live release.

## Release position
The current vehicle details panel is an informational display, not a passenger approval workflow. The current driver verification badge confirms the driver account only. Do not advertise vehicle-level verification or passenger vehicle approval as live features yet.
