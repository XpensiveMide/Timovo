# TIMOVO Dispatch and Vehicle Readiness — Live Read-Only Audit — 2026-12-09

**Project:** `xgtqeoeuxlvqwyqyolki`  
**Environment:** Current live Supabase project  
**Method:** Read-only SQL inventory and schema inspection  
**Changes:** None. No rows edited, no migrations applied, no driver availability changed, no booking dispatched.

## 1. Current live dispatch snapshot

| Check | Result |
|---|---:|
| Booking rows | 1 |
| Pending ride bookings | 1 |
| Assigned bookings | 0 |
| Bookings with agreed fare | 0 |
| Driver records | 1 |
| Approved drivers | 1 |
| Available drivers | 0 |
| Vehicle records | 1 |
| Active service-city records | 25 of 37 |
| Inactive service-city records | 12 of 37 |

The single booking is pending and has no assigned driver or agreed fare. The only driver is approved but currently unavailable. Therefore, the live database currently shows **no dispatch-ready driver**. Do not advertise a live pickup or promise an ETA from this snapshot.

## 2. Referential integrity spot checks

Read-only joins found:
- No booking with a missing customer profile.
- No booking with a missing referenced driver.
- No vehicle with a missing driver.

These checks cover the current rows only; they do not replace full constraint validation or ongoing monitoring.

## 3. Vehicle identity gap

The current `public.vehicles` table has:
- Required: `id`, `driver_id`, `vehicle_type`.
- Optional: `make`, `model`, `plate_number`.
- No columns for vehicle colour, vehicle photo, registration evidence status, inspection status, or booking-specific passenger approval.

The one existing vehicle row has a plate number, make and model populated. The live schema still cannot store all the passenger-facing vehicle identity details promised in the product vision. Do not infer colour, photo, roadworthiness or approval from the existence of a vehicle row.

## 4. Driver readiness gap

The current `public.drivers` schema includes `verification_status`, `is_available`, `vehicle_arrangement`, operating state and city, plus partner/rental arrangement fields. A driver being `approved` is not enough to make them dispatch-ready. Dispatch readiness also requires availability, a valid vehicle/arrangement, matching service area, current evidence and the required safety checks.

Current read-only result: one approved driver, unavailable.

## 5. Service-area caution

The service-cities table contains 37 rows, 25 currently active. “Active” is a database flag, not proof of:
- a verified and available driver in that city,
- a verified usable vehicle,
- support coverage,
- emergency escalation coverage,
- payment readiness,
- local routing/ETA accuracy,
- operational launch approval.

The national product ambition must remain distinct from actual city-by-city service availability.

## 6. Safe launch/dispatch gates

A booking must not be represented as confirmed until the backend has accepted it and the dispatch workflow has assigned an eligible driver. Before a driver can receive offers, require:
1. Approved driver verification and current required documents.
2. Explicit driver availability.
3. Service-area match for the booking.
4. Valid vehicle ownership/permission or documented rental arrangement.
5. Vehicle identity details sufficient for passenger review.
6. Any required vehicle inspection/registration evidence.
7. Dispatch and support coverage for the city.
8. Fare acceptance and booking state transitions enforced server-side.

Before pickup, show the assigned vehicle's make, model, colour, plate and photo where available; require passenger approval and re-approval if the assigned vehicle changes. The current schema does not yet provide the complete booking-bound approval mechanism; this remains a design/implementation gate, not a completed feature.

## 7. Recommended next engineering sequence

1. Complete and test a full off-site backup and restore before schema changes.
2. Build vehicle registration/evidence and eligibility in an isolated environment.
3. Bind one verified vehicle to each accepted booking.
4. Add passenger vehicle approval and block trip-start until approval is recorded.
5. Add a city activation checklist that requires real driver, vehicle, support and safety readiness—not just an active city flag.
6. Run end-to-end tests using synthetic users and bookings before any production release.

## 8. Explicit non-actions

- No booking was accepted, cancelled or dispatched.
- No driver was marked available.
- No vehicle data was edited.
- No service-city flags were changed.
- No RLS, grants, RPCs, triggers or migrations were changed.
- No production deployment was made.

**Conclusion:** The current live state is internally linked for the sampled booking, driver and vehicle records, but dispatch is not currently ready: the only approved driver is unavailable, the one booking is still pending and unassigned, and vehicle identity/approval capabilities are incomplete. Preserve the data and do not represent this as an operational ride service yet.
