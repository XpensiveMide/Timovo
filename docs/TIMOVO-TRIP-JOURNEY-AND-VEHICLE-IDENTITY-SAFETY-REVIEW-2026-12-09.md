# TIMOVO Trip Journey and Vehicle Identity Safety Review — 2026-12-09

## Scope and safety boundary

Read-only review of the TIMOVO feature branch `feature/timovo-live-trip-map`, the current `index.html` passenger/driver flows, and the live Supabase function definitions and table columns. This review did not modify production or the database. No user records, bookings, vehicles, payments, or verification data were changed.

## Confirmed current journey

1. A customer creates a pending booking and sees driver fare offers.
2. A customer accepts an offer through the protected `customer_accept_driver_offer` RPC. The RPC locks and rechecks the booking and driver, requires an approved and available driver in the exact active service area, accepts the offer, assigns the driver, and makes the driver unavailable.
3. The driver sees the accepted trip in the active-trip list and can mark arrival.
4. After arrival, the driver can press “Start trip”; the client calls `driver_update_trip_status` with `in_progress`.
5. The customer sees trip status, optional live location, and driver identity details while the booking is active.

## Findings

### 1. Vehicle identity is not bound to a booking

The current `vehicles` table contains only `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, and `created_at`. It has no vehicle colour or vehicle photo columns. The `bookings` table has no `vehicle_id` column.

The customer details RPC `customer_get_assigned_driver_details` selects the driver's most recently created vehicle (`ORDER BY created_at DESC LIMIT 1`). It does not prove that this was the vehicle intended for this particular booking. If a driver registers multiple vehicles, or changes vehicles after acceptance, the customer can be shown the wrong vehicle.

The current customer UI displays driver name and vehicle make/model/type/plate, but no vehicle photo or colour, and it does not ask the customer to approve the exact vehicle.

### 2. Starting a trip is not gated by passenger vehicle approval

The driver UI offers “Start trip” when the booking status is `arrived`. The server-side `driver_update_trip_status` RPC checks that the caller is the assigned driver and that the status transition is valid. It does not check for a booking-specific vehicle assignment or passenger approval before changing the booking to `in_progress`.

This is a server-side safety gap, not merely a missing button. Hiding or disabling the client button alone would not enforce the rule.

### 3. Current vehicle registration is insufficient for identity confirmation

The driver vehicle form collects type, make, model, and plate number only. It does not collect colour or a vehicle photo, and the schema has no booking-bound selected vehicle. Vehicle details are therefore not sufficient for the passenger's requested pre-pickup visual verification.

### 4. Existing safeguards worth preserving

- Offer acceptance is a protected, row-locking RPC that rechecks driver approval, availability, exact operating state/city, and active service-area status.
- Driver trip status changes are performed through a protected RPC and enforce accepted → arrived → in_progress → completed.
- Driver and passenger trip views are scoped to their own active bookings by existing access controls.
- Live location is optional and is intended to be shared only for the assigned active trip.
- Existing bookings, offers, driver profiles, vehicles, and trip history should remain intact during any additive upgrade.

## Recommended additive design — not implemented

### A. Add a booking-specific vehicle assignment record

Introduce an additive `booking_vehicle_assignments` table rather than rewriting existing `vehicles` or `bookings` rows. Each proposal should link a booking, driver, and registered vehicle, and hold an immutable identity snapshot for that proposal:

- vehicle type, make, model, colour, registration/plate number;
- vehicle photo reference (private or otherwise access-controlled, with a controlled passenger view);
- proposal status such as `awaiting_passenger`, `confirmed`, `rejected`, or `superseded`;
- proposed, responded, and superseded timestamps;
- actor IDs and a minimal audit trail.

Use foreign keys and constraints so the proposed vehicle belongs to the assigned driver and the booking's assigned driver. Do not trust a client-supplied driver ID or vehicle details. The server must load the registered vehicle and create the snapshot.

### B. Require passenger confirmation

After a driver is assigned, the driver selects one of their registered, eligible vehicles and submits it through a server-validated RPC. The passenger sees the exact snapshot and can confirm or reject it.

A rejection should keep the trip from starting and route the case into a defined re-assignment/cancellation workflow. A vehicle change must supersede the prior confirmation and require fresh passenger approval. No silent substitution.

### C. Enforce the gate in the database

Update the protected trip-status RPC so the transition from `arrived` to `in_progress` is rejected unless the booking has one current, confirmed vehicle assignment for that exact booking and assigned driver. Lock the booking and relevant assignment row during the transition to prevent a race between vehicle replacement and trip start.

The passenger confirmation RPC must verify the authenticated user owns the booking. The driver proposal RPC must verify the authenticated user is the assigned driver and that the selected vehicle belongs to that driver. Do not allow direct client inserts/updates to assignment records. Apply participant-only RLS and least-privilege grants; keep privileged functions narrowly scoped and explicitly revoke default PUBLIC execution.

### D. Passenger-facing display

Before pickup and again at arrival, show:
- verified driver name and photo (where available);
- vehicle make/model/type, colour, and plate number;
- a clear vehicle photo;
- a clear “Confirm this vehicle” and “Report mismatch / Reject” action;
- confirmation status and the time it was confirmed.

If the details do not match the arriving vehicle, the passenger should not be pressured to board. Provide a clear report/cancel path and do not mark the trip in progress.

### E. Backward compatibility

Do not automatically assign the driver's latest vehicle to historical or already-active bookings. Existing bookings should remain readable and follow an explicit legacy handling rule. For new trips, require the new confirmation workflow before the driver can start. Any rollout to existing accepted/arrived trips must be separately planned and communicated.

## Required test plan before any rollout

1. Driver with one registered vehicle proposes it; only the matching passenger can confirm.
2. A different passenger cannot view or confirm the assignment.
3. Driver cannot propose a vehicle owned by another driver.
4. Driver cannot start before passenger confirmation.
5. Passenger rejects; driver cannot start.
6. Driver changes vehicle after confirmation; previous confirmation is superseded and start is blocked until reconfirmed.
7. Concurrent vehicle-change and start requests cannot bypass the gate.
8. Wrong plate, wrong colour, or wrong vehicle photo is reportable and blocks boarding/start.
9. Existing historical bookings remain intact and do not receive invented vehicle snapshots.
10. Realtime disconnect does not imply confirmation; server-side state remains authoritative.
11. Confirmed vehicle identity is visible only to the booking participants and authorized operations staff.
12. Mobile Safari and Android browser tests cover the full customer and driver journey.

## Recommended implementation order

1. Complete and verify a full database, Auth, and Storage backup plus isolated restore test.
2. Design and review the additive schema, RPCs, RLS, grants, and migration rollback.
3. Implement only on the feature branch and an isolated test project/branch; do not deploy to production.
4. Run SQL-level authorization and transition tests, including concurrency tests.
5. Update driver vehicle registration to capture colour and photo, with file validation and safe storage.
6. Add passenger review/confirmation and mismatch reporting UI.
7. Test on real iPhone and Android devices with separate customer and driver accounts.
8. Only after explicit approval and verified recovery, plan a controlled release.

## Current decision

No code, schema, production setting, booking, or account was changed during this review. The next safe milestone is still backup and restore readiness, followed by implementation in an isolated environment.