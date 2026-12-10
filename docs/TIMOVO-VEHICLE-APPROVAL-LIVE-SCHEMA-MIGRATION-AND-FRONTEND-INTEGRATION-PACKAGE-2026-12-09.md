# TIMOVO — Vehicle Approval Implementation Package: Live Schema, Migration Plan and Frontend Integration

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project inspected:** `xgtqeoeuxlvqwyqyolki`  
**Status:** Preparation package only — no SQL migration or frontend code has been applied.

## 1. Executive decision

The passenger vehicle-approval feature cannot be implemented by adding a confirmation button alone. The live workflow currently has no vehicle selection in a driver offer, no booking-to-vehicle link, no vehicle colour/photo/review state, and no passenger approval record.

The critical integration point is **driver offer submission and acceptance**:
1. Driver selects one eligible vehicle while quoting the fare.
2. Backend validates that the vehicle belongs to that driver and is approved/active.
3. The offer stores the selected vehicle.
4. Passenger accepts the offer; the same transaction binds that exact vehicle to the booking and creates a pending approval cycle.
5. Passenger approves or rejects the exact vehicle.
6. Driver can mark arrival, but trip start is blocked server-side until approval is current and valid.

A vehicle cannot be selected after assignment by simply reading the driver's newest vehicle row. That would not prove which vehicle the passenger accepted.

## 2. Verified live schema and current callers

Read-only inspection confirmed:

### `vehicles`
Current columns:
- `id uuid primary key`
- `driver_id uuid not null`
- `vehicle_type text not null`
- `make text`
- `model text`
- `plate_number text`
- `created_at timestamptz not null`

Current vehicle type constraint: `car`, `motorcycle`, `van`, `truck`. Plate number is unique. `driver_id` references `drivers(id)`.

There is currently no colour, exterior photo, vehicle verification status, or active flag.

### `driver_offers`
Current columns:
- `id uuid`
- `booking_id uuid`
- `driver_id uuid`
- `offered_fare numeric`
- `status text`
- `created_at timestamptz`

There is currently no `vehicle_id`.

### `bookings`
Current columns include `customer_id`, `driver_id`, `status`, `vehicle_type`, `agreed_fare`, and trip timestamps. There is currently no `vehicle_id`.

Current booking status check permits: `pending`, `accepted`, `arrived`, `in_progress`, `completed`, `cancelled`.

### Existing database security and workflow
- RLS is enabled for `bookings` and `vehicles`.
- Authenticated drivers can insert, read and update their own vehicle rows.
- Authenticated customers can create only their own pending, unassigned bookings.
- The `validate_driver_offer()` trigger validates driver identity, fare, availability, service area and booking state, but does not validate a vehicle.
- `customer_accept_driver_offer(uuid)` locks the booking, driver and offer; assigns driver and agreed fare; closes pending offers; and makes the driver unavailable. It does not bind a vehicle.
- `customer_get_assigned_driver_details(uuid)` currently selects the driver's latest vehicle by `created_at DESC LIMIT 1`.
- `driver_update_trip_status(uuid,text)` locks the booking and enforces accepted → arrived → in_progress → completed, but does not require passenger vehicle approval.
- `protect_booking_records()` blocks direct authenticated booking changes unless the trusted transaction-local setting `timovo.accept_offer` is enabled. Any new booking mutation path must preserve this protection.

## 3. Required migration design

The final migration should be generated only after the backup/restore and isolated-environment gates pass. The following is the proposed additive schema contract, not executable SQL.

### A. Vehicle identity and eligibility
Add to `vehicles`:
- `colour text` (required for new vehicle submissions);
- `photo_path text` or a storage object identifier (not an arbitrary public URL);
- `verification_status text` constrained to `pending`, `approved`, `rejected`;
- `is_active boolean not null default true`;
- review metadata: reviewer ID, review timestamp and a bounded review note where appropriate.

Existing vehicle records must not be silently treated as approved. Existing records should remain pending until reviewed. Vehicle owner edits to identity fields should return the vehicle to pending review or create a new immutable vehicle identity version; they must not mutate the identity of a vehicle already approved for an active booking.

A dedicated vehicle exterior-photo bucket and policy must be designed separately. Do not store or serve driver identity documents as vehicle photos. Avoid public access to private documents. Passenger photo access should be mediated through a safe RPC or short-lived signed URL after assignment.

### B. Vehicle selection on offers
Add nullable `vehicle_id uuid` to `driver_offers` during compatibility rollout. New offers must select one of the submitting driver's approved, active vehicles, and the vehicle type must be compatible with the booking's requested vehicle type/service.

The offer validation trigger must lock and validate the chosen vehicle consistently with the existing booking-then-driver lock order. It must reject a vehicle belonging to another driver, a pending/rejected/inactive vehicle, or a vehicle no longer eligible.

Before enforcement becomes mandatory, the frontend must be updated to submit `vehicle_id`. Existing historical offers may remain null; do not fabricate a vehicle selection for old offers.

### C. Booking-bound vehicle
Add nullable `vehicle_id uuid` to `bookings` and a composite relationship ensuring `(driver_id, vehicle_id)` refers to the same driver's vehicle. Pending bookings remain valid with no driver and no vehicle.

The offer-acceptance RPC must copy the exact `driver_offers.vehicle_id` into the booking in the same locked transaction that assigns the driver and fare. No "latest vehicle" fallback is allowed.

### D. Approval history
Create a dedicated `booking_vehicle_approval_events` history table with:
- booking ID;
- vehicle ID and driver ID;
- passenger ID;
- decision (`pending`, `approved`, `rejected`, `superseded`, `expired`);
- decision reason code and optional bounded note;
- immutable vehicle identity snapshot (type, make, model, colour, plate, photo version/path);
- created and decision timestamps.

A new vehicle assignment creates a new pending cycle and supersedes the previous current cycle without deleting history. An approval applies only to that exact booking + driver + vehicle + identity snapshot. Rejection blocks trip start.

Authenticated clients should not directly insert/update/delete approval history. Use narrowly authorized RPCs; passenger reads must be restricted to their own booking and assigned driver reads to their own assigned booking. Admin access must use an explicit admin membership check.

### E. Server-side trip-start gate
Enforce the gate in the database transaction that changes a booking to `in_progress`, not just in JavaScript:
- booking must have driver and vehicle IDs;
- vehicle must still belong to that driver;
- vehicle must still be approved and active;
- latest/current approval event must be approved for the exact booking, driver, vehicle and identity snapshot;
- approval must belong to the booking's customer;
- no later replacement/rejection/superseding event may exist.

The existing `driver_update_trip_status` RPC must retain its authenticated assigned-driver check, row lock and lifecycle order. The gate should also be enforced at the table boundary (or by a trigger called by every permitted status path) so a legacy RPC or future code path cannot bypass it.

### F. Administrative review
Add a guarded admin-only vehicle review RPC using `admin_users` membership checks, separate from driver document review. It must record reviewer, decision, timestamp and reason. Drivers must never be able to approve their own vehicle.

## 4. Frontend integration map

The current `index.html` callers that must change:

| Existing caller | Required change |
|---|---|
| Driver vehicle registration form | Add colour and vehicle exterior photo; display review state; prevent unapproved vehicles from being offered |
| Vehicle registration insert | Store colour and photo object path; new rows remain pending |
| Driver open-bookings offer card | Load driver's approved active vehicles; require one selection before sending fare |
| `driver_offers` insert | Include selected `vehicle_id` |
| Passenger offer list | Display selected vehicle identity/photo alongside fare before accepting |
| Offer acceptance RPC call | Keep existing RPC signature if possible; RPC copies offer's vehicle into booking and creates pending approval |
| Booking history query | Include booking vehicle/approval state or use safe passenger RPC |
| `renderAssignedDriverIdentity` | Display exact booking-bound vehicle, not latest driver's vehicle; add approve/reject/report actions |
| Driver active trip card | Show passenger approval state; arrival can proceed; start button only appears after confirmed approval |
| `driver_update_trip_status` call | Backend remains authoritative; frontend handles explicit approval-required errors and refreshes state |

The current driver offer insert contains only `booking_id`, `driver_id`, and `offered_fare`. The current vehicle form contains type, make, model and plate only. The current passenger offer card displays only the fare/status. These are required integration changes, not optional polish.

## 5. Rollout phases

### Phase 0 — preparation (current)
- Read-only schema/function/policy/caller review.
- Draft schema and UI contract.
- No live changes.

### Phase 1 — additive schema in isolated restored database
- Add vehicle review/identity fields, offer vehicle ID, booking vehicle ID and approval history.
- Add indexes, constraints and RLS.
- Preserve all old rows and pending booking insert behavior.
- Test migration rollback and restore.

### Phase 2 — secure RPCs in isolated environment
- Update offer validation.
- Update offer acceptance to bind selected vehicle and create pending approval.
- Add passenger approval/rejection RPCs.
- Update assigned-driver-details RPC to return the booking-bound vehicle.
- Enforce trip-start gate server-side and at table boundary.
- Add admin vehicle review RPC.

### Phase 3 — frontend on feature branch
- Vehicle colour/photo registration and review status.
- Vehicle selector in driver fare offer.
- Passenger sees vehicle before accepting the fare/assignment.
- Passenger approval/rejection panel.
- Driver sees approval gate and server-derived state.
- Refresh/realtime fallback and clear network error handling.

### Phase 4 — regression and security testing
Run the 24 vehicle-approval acceptance tests plus:
- existing booking creation and cancellation;
- offer submission, offer acceptance, concurrent offer acceptance;
- driver availability reservation;
- assigned driver details and phone disclosure;
- trip lifecycle and cancellation;
- payment checkout and Paystack webhook;
- driver location, chat, safety reports and notifications;
- RLS with separate passenger, driver, unrelated user, admin and anon identities;
- old frontend / stale RPC bypass tests.

### Phase 5 — release review
Only after backup, restore, migration, RLS, concurrency, frontend and payment regressions pass should a separate production release proposal be prepared. No production deployment or migration is authorized by this document.

## 6. Open design decisions before SQL is finalized

1. **Vehicle photo privacy:** private bucket with short-lived signed URLs is the recommended default. Confirm exact retention and passenger visibility period.
2. **Vehicle review evidence:** determine which registration/insurance checks make a vehicle eligible and how expired documents disable it.
3. **Vehicle edits:** decide whether identity edits create a new vehicle version or reset approval and block active offers.
4. **Offer acceptance UX:** passenger should see fare and exact vehicle together before accepting; the subsequent vehicle approval is an explicit consent step before trip start. Consider whether to require approval immediately after assignment or at pickup, but trip start must remain blocked.
5. **Non-car services:** motorcycle, van and truck fields/photos must be adapted to the service type; do not force car-only data.
6. **Admin workflow:** confirm who can review vehicles and how reviewer accountability is maintained.

## 7. Stop conditions

Do not promote this package into `supabase/migrations/` or apply it to any hosted database until:
- a complete database + Auth + Storage backup is proven restorable;
- a disposable restored test database exists;
- all 39 existing hosted migration sources and order are reconciled;
- exact migration execution role is confirmed;
- frontend and RPC changes are prepared together;
- rollback and full acceptance tests pass.

## 8. Change record

This package was prepared from read-only inspection of the live schema, policies, triggers, RPC definitions and feature-branch `index.html`. No SQL migration, DDL, RLS policy, vehicle record, storage bucket, frontend file, deployment, key or secret was changed.
