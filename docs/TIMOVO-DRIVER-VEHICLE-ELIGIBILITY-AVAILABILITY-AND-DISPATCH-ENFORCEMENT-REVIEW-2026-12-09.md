# TIMOVO Driver Vehicle Eligibility, Availability and Dispatch Enforcement Review

**Date:** 2026-12-09  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Environment:** Read-only review of the connected Supabase project and feature-branch source  
**Status:** Design and acceptance contract only. No database, frontend, storage, payment, deployment, or production changes were made.

## Executive finding

TIMOVO currently checks that a driver is approved, has an active operating city, has a permitted vehicle-arrangement value, and has at least one row in `public.vehicles` before allowing the driver to go online. That vehicle check is only an existence check. It does **not** establish that any vehicle has passed review, is valid, is safe, or is suitable for the service being offered.

The same gap exists later in the dispatch path: the database trigger that validates a driver's fare offer checks driver approval, online status, operating area, booking state and active city, but does not check vehicle approval or vehicle/service compatibility. The customer acceptance RPC repeats those driver and area checks, but likewise does not check the vehicle. Therefore the online button alone cannot enforce a future vehicle-review programme.

The enforcement must be database-side in every authoritative transition, not just a hidden/disabled frontend button.

## Verified current implementation

### 1. Driver availability

The current `driver_set_availability(p_available boolean)` SECURITY DEFINER RPC:

- Requires an authenticated user.
- When switching online, requires a driver row joined to **any** row in `vehicles`.
- Requires driver verification status `approved`.
- Requires vehicle arrangement in `own_vehicle`, `partner_vehicle`, or `rented_leased`.
- Requires the driver's operating state/city to match an active Nigerian `service_cities` row.
- Then updates `drivers.is_available`.

It does not check a vehicle review state, expiry, suspension, document validity, or service compatibility.

### 2. Fare-offer insertion

The `Drivers create offers` RLS policy only checks that `driver_offers.driver_id = auth.uid()`. A SECURITY DEFINER `validate_driver_offer()` trigger provides the actual server-side checks. It locks the booking and driver and checks:

- authenticated caller matches the submitted driver;
- fare is at least ₦100;
- driver exists and is approved and online;
- driver operating state/city match the booking;
- booking is pending and is not the driver's own booking;
- booking city is active.

It does not verify that the driver has an approved vehicle or that a vehicle can perform the booking's `service_type`.

### 3. Customer accepts an offer

The `customer_accept_driver_offer(p_offer_id)` SECURITY DEFINER RPC locks the booking and driver, checks customer ownership, pending booking state, driver approval/availability/operating area and active service city, then assigns the driver and agreed fare. It does not revalidate an approved vehicle or bind a specific vehicle to the booking.

This is a second authoritative gate and must not rely on the earlier offer-time check: vehicle eligibility can change between offer submission and customer acceptance.

### 4. Trip start

The current `driver_update_trip_status(p_booking_id,p_next_status)` RPC locks the booking and verifies the authenticated driver is assigned. It enforces accepted → arrived → in_progress → completed, but the arrived → in_progress transition has no vehicle approval or passenger vehicle-confirmation gate.

Vehicle eligibility at dispatch and vehicle identity/approval at trip start are related but distinct controls. The latter also needs a booking-bound vehicle and passenger approval record; it is covered by the separate vehicle-approval acceptance contract.

### 5. Current data model and frontend

The live `vehicles` table currently contains only `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, and `created_at`. It has no approval status, colour, photo, expiry, capacity, or service-compatibility fields.

The driver frontend inserts a vehicle row directly with driver ID, type, make, model and plate number. The driver vehicle list reads and displays those same fields. The frontend availability panel estimates readiness using driver arrangement and the count of registered vehicles. The online toggle calls the database RPC, which is authoritative but currently repeats the same weak “any registered vehicle” condition.

## Required target behaviour

A driver may go online only if all of the following are true:

1. Driver identity/account review is approved and the driver is not suspended or otherwise restricted.
2. Driver has a valid vehicle arrangement appropriate to the vehicle being used.
3. Driver has an active operating area in TIMOVO.
4. At least one vehicle owned/operated by that driver is in the explicit `approved` state, not expired, suspended, rejected, retired, or pending review.
5. That vehicle has all required current evidence and has not passed any relevant expiry date.
6. The vehicle is approved for at least one service category the driver is permitted to receive.
7. The driver is not blocked by an unresolved operational restriction.

A driver may send a fare offer only if there is at least one currently approved vehicle compatible with that specific booking service. This check must be performed by the database when the offer is inserted.

When the passenger accepts an offer, the server must re-check eligibility and bind one exact approved vehicle to the booking in the same transaction as driver assignment. Do not select “the driver's latest vehicle” later: the vehicle used for that booking must be explicit and immutable except through a controlled reassignment workflow.

If the driver loses eligibility after going online, TIMOVO should set the driver offline when an administrative suspension/rejection/expiry takes effect, prevent new offers and new assignments, and notify the driver. An already active trip must not be silently reassigned or erased; route it through a defined safety/operations process.

## Recommended data design

Use the existing vehicle registration/verification specification as the source of vehicle evidence requirements. The minimum logical fields are:

- `review_status`: `draft`, `pending_review`, `approved`, `rejected`, `suspended`, `expired`, `retired`.
- `reviewed_at`, `reviewed_by`, `review_note`, and a review-history/audit record.
- `valid_until` or separate document expiry dates where applicable.
- `service_types` or, preferably, a normalized vehicle-to-service eligibility relation.
- Vehicle identity attributes and evidence described in the vehicle registration specification.

Do not treat a driver's document approval as automatic vehicle approval. Driver approval and vehicle approval must remain independent. A driver may have multiple vehicles, with different review outcomes.

For each accepted booking, add a booking-bound vehicle reference (for example `bookings.vehicle_id`) with a foreign key to the selected vehicle. The acceptance transaction must verify the vehicle belongs to the assigned driver and is approved and compatible with the booking service. Record a vehicle snapshot or immutable assignment history so later edits to a vehicle profile cannot rewrite what the passenger was shown for a past trip.

Vehicle exterior photos and sensitive ownership/registration documents require separate access policies. Do not make identity or registration documents public. Do not reuse the driver's identity-document bucket as a public vehicle-photo store.

## Database enforcement design

The future implementation should update all of these paths together:

1. **Vehicle submission:** new vehicle rows start as `pending_review`; drivers cannot set their own approval state or reviewer metadata. Only a guarded admin workflow can approve, reject, suspend, expire or retire a vehicle.
2. **Availability RPC:** for `p_available = true`, require an approved, currently valid vehicle and active operating area. For `false`, always allow a driver to go offline even if the driver or vehicle is no longer eligible.
3. **Offer-validation trigger:** lock the booking, then the driver, then a compatible candidate vehicle in a consistent lock order. Require a currently approved vehicle for the booking's service. Reject stale or ineligible offers server-side.
4. **Offer-acceptance RPC:** re-check the selected offer and driver; lock/revalidate the chosen compatible vehicle; bind that exact vehicle to the booking in the same transaction. If no eligible vehicle remains, fail cleanly and leave the booking pending.
5. **Vehicle review/suspension workflow:** serialize status changes with offer and acceptance checks. When a vehicle is suspended or expires, prevent new offers/acceptances using it and set the driver offline if no other eligible vehicle remains.
6. **Trip-start RPC:** separately require that the booking-bound vehicle remains valid and that the passenger has explicitly approved the exact vehicle identity presented for that booking. No client-side-only check.
7. **Read models/UI:** show each vehicle's review state and explain why a driver cannot go online. Do not reveal private evidence files to passengers.

Avoid adding a permissive direct client update path for approval fields. Keep security-definer functions narrowly scoped, with fixed search paths, authenticated identity checks, explicit ownership/admin checks, and explicit EXECUTE grants. Do not weaken existing `auth.uid()`, RLS, or service-role boundaries.

## Locking and race-condition requirements

The implementation must use a consistent transaction lock order across offer creation, offer acceptance, vehicle suspension/expiry, and driver availability changes. At minimum:

- serialize booking-level offer/acceptance operations on the booking row;
- serialize driver state/availability on the driver row;
- lock the selected vehicle row while checking and binding it;
- make the vehicle review action contend on the same vehicle row;
- enforce foreign keys and uniqueness for booking-to-vehicle assignment/history;
- ensure two concurrent offers/acceptances cannot bind an ineligible or different vehicle silently.

A design that checks vehicle status with a non-locking frontend SELECT and then inserts an offer is not sufficient.

## Required acceptance tests

| Scenario | Expected result |
|---|---|
| Driver approved, active city, arrangement set, but no vehicle | Cannot go online |
| Driver has only pending-review vehicle | Cannot go online |
| Driver has only rejected/suspended/expired/retired vehicle | Cannot go online |
| Driver has one approved, valid vehicle | May go online if all other requirements pass |
| Driver has multiple vehicles, one approved and one pending | May go online; only the approved vehicle is eligible |
| Approved car but booking requires a service the car is not approved for | Offer insertion rejected |
| Approved compatible vehicle, driver online, booking pending and in active city | Offer may be submitted |
| Driver bypasses frontend and inserts offer directly | Database trigger enforces the same eligibility rules |
| Vehicle is suspended after offer submission but before passenger acceptance | Acceptance fails; booking remains pending |
| Vehicle expires during an offer/acceptance race | Transaction serialization produces a safe result; no invalid assignment |
| Driver has no eligible vehicle and taps Go offline | Offline action succeeds |
| Driver has another eligible vehicle after one vehicle is suspended | Driver may remain/go online, but suspended vehicle cannot be assigned |
| Passenger accepts offer | Exact approved vehicle is bound to the booking in the same transaction |
| Driver tries to start trip with a different or unapproved vehicle | Trip-start RPC rejects it |
| Passenger has not approved the exact assigned vehicle | Trip cannot enter `in_progress` |
| Non-admin attempts to change vehicle review state or reviewer fields | Rejected by database permissions/guard |
| Wrong driver attempts to submit or accept against another driver's vehicle | Rejected |
| Concurrent offers target the same booking | Existing booking lock and transaction rules prevent conflicting assignment |
| Existing historical bookings have no vehicle ID | Remain readable; do not invent a historical vehicle assignment |
| Vehicle document or photo is private | Only authorized driver/admin access; passenger receives only the approved display-safe vehicle details |

## Safe implementation sequence

1. Obtain a complete, restorable database backup and separate Auth/Storage recovery plan. The existing backup workspace is not a complete backup.
2. Obtain an isolated restored development database. Do not create a paid Supabase branch without explicit cost approval.
3. Reconcile the current hosted schema and all 39 recovered migration sources against that isolated database.
4. Add the vehicle review schema, protected admin review workflow, and service compatibility model in the isolated environment.
5. Add availability, offer-validation, acceptance, suspension/expiry, and trip-start enforcement as one reviewed dependency set.
6. Add the booking-bound vehicle and immutable assignment history with a safe backfill strategy; leave legacy bookings unassigned rather than guessing.
7. Run the full acceptance matrix with separate driver, passenger, and admin identities, including concurrent transactions and direct API/RPC bypass attempts.
8. Verify all existing booking, cancellation, payment, notification, and driver dashboard paths still work.
9. Only after restore and regression gates pass, prepare a reviewed feature-branch implementation and explicit release plan. Production deployment remains a separate approval.

## Scope and non-actions

This report records a read-only review of current source and database definitions. No SQL was applied. No migration was created or run. No vehicle, driver, booking, user, storage object, secret, or payment data was changed. No feature-branch application code was changed and no deployment was triggered.

## Related specifications

- [Vehicle registration, verification and fleet eligibility specification](TIMOVO-VEHICLE-REGISTRATION-VERIFICATION-AND-FLEET-ELIGIBILITY-SPECIFICATION-2026-12-09.md)
- [Booking-bound vehicle identity and passenger confirmation review](TIMOVO-BOOKING-BOUND-VEHICLE-IDENTITY-AND-PASSENGER-CONFIRMATION-REVIEW-2026-12-09.md)
- [Passenger vehicle approval gate frontend/backend review](TIMOVO-PASSENGER-VEHICLE-APPROVAL-GATE-FRONTEND-BACKEND-REVIEW-2026-12-09.md)
- [Vehicle approval acceptance tests and safe implementation contract](TIMOVO-VEHICLE-APPROVAL-ACCEPTANCE-TESTS-AND-SAFE-IMPLEMENTATION-CONTRACT-2026-12-09.md)
