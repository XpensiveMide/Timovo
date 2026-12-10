# TIMOVO — Authorization Function and RLS Mapping
Date: 2026-12-10
Project reviewed: xgtqeoeuxlvqwyqyolki
Target branch: feature/timovo-live-trip-map

## Scope and safety

Read-only review of public SECURITY DEFINER functions, table columns, and selected public RLS policies. No table rows were exported. No users, bookings, permissions, policies, functions, or application data were changed. No behavioral security tests were run.

This is a code/configuration review, not proof that the application is secure. All findings require isolated behavioral tests before any production change.

## 1. Function-to-test mapping

The following 17 SECURITY DEFINER functions were observed with EXECUTE granted to authenticated and not to anon:

| Function | Test matrix cases | Guard visible in definition |
|---|---|---|
| admin_review_trip_safety_report(p_report_id uuid, p_status text, p_admin_note text) | AUTH-013, AUTH-014, AUTH-025, AUTH-029 | Requires auth.uid() in admin_users; validates status and note length |
| admin_set_driver_verification(p_driver_id uuid, p_status text) | AUTH-007, AUTH-013 | Requires signed-in admin; approval requires four approved document types and at least one registered vehicle |
| admin_set_service_city_active(p_city_id uuid, p_active boolean) | AUTH-014 | Requires signed-in admin; validates Nigerian service area |
| customer_accept_driver_offer(p_offer_id uuid) | AUTH-003, AUTH-004, AUTH-008 to AUTH-012 | Requires signed-in customer to own pending unassigned booking; checks driver approval, availability, exact operating state/city, active service city, pending offer |
| customer_cancel_assigned_booking(p_booking_id uuid, p_reason text) | AUTH-003, AUTH-004 | Requires booking customer ownership; only accepted/arrived assigned trip; validates reason |
| customer_cancel_pending_booking(p_booking_id uuid, p_reason text) | AUTH-003, AUTH-004 | Requires booking customer ownership; only pending unassigned booking; validates reason |
| customer_get_assigned_driver_details(p_booking_id uuid) | AUTH-017, AUTH-027, AUTH-028 | Requires booking customer ownership and accepted/arrived/in_progress state; returns assigned driver's details and a vehicle record |
| driver_cancel_assigned_booking(p_booking_id uuid, p_reason text) | AUTH-005, AUTH-006 | Requires assigned driver ownership; only accepted/arrived trip; validates reason |
| driver_set_availability(p_available boolean) | AUTH-008, AUTH-009 | When enabling, requires approved driver, registered vehicle, active service area, and allowed vehicle arrangement |
| driver_set_service_area(p_state text, p_city text) | AUTH-010, AUTH-011 | Requires signed-in user with driver row and a valid Nigerian service area; sets driver unavailable while changing |
| driver_set_vehicle_arrangement(p_arrangement text) | AUTH-008, AUTH-009 | Requires signed-in driver row; validates arrangement; no_vehicle forces unavailable |
| driver_update_trip_status(p_booking_id uuid, p_next_status text) | AUTH-005, AUTH-006, AUTH-019 | Requires assigned driver ownership and sequential accepted → arrived → in_progress → completed transitions |
| get_my_trip_rating_summary() | AUTH-023, AUTH-024 | Requires sign-in; returns aggregate for current user |
| get_trip_counterpart_profile(p_booking_id uuid) | AUTH-015, AUTH-016, AUTH-017 | Requires signed-in booking participant; allows accepted/arrived/in_progress/completed |
| get_trip_counterpart_reputation(p_booking_id uuid) | AUTH-015, AUTH-016, AUTH-017 | Requires signed-in booking participant; allows assigned trip states |
| submit_trip_review(p_booking_id uuid, p_rating integer, p_comment text) | AUTH-023, AUTH-024 | Requires completed trip and passenger or assigned driver; rating/comment validation; duplicate review rejected |
| submit_trip_safety_report(p_booking_id uuid, p_category text, p_description text) | AUTH-025, AUTH-029 | Requires passenger or assigned driver on booking; validates category and description |

All 17 above were found executable by authenticated and not executable by anon in the inspected privilege query. This does not test inherited PUBLIC grants or other function overloads beyond the reviewed result set; recheck effective privileges as part of final test setup.

## 2. RLS policy observations

### Bookings
- SELECT allows the customer, assigned driver, or a verified/available driver whose operating city/state matches an active service city for a pending booking.
- INSERT requires customer_id = auth.uid(), status = pending, and driver_id IS NULL.
- No UPDATE policy was included in the inspected policy result. Confirm whether state changes are exclusively through intended RPCs/triggers and whether direct API mutation is denied.

### Driver offers
- SELECT is limited to the offer's driver or the customer who owns the related booking.
- INSERT policy checks only driver_id = auth.uid().
- The inspected INSERT policy does not itself require approved verification, active service city, driver availability, or a pending/unassigned booking.
- customer_accept_driver_offer enforces several of these conditions at acceptance time. That does not necessarily prevent an ineligible driver from inserting offers directly and creating unwanted offer rows or notifications if other triggers/UI react to them.
- Required isolated tests: pending/unapproved/suspended driver; unavailable driver; wrong city; inactive city; already assigned/cancelled booking; offer spam/duplicates; malformed fare. Confirm database constraints and triggers also enforce intended rules.

### Driver locations
- SELECT allows the driver identified by driver_id or the customer on the matching accepted/arrived/in_progress booking.
- INSERT checks only driver_id = auth.uid().
- UPDATE USING and WITH CHECK check only driver_id = auth.uid().
- DELETE checks only driver_id = auth.uid().
- The inspected INSERT/UPDATE policies do not themselves bind booking_id to an active booking assigned to that driver. A driver may be able to create or reassign location rows for arbitrary booking IDs while retaining their own driver_id, depending on constraints/triggers.
- This is a high-priority privacy/abuse test. In isolation, test wrong booking IDs, unassigned bookings, completed/cancelled bookings, another driver's booking, and changing booking_id on UPDATE. Verify a nonparticipant cannot read coordinates and old coordinates stop being available when the trip ends.

### Trip messages
- INSERT requires sender_id = auth.uid() and a related booking where the actor is customer or assigned driver, driver_id is non-null, and status is accepted/arrived/in_progress.
- SELECT allows booking participants, with no explicit trip-status filter in the inspected policy.
- Test whether participants can still read old messages after completion/cancellation and confirm that product retention rules intentionally allow it. Confirm unrelated users cannot read or send.

### Trip updates
- SELECT is limited to booking participants.
- No INSERT/UPDATE/DELETE policy appeared in the inspected result. Verify that clients cannot forge trip updates and that intended trusted functions/triggers are the only writers.

### Vehicles
- SELECT is limited to the driver's own vehicles.
- INSERT and UPDATE policies check driver_id = auth.uid().
- These policies do not themselves bind a vehicle to a booking or prevent a driver from editing plate/make/model after the vehicle has been used for verification. Verify document review, approval, vehicle edit, and passenger display lifecycle.

### Reviews and safety reports
- Reviews SELECT permits reviewee, reviewer, or admin.
- Safety report SELECT permits reporter or admin.
- Writes are handled through the reviewed SECURITY DEFINER functions; test direct API writes are denied unless explicitly intended.

## 3. Vehicle identity finding — high priority

Observed schema:
- bookings has driver_id and vehicle_type but no vehicle_id column in the inspected column list.
- vehicles has id, driver_id, vehicle_type, make, model, plate_number, created_at.
- customer_get_assigned_driver_details selects the assigned driver's most recently created vehicle (ORDER BY created_at DESC LIMIT 1) rather than a vehicle identifier stored on that booking.

Risk:
- If a driver has more than one registered vehicle, the newest vehicle may not be the exact vehicle that was verified, offered, or intended for this trip.
- A newly added or edited vehicle may change what the passenger sees for an already assigned booking.
- The current schema/function evidence does not demonstrate a booking-bound, immutable vehicle selection.

Required resolution before pilot:
1. Decide the approved product rule for single-vehicle versus multi-vehicle drivers.
2. Ensure the exact approved vehicle is explicitly selected for each booking (or enforce one active approved vehicle per driver).
3. Bind the passenger-facing details response to that exact selected vehicle.
4. Revalidate vehicle identity and approval at offer acceptance/assignment.
5. Define what happens if a vehicle changes after assignment: block silent substitution; require re-verification and passenger acknowledgement/cancellation flow.
6. Add isolated tests for two vehicles, changed plate, unapproved vehicle, and vehicle change after booking acceptance.

Do not implement schema changes until a complete backup and restore test are achieved and the change is designed with compatibility/rollback.

## 4. Prioritized isolated test order

1. P0 — Vehicle identity: AUTH-027/AUTH-028 and multi-vehicle fixture.
2. P0 — Location privacy: AUTH-017/AUTH-018/AUTH-019 and wrong-booking location insert/update attempts.
3. P0 — Offer eligibility: AUTH-008 to AUTH-012 and direct driver_offers INSERT bypass attempts.
4. P0 — Cross-account ownership: AUTH-003 to AUTH-006.
5. P1 — Messaging and trip updates: AUTH-015/AUTH-016/AUTH-020 to AUTH-022 and direct writes.
6. P1 — Admin-only operations: AUTH-007/AUTH-013/AUTH-014/AUTH-029.
7. P1 — Reviews and safety reporting: AUTH-023 to AUTH-025.
8. P1 — Sensitive deletion and malformed inputs: AUTH-026/AUTH-030.

## 5. Status

- Review method: read-only SQL metadata and function-definition inspection.
- Function mapping: documented above.
- RLS policy review: selected tables only; not a complete schema-wide RLS audit.
- Behavioral tests: NOT RUN.
- Production changes: NONE.
- Backup/export/restore: still incomplete.
- Launch status: blocked pending backup/restore, isolated authorization tests, findings remediation, and broader operational readiness review.

No paid resources or new Supabase project/branch were created. No production records or settings were changed.
