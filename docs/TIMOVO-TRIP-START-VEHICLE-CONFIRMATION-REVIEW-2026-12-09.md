# TIMOVO Trip Start, Vehicle Identity and Passenger Confirmation Review — 2026-12-09

## Scope and safety
Read-only review of the existing feature-branch `index.html` and live Supabase schema/function definitions. No database rows, schema, production code, deployment, payment configuration, or user accounts were changed.

Repository: `XpensiveMide/Timovo`  
Reviewed branch: `feature/timovo-live-trip-map`  
Reviewed frontend file SHA: `86aad82d7def34233a39cfa9df54dd8563a4c37f`

## Confirmed current journey
1. A customer creates a pending booking.
2. A driver sends a fare offer.
3. The customer accepts the offer. `customer_accept_driver_offer` assigns the driver, changes the booking to `accepted`, and sets the driver unavailable.
4. The driver dashboard offers “I've arrived at pickup” and calls `driver_update_trip_status(..., 'arrived')`.
5. After arrival, the driver dashboard immediately offers “Start trip” and calls `driver_update_trip_status(..., 'in_progress')`.
6. The customer booking card shows progress and calls `customer_get_assigned_driver_details` to show the assigned driver's identity and vehicle.

## Findings

### 1. No passenger vehicle-identity approval gate
The driver can move an `arrived` booking to `in_progress` directly. The database function checks that the caller is the assigned driver and that the current status is `arrived`, but it does not require passenger confirmation of the vehicle.

The frontend mirrors this: the driver sees a direct “Start trip” action for every `arrived` trip. There is no passenger “Confirm this is the correct vehicle” action and no mismatch/reject workflow.

### 2. Vehicle details are not bound to the booking
`customer_get_assigned_driver_details` selects the latest vehicle row belonging to the assigned driver, ordered by `created_at DESC`. It does not select a vehicle linked to the booking.

This can show the wrong car if a driver registers multiple vehicles, changes vehicles, or edits/creates a newer record after accepting a booking. The current response contains driver name/phone, vehicle make/model/type, plate number and verification flag; it does not include vehicle colour or a vehicle photo.

### 3. Vehicle records lack identity fields needed by the product promise
The current `vehicles` table contains: `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`. It has no colour, vehicle photo, or per-vehicle verification state. The driver vehicle list currently reads type/make/model/plate only.

### 4. Existing protections worth preserving
- Booking records are protected from direct authenticated client updates/deletes by `protect_booking_records_trigger`.
- Offer acceptance is handled through a locking, ownership-checked RPC and checks driver approval, availability, and exact active service area.
- Trip status changes are handled through a participant/assigned-driver checked RPC with explicit status transitions.
- Passenger access to assigned driver details is restricted to the customer who owns the booking and an active assigned trip.
- Existing cancellation, notification, live-location, chat, and review flows should remain intact.

## Required additive design (not implemented)

### A. Vehicle profile enhancement
Add optional vehicle fields through a forward-only migration:
- `colour` (normalized text)
- `photo_path` (private or otherwise access-controlled object path; avoid storing arbitrary user-supplied URLs)
- `verification_status` / review metadata if vehicle verification is introduced

Require valid make/model/type/plate/colour and a reviewed vehicle before it can be selected for a public trip. Keep existing vehicle rows and accounts intact. Do not invent/backfill colour or photo for historical vehicles.

### B. Booking-bound immutable assignment snapshot
Create an additive `booking_vehicle_assignments` table, one current assignment per booking plus retained history. Store:
- booking_id, driver_id, vehicle_id
- immutable snapshot of vehicle_type, make, model, colour, plate_number and photo reference
- status: `awaiting_passenger`, `confirmed`, `rejected`, `superseded`
- proposed_at, responded_at, response reason, created_by

A driver proposes the actual vehicle for that booking. The database must verify that the caller is the assigned driver, the booking is active and not started, and the selected vehicle belongs to that driver and is eligible. Snapshot fields at proposal time so later edits to the vehicle profile cannot silently change what the passenger approved.

### C. Passenger response
Provide narrowly scoped RPCs:
- `customer_confirm_booking_vehicle(booking_id, assignment_id)`
- `customer_reject_booking_vehicle(booking_id, assignment_id, reason)`

Each RPC must verify the authenticated customer owns the booking, the assignment belongs to that booking and assigned driver, the booking has not started, and the assignment is still awaiting a response. Make responses idempotent and prevent a passenger from confirming an old/superseded proposal.

Only booking participants and authorized administrators should read assignment details. No direct client INSERT/UPDATE/DELETE on assignment history; use guarded RPCs.

### D. Enforce the gate in the database, not only the interface
Update `driver_update_trip_status` so transition to `in_progress` is rejected unless the current booking-bound assignment is `confirmed`. Lock the booking and current assignment in a consistent order to avoid race conditions. Re-check ownership and status within the same transaction.

A new vehicle proposal after confirmation must supersede the old assignment, return the booking to `arrived`/awaiting approval, and require fresh passenger confirmation. Never allow a changed vehicle to inherit an earlier approval.

### E. Frontend flow
Passenger booking card:
1. Show driver name and verified status.
2. Show the exact proposed vehicle: type, make/model, colour, plate and photo.
3. Show a clear “Confirm vehicle” and “This is not the vehicle” response.
4. Keep the trip at “Driver arrived — vehicle confirmation required” until approved.
5. If rejected or a replacement is proposed, explain that a new vehicle must be checked; keep trip start blocked.

Driver active-trip card:
1. Select one of the driver's eligible registered vehicles for the booking.
2. Show the exact snapshot sent to the passenger.
3. Show “Waiting for passenger confirmation”.
4. Enable “Start trip” only after the server confirms the current assignment is approved.
5. If vehicle changes, require a new proposal and passenger approval.

Do not use browser-only state as the source of truth. Refresh and realtime events should always re-read the server-authorized assignment state.

## Safe implementation and test order
1. Complete and verify the full database/Auth/Storage backup and a restore test first. Current backup folders exist in Dropbox but remain empty; the full backup is not complete.
2. Prepare migration and RPC changes on an isolated test database/branch, never directly on production.
3. Add vehicle fields and assignment history table without altering old booking rows.
4. Add participant-only RLS, revoke direct client writes, and grant only required RPC execution.
5. Add proposal/confirm/reject RPCs with row locks, authorization checks, idempotency and immutable snapshots.
6. Update trip-start RPC to require the latest confirmed assignment.
7. Update the passenger and driver screens.
8. Test: passenger cannot confirm another user's booking; driver cannot propose another driver's vehicle; passenger cannot confirm stale assignment; start fails before confirmation; start succeeds after confirmation; vehicle replacement revokes prior approval; two concurrent proposals/confirmations cannot create conflicting current assignments; cancellation and completion continue to work; historical bookings remain readable.
9. Test with two separate customer accounts and two driver accounts, plus a real-device mobile pass.
10. Only after passing tests and restore verification should a separately reviewed production migration/deployment be considered.

## Decision
The next implementation milestone should be **booking-bound vehicle identity + passenger approval + server-enforced trip-start gate**. This is a safety-critical prerequisite, not a cosmetic UI feature. It must be additive and backward-compatible. No implementation or production change was made in this review.
