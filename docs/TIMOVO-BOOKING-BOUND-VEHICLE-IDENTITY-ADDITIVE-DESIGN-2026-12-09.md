# TIMOVO Booking-Bound Vehicle Identity — Additive Design Specification
Date: 2026-12-09
Branch target: feature/timovo-live-trip-map
Status: Design only. Not implemented.

## 1. Objective
Ensure the vehicle a passenger approves is the same vehicle recorded for, displayed during, and used on the assigned booking. Preserve existing accounts, bookings, drivers, vehicles, offers, payments, and history. The implementation must be additive and backward-compatible during migration.

## 2. Current verified schema facts
- public.bookings has driver_id and a requested vehicle_type, but no vehicle_id or booking-bound vehicle assignment.
- public.vehicles has id, driver_id, vehicle_type, make, model, plate_number, and created_at.
- Vehicle rows have no colour or photo fields in the inspected schema.
- The vehicle table has a unique constraint on plate_number, a driver foreign key, and vehicle-type check.
- customer_get_assigned_driver_details selects the assigned driver's newest vehicle by created_at, not a vehicle tied to the booking.
- Current driver trip transitions permit accepted → arrived → in_progress → completed. They do not check a passenger vehicle-confirmation state.
- Existing booking status constraints do not include a new status for vehicle confirmation; do not overload booking status without a deliberate migration and UI compatibility plan.

## 3. Recommended additive data model
Prefer a separate assignment-history table rather than simply adding a mutable vehicle pointer. It preserves evidence when a vehicle is changed.

Suggested table: public.booking_vehicle_assignments
- id uuid primary key default gen_random_uuid()
- booking_id uuid not null references public.bookings(id)
- driver_id uuid not null references public.drivers(id)
- vehicle_id uuid not null references public.vehicles(id)
- Snapshot fields: vehicle_type, make, model, colour, plate_number, photo_url
- status text not null with a constrained set such as awaiting_passenger, confirmed, superseded, rejected
- proposed_at timestamptz not null default now()
- responded_at timestamptz
- responded_by uuid references auth.users(id)
- supersedes_assignment_id uuid references public.booking_vehicle_assignments(id)
- change_reason text (required for a replacement)
- created_at timestamptz not null default now()

Add a partial unique index to allow only one current assignment per booking (statuses awaiting_passenger or confirmed). Keep prior rows as immutable audit history. Add a composite ownership safeguard so the selected vehicle must belong to the booking's assigned driver; enforce it in a transactional RPC and, if practical, a database constraint using a unique (id, driver_id) key on vehicles and a composite foreign key (vehicle_id, driver_id).

Add vehicle attributes to vehicles additively:
- colour text (required before vehicle can be assigned to a passenger booking)
- photo_url text (private or appropriately access-controlled object path; never trust arbitrary external URLs)
- optional verification metadata for review state, reviewer, and timestamps if the existing verification model supports it.
Do not expose identity documents or private registration evidence through public vehicle photo URLs.

## 4. Transactional workflow
1. Customer creates pending booking as today.
2. Eligible drivers submit offers as today; no vehicle is yet represented as confirmed.
3. Customer accepts one offer; existing transaction assigns the driver and fare.
4. Assigned driver selects one of their registered, eligible vehicles and submits a proposal through a new authenticated RPC.
5. RPC locks booking and driver; verifies caller is the assigned driver, booking is accepted (not arrived/in progress/completed/cancelled), vehicle belongs to caller, vehicle details are complete, vehicle is eligible/verified, and requested service/vehicle type is compatible.
6. RPC writes an immutable snapshot assignment with status awaiting_passenger. It supersedes any prior pending proposal only through an explicit reasoned replacement path.
7. Passenger reads assignment only through a booking-participant-checked RPC and sees vehicle type, make/model, colour, registration number, and photo.
8. Passenger explicitly confirms or rejects through a new RPC. The RPC locks the assignment and booking and verifies the caller is the booking customer and assignment remains current.
9. Driver may mark arrived only after the current assignment is confirmed. Driver may start the trip only after confirmed assignment and valid arrival. Passenger can report a mismatch.
10. If vehicle must change after confirmation, driver cannot silently edit the snapshot. A new assignment is proposed, the old one is marked superseded, and passenger must reconfirm before trip start. If the trip has started, vehicle changes require a controlled incident/operations process, not ordinary self-service replacement.

## 5. Authorization and RLS
- Enable RLS on the new assignment table.
- Passenger SELECT: only the customer for that booking.
- Driver SELECT: only the assigned driver for that booking.
- No direct client INSERT/UPDATE/DELETE. Use narrowly scoped RPCs with explicit auth.uid() ownership checks and row locks.
- Do not allow an arbitrary authenticated user to confirm, reject, or replace an assignment.
- Service role/admin access must be separately audited and logged.
- Keep assignment snapshots immutable except status/response metadata changed by guarded RPCs.
- Restrict photo access to the booking participants and authorized reviewers as appropriate.

## 6. Compatibility and migration sequence
A. Complete a database + Auth + Storage backup and isolated restore before schema changes.
B. Create new table, indexes, RLS policies, and vehicle fields additively; do not drop or rename current fields.
C. Backfill no historical vehicle assignments by guessing. Old completed bookings remain historical records without fabricated assignment snapshots.
D. Deploy RPCs and tests to isolated test environment.
E. Update passenger and driver UI behind a feature flag. If assignment is missing, show a clear not-yet-confirmed state; never silently show the driver's newest vehicle as if it were booking-bound.
F. Gate driver arrival/start RPCs on passenger confirmation for newly enabled bookings.
G. Enable only after authorization, concurrency, mobile-device, and rollback tests pass.
H. Keep rollback additive: disable feature flag and revert UI/RPC usage without deleting assignment history.

## 7. Required tests before enablement
- Passenger A cannot read or confirm Passenger B's assignment.
- Driver A cannot propose a vehicle for Driver B's booking.
- Driver cannot propose another driver's vehicle.
- A pending offer or non-assigned driver cannot create assignment.
- Vehicle must have required fields and pass eligibility/verification.
- Two simultaneous proposals cannot create two current assignments.
- Passenger cannot confirm a superseded or stale proposal.
- Driver cannot mark arrived/start before passenger confirmation.
- A confirmed vehicle cannot be silently replaced by editing the underlying vehicle row.
- A replacement vehicle requires passenger reconfirmation.
- Vehicle change after trip start follows incident process.
- Existing bookings, payments, cancellations, reviews, and messages continue to work.
- Snapshot remains accurate if the driver later edits vehicle details.
- Test all supported service types and relevant vehicle classes.

## 8. Separate location validation finding
The inspected validate_new_booking() trigger checks whether any active service-city row has the requested city name, without matching state and country. A second trigger validates the state/city pair exists in Nigeria but does not require that exact pair to be active. Together, these checks can accept a booking for an inactive state/city pair if another active service area shares the same city name.

Required correction in a separate, tested migration: require one row where normalized state, city, country='Nigeria', and is_active=true all match the same booking. Apply equivalent exact-pair validation in driver service-area selection and offer acceptance. Add tests for repeated city names across states and inactive areas. Do not change this in production as part of this design-only step.

## 9. Release gate
Do not implement against the live database until the full backup and isolated restore are complete, migration rollback is tested, and the owner explicitly approves the implementation. This document is a proposal, not evidence that any feature has been implemented.
