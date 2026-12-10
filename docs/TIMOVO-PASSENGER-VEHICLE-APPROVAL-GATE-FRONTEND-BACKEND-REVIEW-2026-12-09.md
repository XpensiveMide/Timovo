# TIMOVO — Passenger Vehicle Approval Gate and Frontend/Backend Enforcement Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project reviewed:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only review of the feature-branch frontend and live database RPC definitions. No code, database, Auth, Storage, or deployment changes were made.

## Executive finding

The current driver interface offers a direct “Start trip” action after the driver marks arrival. The backend RPC `driver_update_trip_status(p_booking_id, p_next_status)` authorizes the assigned driver and enforces the status sequence, but it does not require a passenger to confirm the assigned vehicle.

The passenger interface displays driver identity and vehicle make/model/type/plate after assignment, but it has no explicit accept/reject vehicle confirmation step in the inspected function `renderAssignedDriverIdentity`. The backend does not store a booking-bound vehicle ID, and the passenger-facing RPC retrieves the driver's latest vehicle record. Therefore the UI cannot reliably ask the passenger to approve the exact vehicle assigned to that trip.

This is a critical product-safety and workflow gap for TIMOVO's stated requirement that passengers see and approve the exact vehicle before pickup/trip start.

## Verified frontend evidence

### Passenger screen

The feature-branch `index.html` function `renderAssignedDriverIdentity(container, bookingId)`:
- calls `customer_get_assigned_driver_details`;
- displays driver name;
- displays vehicle make/model/type and plate;
- displays a call-driver link when a phone number is returned.

The inspected function does not render:
- an explicit “This is my assigned vehicle” confirmation;
- a reject / report mismatch action;
- a confirmation timestamp or recorded approval state;
- a blocking state while passenger approval is pending.

### Driver screen

The inspected driver active-trip UI creates a status button:
- `accepted` → “I've arrived at pickup”;
- `arrived` → “Start trip”;
- `in_progress` → “Complete trip”.

The button calls `driver_update_trip_status` with the next status. The frontend does not first check a passenger vehicle-confirmation state.

## Verified backend evidence

The live `driver_update_trip_status` RPC:
- requires an authenticated user;
- checks that the booking is assigned to that user;
- locks the booking row;
- permits only `arrived`, `in_progress`, or `completed` as requested next states;
- requires current status `accepted` before `arrived`;
- requires current status `arrived` before `in_progress`;
- requires current status `in_progress` before `completed`;
- updates status and relevant timestamps.

It contains no check for:
- a vehicle ID attached to the booking;
- passenger acceptance of that vehicle;
- an approval timestamp or authenticated passenger approval identity;
- invalidation of approval if vehicle assignment changes.

Because the backend RPC is the authoritative state transition, adding a disabled button or client-side confirmation prompt alone would not enforce the rule. The server-side transition must reject trip start until valid passenger confirmation exists.

## Required target journey

1. Driver receives and accepts an eligible booking with a specific approved vehicle selected.
2. Booking is assigned both the driver ID and exact vehicle ID in one controlled transaction.
3. Passenger sees driver name, vehicle make/model, colour, vehicle class, plate and appropriate vehicle photo.
4. Passenger explicitly confirms “This is my vehicle” or rejects/reports a mismatch.
5. Backend stores the passenger's decision, user identity and timestamp against that booking and vehicle assignment.
6. Driver may record arrival.
7. Backend allows `arrived → in_progress` only if:
   - the booking still has the same assigned driver;
   - the booking still has the same assigned vehicle;
   - that vehicle remains eligible and approved;
   - passenger confirmation exists for that exact vehicle assignment;
   - confirmation has not been invalidated or superseded.
8. If vehicle changes, the prior confirmation is invalidated and a new passenger decision is required before trip start.
9. Rejection or mismatch enters a defined safe workflow: pause start, alert support/dispatch, and allow a controlled reassignment or cancellation. Do not pressure the passenger to accept.

## Backend design requirements

- Add a booking-bound vehicle foreign key and enforce that the vehicle belongs to the assigned driver.
- Add a dedicated vehicle-confirmation record or an equivalent append-only audit model; do not rely on a mutable boolean alone.
- Record booking ID, vehicle ID, passenger user ID, decision, decision timestamp, and assignment/version identifier.
- Restrict confirmation writes to the authenticated booking owner through a controlled RPC.
- Restrict assignment changes to an authorized dispatch/driver workflow and record the reason.
- Invalidate prior confirmation on every vehicle reassignment.
- Make `driver_update_trip_status(..., 'in_progress')` reject if confirmation is absent, rejected, stale, or for a different vehicle/assignment version.
- Keep the existing driver ownership and row-lock checks.
- Preserve an auditable record for complaints and safety review.

## Acceptance tests required in an isolated environment

| Scenario | Expected result |
|---|---|
| Passenger has not responded to vehicle details | Driver cannot start trip |
| Passenger confirms the assigned vehicle | Assigned driver can start after arrival |
| Passenger rejects the assigned vehicle | Driver cannot start; mismatch workflow opens |
| Driver attempts to start another customer's trip | Denied |
| Driver attempts to start before arrival | Denied |
| Vehicle changes after passenger confirmation | Previous confirmation invalidated; start denied |
| Another vehicle is added to the driver's account | Existing booking's assigned vehicle does not change |
| Vehicle belongs to a different driver | Assignment rejected |
| Vehicle becomes suspended after confirmation | Start denied pending authorized resolution |
| Passenger tries to confirm a vehicle on a different booking | Denied |
| Repeated confirmation request | Idempotent result; no duplicate conflicting approval |
| Confirmation event is retried after network interruption | Existing decision safely returned; no false new approval |

## Rollout boundary

- Feature branch reviewed; no frontend edits made.
- Live database function definitions inspected read-only; no database writes.
- No migrations, RLS changes, Storage changes, or production deployments.
- Existing inspected database had zero drivers and zero vehicles, so no real-world fleet/vehicle flow can currently be validated end-to-end.
- Do not enable this workflow in production until a restorable backup and isolated test environment are available and the complete passenger/driver regression suite passes.

## Next step

Prepare a single coherent migration proposal covering booking-bound vehicle assignment, passenger confirmation history, and the server-side trip-start gate. Keep it as a reviewed proposal until an isolated test environment exists. Then add frontend confirmation/rejection states to both passenger and driver journeys without weakening backend enforcement.
