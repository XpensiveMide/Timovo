# TIMOVO Vehicle Approval Gate — Safe Implementation Contract and Test Matrix — 2026-12-10

## Purpose
Specify the coordinated backend/frontend change required to ensure that a passenger approves the exact eligible vehicle assigned to their booking before a driver can start the trip. This is a design contract only; it has not been applied.

## Verified current backend behaviour
- `customer_accept_driver_offer(p_offer_id)` locks the pending booking, checks customer ownership, locks the driver, checks approved driver status, availability, operating state/city and active service city, then assigns the driver and agreed fare.
- The acceptance function currently does not bind a vehicle to the booking or check vehicle-level approval.
- `validate_driver_offer()` checks authenticated driver identity, minimum fare, booking state, driver approval/availability/area and active city. It does not validate an approved vehicle.
- `driver_update_trip_status(p_booking_id,p_next_status)` enforces assigned-driver identity and the sequence accepted → arrived → in_progress → completed. It does not enforce passenger vehicle approval at the in_progress transition.
- `customer_get_assigned_driver_details(p_booking_id)` verifies the booking belongs to the caller and is in an assigned active state, but reads the driver's latest vehicle row by creation time rather than a booking-bound vehicle.
- The frontend calls the acceptance RPC, displays driver/vehicle details, and allows Start Trip when the trip status is arrived. There is no passenger vehicle approval action today.

## Required data model
Exact names are provisional until migration design and compatibility review.

### 1. Vehicle review state
Each vehicle must have a server-controlled lifecycle such as:
- pending_review
- approved
- rejected
- suspended
- expired

The vehicle's approval must be attached to its immutable vehicle ID. Evidence records must reference both vehicle ID and driver ID, with evidence type, private storage object key, review state, expiry date, reviewer and timestamps. A driver-level document must not automatically approve every vehicle that driver registers.

### 2. Booking assignment snapshot
Each accepted booking must retain:
- `vehicle_id`: exact vehicle selected at acceptance
- safe public identity snapshot: type, make, model, colour, plate and optional approved vehicle image reference
- assignment timestamp and assignment source
- a vehicle-assignment revision/version

Snapshot values are needed so that later edits to a driver's profile or vehicle record do not silently change what a passenger previously approved. Private evidence paths and sensitive reviewer notes must never be included in passenger-facing data.

### 3. Passenger approval record
Persist an auditable approval record tied to booking, passenger, exact vehicle ID and assignment revision:
- approval state: pending / approved / declined / invalidated
- passenger ID derived from `auth.uid()`
- approved vehicle ID and revision
- decision timestamp
- optional structured mismatch reason on decline

Do not accept passenger ID, driver ID or approval timestamp as trusted client-supplied identity fields. The server derives identity and time.

## Required atomic workflow
1. **Offer submission:** reject drivers who lack an approved, non-expired, eligible vehicle. If multiple vehicles exist, the offer must identify the vehicle they intend to use, or the product must define a deterministic eligible-vehicle selection rule. Do not silently pick the latest vehicle.
2. **Offer acceptance:** in one transaction, lock booking and driver, recheck eligibility, lock selected vehicle, confirm it belongs to the driver and is approved/current, bind it to the booking, snapshot safe identity facts, create passenger approval state pending, accept one offer and reject competitors.
3. **Passenger display:** a narrowly scoped customer RPC returns only the assigned driver and the exact booking-bound vehicle snapshot for that customer's booking. It must not read a different vehicle after assignment.
4. **Passenger decision:** a customer-only RPC derives passenger identity from `auth.uid()`, locks the booking/assignment, and approves or declines only the currently assigned vehicle revision. Duplicate/replayed approvals must be idempotent and must not approve another booking.
5. **Arrival:** driver may report arrival, but that must not imply passenger consent. Arrival should preserve the pending approval state and show a clear passenger action.
6. **Trip start:** the driver status RPC must reject transition to `in_progress` unless the current assignment's exact vehicle ID and revision have an approved passenger decision. This server-side guard is mandatory even if the UI hides/disables Start Trip.
7. **Vehicle replacement:** any replacement changes the assignment revision, invalidates previous approval, creates a new pending passenger decision, and prevents start until the new vehicle is approved.
8. **Revocation/expiry:** if a vehicle's approval or evidence expires/revokes before start, the system blocks start and enters a documented reassignment/support path. If a trip is already in progress, do not abruptly erase trip access; use a safety incident workflow and human escalation.

## Compatibility and rollout rules
- Use additive nullable fields and new tables first; do not drop or rename current columns.
- Existing accepted/arrived bookings without a booking-bound vehicle need an explicit legacy handling rule. Do not guess a vehicle for an existing passenger after the fact.
- Do not allow legacy records to bypass the new trip-start guard silently. Decide whether they require manual confirmation, reassignment, or cancellation after support review.
- Preserve current fare model: driver proposes fare; passenger accepts. Do not add passenger bidding.
- Preserve current authentication and RLS. Keep SECURITY DEFINER functions on an empty search_path, schema-qualify all object references, derive user identity from auth.uid(), and explicitly grant execution only to required roles.
- Keep private vehicle evidence private. Passenger RPC returns safe public facts only.
- Roll back by disabling new booking/vehicle approval flow for newly created assignments while retaining old columns/data; never delete vehicle evidence or booking history during rollback.
- Do not apply to production until backup and restore are verified and all tests pass in an isolated project.

## Acceptance test matrix
| Test | Expected result |
|---|---|
| Driver has no vehicle | Cannot submit eligible offer |
| Vehicle pending review | Offer/acceptance denied |
| Vehicle approved but evidence expired | Offer/acceptance denied |
| Vehicle belongs to another driver | Assignment denied |
| Driver has two approved vehicles | Selected exact vehicle ID is bound and displayed |
| New vehicle registered after assignment | Existing booking snapshot remains unchanged |
| Passenger declines vehicle | Driver cannot start |
| Passenger approves exact vehicle revision | Start can proceed if all other trip rules pass |
| Driver swaps vehicle after approval | Approval invalidated; start denied |
| Driver calls RPC directly without approval | Start denied server-side |
| Approval replayed for another booking | Rejected |
| Two offers accepted concurrently | Exactly one driver and one vehicle assignment |
| Vehicle revoked before trip start | Start denied; support/reassignment path required |
| Legacy assigned booking has no vehicle ID | Explicit legacy policy applied; no guessed vehicle |
| Passenger attempts to approve another user's booking | Rejected |
| Passenger RPC attempts to read private evidence | No private evidence returned |

## Release checklist
- [ ] Full database backup completed and restore tested.
- [ ] Isolated Supabase test environment available.
- [ ] Migration reviewed independently and executed only in isolation.
- [ ] RLS and function grants reviewed.
- [ ] Concurrency, replay, stale approval, revocation and rollback tests pass.
- [ ] Frontend displays approval status and exact vehicle facts.
- [ ] Driver Start Trip UI follows backend state.
- [ ] Production deployment separately authorized.

## Explicit non-actions
No migration was created in `supabase/migrations`, no SQL was applied, no RPC or RLS policy changed, no frontend production behaviour changed, no booking or driver record was modified, and no deployment occurred.
