# TIMOVO Follow-up: Booking Trigger and Vehicle Schema Verification
**Date:** 2026-12-09  
**Status:** Read-only metadata verification; no application tests run  
**Branch:** `feature/timovo-live-trip-map`

## Results

A follow-up read-only query confirmed that both booking INSERT validation triggers are currently attached to `public.bookings`:

- `validate_booking_location_before_insert` → `validate_booking_location()`
- `validate_new_booking_trigger` → `validate_new_booking()`

Therefore, the two-part booking validation described in FIND-03 is not merely a pair of orphaned functions: both triggers are attached. The design still has duplicated/split responsibility, so a synthetic regression test should verify their combined behavior for state, city, country and active status. Trigger execution order was not used as a security assumption; the functions enforce separate predicates.

The same metadata check found that the inspected `bookings` columns include `vehicle_type` and `driver_id`, but no booking-specific vehicle ID/reference. The `vehicles` table has a `driver_id` and `vehicle_type`. This supports the concern in FIND-01: the current passenger detail function chooses the driver's latest vehicle rather than a vehicle explicitly bound to the booking.

The following relevant trigger attachments were also confirmed:
- `driver_locations`: validation trigger runs before INSERT and UPDATE.
- `driver_offers`: eligibility validation runs before INSERT.
- `drivers`: protected-field/status triggers run before UPDATE.
- `bookings`: booking update protection, completed-trip location cleanup and status notifications are attached.

## What this establishes — and what it does not

- Trigger attachment metadata: **verified by read-only query**.
- Booking vehicle reference absent from the inspected booking columns: **verified for the queried vehicle/driver/status-related column set**.
- Whether all app/API write paths behave correctly: **not tested**.
- Whether the latest vehicle returned is wrong in a real booking: **not tested**.
- Any database or production change: **none**.

## Next safe step

Before designing any migration, inspect the full `vehicles` and `bookings` schema constraints and all code paths that create/accept offers. Then update the schema proposal on the feature branch only. Do not apply a migration until a complete backup and restore have been demonstrated and the user separately authorizes a production change.
