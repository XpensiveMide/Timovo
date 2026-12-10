# TIMOVO Vehicle Eligibility Implementation Package and Migration Build Contract

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Pre-implementation package. Design contract only; not executable migration SQL.

## Executive decision

The current TIMOVO database has four authoritative gates that must be changed as one coordinated feature: driver availability, driver fare-offer validation, customer offer acceptance, and driver trip start. Each currently checks some driver/booking conditions but does not consistently enforce an approved, service-compatible vehicle. A frontend-only patch would be bypassable.

This document turns the read-only findings into a build contract for a future isolated migration and frontend update. It deliberately does not provide a production-ready SQL script: table constraints, RLS, trigger execution, lock ordering, migration owner, storage policies, and rollback must first be proven against a restored disposable database.

## Verified current contract

### Current database objects

- `public.drivers`: keyed by Auth user UUID; contains `verification_status`, `is_available`, vehicle arrangement, operating state and city.
- `public.vehicles`: currently `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`. No review status, colour, photo, year, capacity, expiry, or service-eligibility fields.
- `public.bookings`: contains driver assignment and service type, but no `vehicle_id`.
- `public.driver_offers`: contains booking, driver, fare, status and timestamp; no vehicle reference.
- Vehicle RLS currently permits drivers to insert, view and update their own vehicle rows. The current vehicle insert policy does not include a verification workflow because there are no vehicle-review fields yet.
- `driver_set_availability(boolean)` is a SECURITY DEFINER RPC. Going online requires approved driver, an active service city, a permitted arrangement and at least one registered vehicle. It does not require an approved vehicle.
- `validate_driver_offer()` is a SECURITY DEFINER trigger function. It checks caller identity, minimum fare, locks booking and driver, and checks driver approval/availability/operating area, pending booking and active city. It does not check vehicle eligibility.
- `customer_accept_driver_offer(uuid)` locks booking, driver and offer, rechecks driver approval/availability/area and active city, assigns driver/fare, and closes competing offers. It does not select or bind a vehicle.
- `driver_update_trip_status(uuid,text)` locks the booking and enforces accepted → arrived → in_progress → completed. It does not enforce passenger approval of a booking-bound vehicle at trip start.

## Product invariants (must remain true)

1. Driver approval and vehicle approval are separate decisions.
2. A driver may own or access multiple vehicles; each vehicle has its own review state and permitted services.
3. A submitted vehicle is never considered approved by default.
4. Going offline must remain possible even if the driver's vehicle eligibility has been revoked.
5. No new fare offer or assignment may proceed without at least one currently approved vehicle compatible with the booking service.
6. Offer acceptance must bind one exact eligible vehicle to the booking atomically with driver assignment.
7. A passenger approval is tied to the exact booking + driver + vehicle identity/version. Changing vehicle or material identity fields invalidates the previous approval and requires a new one.
8. Trip start is rejected server-side until the passenger has approved the current assigned vehicle.
9. Suspending/expiring a vehicle blocks new work. It must not silently erase or reassign an already active trip; active-trip handling follows a documented safety/operations workflow.
10. Historical bookings remain readable. Do not fabricate vehicle assignments or passenger approvals for past trips.

## Target data model

The final physical design should be confirmed in the restored development database. The following is the minimum logical model, not a claim that these objects exist.

### A. Vehicle record

Extend `public.vehicles` with reviewed identity and eligibility fields, at minimum:

- `model_year` (nullable only where not meaningful);
- `exterior_colour`;
- `capacity` where applicable;
- `review_status` constrained to `draft`, `pending_review`, `approved`, `rejected`, `suspended`, `expired`, `retired`;
- `submitted_at`, `reviewed_at`, `reviewed_by`, `review_note`;
- document/inspection expiry information or normalized compliance-document records;
- explicit service eligibility (normalized relation preferred over a free-form text array);
- version/revision marker for material identity changes.

Drivers may edit draft/rejected details and submit a revision. Drivers must never write review status, reviewer identity, review timestamp or admin-only decisions.

### B. Vehicle review history

Create append-only `vehicle_review_events` (exact name subject to schema naming review) with:
- vehicle ID;
- previous and new status;
- actor user ID and actor role;
- decision/reason;
- event timestamp;
- relevant vehicle revision/version.

Only guarded admin workflows write decisions. Do not let drivers update or delete audit history. Define a retention/legal policy before allowing deletion of vehicles with active/historical trips.

### C. Vehicle-to-service eligibility

Use a normalized `vehicle_service_eligibility` relation or equivalent controlled mapping. The eligibility check must compare the booking's `service_type` with the specific vehicle's approved categories. Avoid treating any registered vehicle as compatible with every service.

The initial service compatibility matrix must be product-approved and operationally realistic. Examples to assess—not automatic approvals:
- motorcycle: motorcycle-compatible passenger/courier services only, subject to local rules;
- car: approved passenger/courier categories and capacity limits;
- van/truck: approved cargo/logistics categories and load/capacity restrictions;
- executive: only vehicles that meet a separately defined quality/condition standard.

Do not enable vehicle/service combinations merely because a type label matches.

### D. Booking-bound vehicle assignment

Add nullable `bookings.vehicle_id` with a foreign key to `vehicles`. Existing bookings remain NULL. At acceptance, assign the exact vehicle in the same transaction as the driver and fare.

Also create an immutable assignment history (logical fields):
- booking ID, driver ID, vehicle ID;
- vehicle identity snapshot/revision;
- actor/source (driver, dispatch, system);
- assignment and supersession timestamps;
- reason for replacement;
- assignment status.

A replacement creates a new history row; it must not rewrite the earlier assignment record.

### E. Passenger vehicle approval

Create booking-specific approval history with:
- booking, driver and vehicle IDs;
- vehicle revision/snapshot;
- passenger user ID;
- decision: pending, approved, rejected, superseded, expired;
- timestamp and optional reason;
- immutable event history.

There must be at most one current approval cycle for the active booking assignment. A new vehicle assignment creates a new pending cycle and supersedes the old one.

## Database implementation units

Build these as a coordinated feature. Do not release a partial migration that only adds the columns but leaves the old RPC paths open.

### Unit 1 — schema and protected review workflow

- Add vehicle review/identity/expiry/service eligibility data.
- Add review event history.
- Add safe indexes, foreign keys and check constraints.
- Restrict driver writes to permitted editable fields.
- Add admin-only review RPCs with explicit admin membership checks and audit writes.
- Prevent a driver from approving their own vehicle or modifying reviewer metadata.
- Define behavior for identity changes: material changes require a new revision and return the vehicle to pending review.

### Unit 2 — authoritative eligibility helper

Create a narrowly scoped internal database helper that determines whether a given driver has an approved, current vehicle eligible for a given service and operating context.

Requirements:
- fixed empty search path and schema-qualified object references;
- never trust caller-supplied driver identity without matching `auth.uid()` at public RPC boundaries;
- handle document expiry and vehicle status;
- return only the minimum internal decision needed;
- not be directly executable by anon/authenticated unless a specific safe public wrapper requires it;
- be reviewed for SECURITY DEFINER privilege and ownership.

### Unit 3 — availability RPC

For `p_available = true`, require:
- approved driver;
- active operating city;
- valid arrangement;
- at least one approved, non-expired, non-suspended vehicle eligible for a supported service.

For `p_available = false`, allow the driver to go offline without requiring an eligible vehicle. If the last eligible vehicle is suspended/expired, the workflow should force offline safely and notify the driver.

### Unit 4 — fare-offer trigger

Extend `validate_driver_offer()` to reject offers unless the driver has an approved vehicle compatible with `NEW.booking_id`'s booking service.

The check must execute for direct API inserts as well as frontend calls. Keep the current caller identity, fare floor, booking-state, service-area and active-city checks.

### Unit 5 — offer acceptance and vehicle binding

Extend `customer_accept_driver_offer()` so it:
- verifies the customer owns the pending booking;
- verifies the selected offer is still pending;
- revalidates the driver and operating area;
- selects and locks a currently eligible vehicle;
- binds `bookings.vehicle_id` with the assigned driver and agreed fare in the same transaction;
- creates assignment history and a pending passenger approval cycle;
- closes competing offers exactly as the current workflow does;
- fails atomically if eligibility changes or no compatible vehicle remains.

Do not pick the most recently created vehicle as a proxy for approval. If several vehicles qualify, use an explicit deterministic selection/driver choice policy and show the selected vehicle to the passenger.

### Unit 6 — trip-start and passenger approval

- Add passenger-only approve/reject RPCs scoped to the booking owner.
- Require current assignment and vehicle revision to match the approval request.
- Make repeated identical approval requests idempotent.
- Require current approval to be approved before `driver_update_trip_status(...,'in_progress')`.
- Recheck that the assigned vehicle remains eligible at trip start.
- Preserve the current driver ownership and lifecycle checks.
- If a vehicle is replaced after approval, supersede the previous approval and require a new passenger decision.

### Unit 7 — suspension, expiry and reassignment

- A vehicle suspension/expiry immediately blocks new offers and acceptances using that vehicle.
- If the driver has no other eligible vehicle, force the driver offline.
- Do not silently mutate active trips; route them to a defined operations/safety process.
- A replacement vehicle is bound through a controlled transaction and requires fresh passenger approval.
- Maintain complete audit history.

## Locking and transaction order

The exact lock strategy must be reviewed with the actual migration source and tested under concurrent sessions. Establish one documented order for all code paths touching these records, for example:

1. booking row (when a booking is involved);
2. driver row;
3. vehicle row(s), in stable ID order;
4. active assignment/approval row(s).

Admin vehicle suspension and expiry operations must not create a lock-order inversion with offer creation/acceptance. The implementation may need to rework existing lock sequences to achieve one consistent order. Test deadlocks, stale offers, two simultaneous acceptances, vehicle suspension racing with acceptance, and vehicle replacement racing with trip start.

Do not claim that a transaction is race-safe merely because it uses `FOR UPDATE`; all competing paths must lock in a compatible order and check state after obtaining locks.

## Frontend integration units

The feature branch frontend must be updated only after the database contract is implemented in an isolated environment.

1. **Vehicle form:** add year, colour, capacity, requested services, ownership evidence and exterior photo upload. Show clear privacy guidance.
2. **Vehicle list:** display each vehicle's review state, allowed services, expiry and reviewer feedback. Never label pending as verified.
3. **Driver availability:** show exact blocking reason. UI readiness is informational; RPC remains authoritative.
4. **Open booking cards:** show which registered vehicle will be used or let driver choose from eligible approved vehicles if product decides. Never imply vehicle selection until the server confirms it.
5. **Passenger assigned card:** display the exact booking-bound vehicle, colour, plate and approved exterior image; show pending/approved/rejected state.
6. **Driver trip controls:** allow arrival under existing policy, but make trip-start button reflect server approval state. RPC must still block bypass.
7. **Realtime and refresh:** treat server as source of truth. If network result is unknown, do not show approval as complete or permit trip start.
8. **Admin review UI:** separate driver verification from vehicle review and provide auditable decisions.

## Migration package file plan

The isolated implementation should be split into reviewed, ordered migration files only after the target database is restored and reconciled. Suggested logical sequence:

1. `*_vehicle_review_schema_and_audit.sql`
2. `*_vehicle_service_eligibility_and_admin_review_rpcs.sql`
3. `*_vehicle_eligibility_helper_and_availability_gate.sql`
4. `*_vehicle_eligibility_offer_validation_gate.sql`
5. `*_booking_vehicle_assignment_and_offer_acceptance.sql`
6. `*_passenger_vehicle_approval_and_trip_start_gate.sql`
7. `*_vehicle_expiry_suspension_and_reassignment_rules.sql`
8. `*_vehicle_eligibility_grants_rls_and_verification.sql`

These are planned logical files, not created migrations. Do not put untested SQL into `supabase/migrations/` or run it against the live project.

## Required test gates

Run with separate passenger, driver, admin and unauthenticated identities in a disposable restored environment.

### Eligibility
- approved driver, no vehicle → online denied;
- only pending/rejected/suspended/expired/retired vehicle → online denied;
- one approved compatible vehicle → online allowed when all other requirements pass;
- approved vehicle incompatible with booking service → offer denied;
- driver with one approved and one pending vehicle → only approved vehicle eligible;
- no eligible vehicle, go offline → succeeds.

### Authorization and tampering
- driver tries to set own vehicle approved → denied;
- driver changes reviewer fields → denied;
- passenger reads private registration/insurance/ownership evidence → denied;
- passenger A reads/approves passenger B's booking → denied;
- wrong driver inserts offer or starts trip → denied;
- anon calls approval/review RPC → denied;
- direct table insert bypassing frontend → database rules still apply.

### Assignment and consent
- acceptance binds exact approved vehicle and driver atomically;
- no vehicle remains eligible at acceptance → transaction fails, booking remains pending;
- passenger approval binds booking + driver + vehicle revision;
- vehicle replacement supersedes approval;
- trip start before passenger approval → denied;
- trip start after approval but vehicle suspended/expired → denied;
- legacy frontend calls old trip-start RPC → still denied without approval;
- historical bookings remain readable with NULL vehicle and no fabricated approval.

### Concurrency
- two passengers/requests cannot accept conflicting offers for one booking;
- vehicle suspension racing with acceptance cannot produce an invalid assignment;
- vehicle replacement racing with passenger approval cannot approve stale vehicle;
- vehicle replacement racing with trip start cannot let stale approval pass;
- two simultaneous trip-start requests produce one valid transition;
- no unhandled deadlocks under repeated concurrent runs.

### Regression
- driver application and verification still work;
- existing vehicle list and registration remain usable during staged rollout;
- pending booking creation and customer history remain usable;
- fare submission and offer notifications remain correct;
- booking cancellation and competing-offer closure remain correct;
- Paystack checkout/webhook lifecycle remains unchanged;
- location sharing, trip messages, reviews and safety reports remain correct;
- no public/private storage exposure regression.

## Backup, restore and release gates

Do not begin SQL implementation until:
1. full database backup is obtained;
2. Auth user/account recovery is separately covered;
3. Storage object bytes and metadata are separately backed up;
4. restore is proven in a disposable project;
5. the isolated project cost is explicitly approved;
6. the 39 hosted migration sources are reconciled with the restored schema;
7. the actual migration owner and default privileges are verified;
8. rollback SQL and a clean restore path are rehearsed.

The user's current Dropbox recovery folders were previously empty; they are not proof of a complete backup. No paid Supabase branch should be created without explicit cost approval.

## Explicit non-actions

This package is documentation only. It does not:
- add or modify SQL migrations;
- change database schema, RLS, grants, triggers or RPCs;
- change vehicle, driver, booking or passenger data;
- create a Storage bucket or upload evidence;
- modify frontend code;
- deploy preview or production;
- alter secrets, Auth or Paystack settings.

**Release rule:** No live TIMOVO vehicle approval or dispatch behavior should be claimed until the isolated implementation, restore, security, concurrency, frontend and regression gates all pass and the user separately authorizes release.
