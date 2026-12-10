# TIMOVO — Integrated Booking-Bound Vehicle Assignment, Passenger Approval and Trip-Start Migration Proposal

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Target branch:** `feature/timovo-live-trip-map`  
**Supabase project reviewed:** `xgtqeoeuxlvqwyqyolki`  
**Status:** Design proposal only — NOT executable against production  
**Change boundary:** No database migration, source change, deployment, or production configuration change is included in this document.

## 1. Purpose

Implement one coherent, server-enforced safety lifecycle so that:
- a booking is bound to one exact vehicle;
- the vehicle belongs to the assigned driver and is eligible for service;
- the passenger sees the identity of that exact vehicle;
- the passenger explicitly accepts or rejects it;
- the driver cannot start the trip until the passenger has accepted the currently assigned vehicle;
- any vehicle reassignment invalidates the prior approval;
- the system preserves an auditable history of assignment and passenger decision events.

This proposal combines the findings in:
- `TIMOVO-BOOKING-BOUND-VEHICLE-IDENTITY-AND-PASSENGER-CONFIRMATION-REVIEW-2026-12-09.md`
- `TIMOVO-PASSENGER-VEHICLE-APPROVAL-GATE-FRONTEND-BACKEND-REVIEW-2026-12-09.md`
- `TIMOVO-PASSENGER-VEHICLE-APPROVAL-AND-TRIP-START-ENFORCEMENT-REVIEW-2026-12-09.md`

## 2. Verified current-state constraints

The live schema inspected on 2026-12-09 has:
- `bookings.driver_id → drivers.id`;
- `vehicles.driver_id → drivers.id`;
- no `bookings.vehicle_id` column or booking-to-vehicle foreign key;
- vehicle columns `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`;
- no vehicle colour, photo, inspection status, or vehicle approval status columns in the inspected `vehicles` table;
- passenger identity RPC selects the latest vehicle for the assigned driver;
- `driver_update_trip_status` permits `arrived → in_progress` without passenger vehicle confirmation.

The inspected project currently has zero driver and vehicle rows. There is no production fleet flow available for an end-to-end live validation.

## 3. Target data model

Final names and exact data types must be reconciled against the complete current migration history before writing executable SQL. The following is a logical schema contract, not a ready-to-run migration.

### A. Vehicle eligibility

Extend the vehicle record with:
- `colour` — required before a vehicle can be assigned;
- `photo_storage_path` — controlled Storage reference, not a public raw URL;
- `approval_status` — proposed values: pending, approved, rejected, suspended;
- `inspection_status` — proposed values: pending, passed, failed, expired;
- `inspection_valid_until` — nullable timestamp/date, required according to vehicle class and applicable law;
- `is_active` — operational eligibility switch;
- `updated_at`.

Keep inspection evidence and identity documents in a private bucket with owner/admin policies; do not put document bytes in the database. Apply file MIME/size restrictions and server-side checks.

A vehicle is eligible only when its approval and inspection state, active status, plate and identity fields satisfy the approved policy. Driver approval alone does not approve a vehicle.

### B. Booking-bound vehicle

Add `bookings.vehicle_id` as a nullable UUID foreign key to `vehicles.id` during transition.

Enforce the relationship between booking driver and vehicle owner. Preferred robust approach:
- create a unique key on `vehicles(id, driver_id)`;
- add a composite foreign key from `bookings(vehicle_id, driver_id)` to `vehicles(id, driver_id)`;
- ensure nullability semantics allow unassigned bookings before dispatch;
- use controlled RPCs to set or change both fields together.

This prevents a vehicle owned by a different driver being attached to a booking, even if a caller tampers with a request.

### C. Assignment version

Add `vehicle_assignment_version` as a monotonically increasing integer, defaulting to zero for unassigned bookings. Increment it whenever the vehicle assignment changes. Do not let clients set this value directly.

### D. Append-only passenger decision history

Create a dedicated `booking_vehicle_confirmations` history table with logical fields:
- `id` UUID primary key;
- `booking_id` UUID FK;
- `vehicle_id` UUID FK;
- `assignment_version` integer;
- `passenger_id` UUID FK to authenticated profile/user identity;
- `decision` constrained to accepted or rejected;
- `decision_at` timestamptz;
- optional structured rejection reason;
- created timestamp.

The application must not update an old decision to rewrite history. New decisions are new rows. Use a separate administrative audit/event table or append-only event model for reassignment and overrides.

A confirmation is valid only if it matches the booking's current vehicle ID and current assignment version, belongs to the booking's customer, and has decision accepted.

## 4. Required RPC contract

All functions must use explicit schema-qualified object references, a safe `search_path`, least-privilege execution grants, and caller identity checks. No service-role key or secret may reach the browser.

### A. Assign a vehicle

Proposed RPC: `dispatch_assign_booking_vehicle(p_booking_id, p_vehicle_id)`

Requirements:
1. Authenticate and authorize the dispatch/admin actor according to the actual admin/dispatch role model.
2. Lock the booking row.
3. Verify booking is still eligible for assignment and the driver is assigned.
4. Verify vehicle belongs to that exact driver.
5. Verify vehicle is active, approved and inspection-valid.
6. Verify vehicle type is compatible with the booking service.
7. Set vehicle ID and increment assignment version atomically.
8. Append an assignment event with actor, old/new vehicle, reason and timestamp.
9. Invalidate any previous approval by virtue of the new assignment version.
10. Return only safe passenger-display fields and the new assignment version.

Do not grant this RPC to arbitrary authenticated users. If there is no existing dispatch role, first design and authorize one rather than inventing a permissive shortcut.

### B. Passenger reads assigned vehicle

Proposed RPC: `customer_get_assigned_vehicle_details(p_booking_id)`

Requirements:
- require authenticated customer ownership;
- only return data for the current booking vehicle assignment;
- require assigned driver and vehicle relationship integrity;
- return the minimum useful identity: driver name, vehicle type, make/model, colour, plate, approved state, and authorized photo retrieval reference;
- never return private inspection documents, unrestricted storage paths, or unrelated driver records.

The current `customer_get_assigned_driver_details` may be evolved or replaced after checking all frontend callers and compatibility requirements. Avoid two competing identity APIs.

### C. Passenger accepts/rejects exact vehicle

Proposed RPC: `customer_decide_booking_vehicle(p_booking_id, p_assignment_version, p_decision, p_reason)`

Requirements:
- require `auth.uid() = bookings.customer_id`;
- lock the booking row;
- require a current assigned driver and vehicle;
- require supplied assignment version equals current booking version;
- require vehicle still eligible;
- allow only accepted/rejected decisions;
- append a decision row with server-generated passenger ID and timestamp;
- make retries idempotent for the same decision/request; do not allow a replay to approve a newer vehicle assignment;
- rejection must leave the trip unable to start and raise a visible support/dispatch workflow.

Never accept a caller-provided passenger ID or timestamp as authoritative.

### D. Driver trip status transition

Revise `driver_update_trip_status(p_booking_id, p_next_status)`.

Keep existing:
- authenticated driver check;
- booking row lock;
- assigned-driver ownership check;
- strict state transition order.

Add before `arrived → in_progress`:
- booking has a non-null vehicle ID;
- assigned vehicle still belongs to assigned driver;
- vehicle remains active, approved and inspection-valid;
- current assignment version has an accepted confirmation by the booking's customer;
- confirmation has not been invalidated or superseded;
- no unresolved vehicle rejection or safety hold exists.

If any check fails, reject the transition with a clear safe error. This backend check is mandatory even if the UI hides the Start button.

### E. Vehicle reassignment

Any vehicle reassignment must:
- lock the booking;
- authorize the actor;
- increment assignment version;
- append an audit event with reason;
- invalidate the prior approval;
- return the booking to a passenger-confirmation-pending state or equivalent flag;
- prevent trip start until passenger accepts the new vehicle.

Do not silently replace the vehicle after the passenger has approved it.

## 5. State machine

Proposed conceptual states (map carefully to current `bookings.status`; avoid introducing incompatible status values without a migration plan):

| Current condition | Action | Required result |
|---|---|---|
| Pending, no driver | Driver offer accepted | Driver assigned; vehicle must be assigned |
| Driver and vehicle assigned | Passenger shown vehicle | Await decision |
| Awaiting passenger decision | Passenger accepts | Approval recorded for exact assignment version |
| Awaiting passenger decision | Passenger rejects | Start blocked; support/reassignment path |
| Accepted vehicle, driver arrives | Driver marks arrived | Arrival recorded |
| Arrived + valid passenger approval | Driver starts | Trip moves to in_progress |
| Arrived + no/stale/rejected approval | Driver starts | Rejected by backend |
| Approved vehicle changes | Reassignment | Old approval invalidated; new confirmation required |
| In progress | Driver completes | Existing completion rules apply |

Do not overload the existing booking status with multiple orthogonal concerns if a dedicated confirmation state or derived status can represent the approval lifecycle more safely.

## 6. RLS and grants

Before enabling the new tables and RPCs:
- enable RLS on confirmation and assignment audit tables;
- deny direct client INSERT/UPDATE/DELETE on append-only decision history;
- expose passenger's own booking confirmation history only to that booking's customer;
- expose only necessary booking events to the assigned driver;
- restrict administrative history to the actual admin/dispatch allow-list;
- revoke default broad grants where applicable and grant only required SELECT/EXECUTE;
- check function ownership, SECURITY DEFINER behavior, safe search path, and execute grants;
- do not grant `anon` or `PUBLIC` access to assignment/confirmation writes;
- do not weaken existing booking/customer/driver ownership policies.

## 7. Frontend contract

Passenger UI:
- show assigned vehicle identity before pickup;
- show a clear accept/reject choice;
- show pending status until server confirms the decision;
- after acceptance, show confirmation recorded;
- after rejection, explain that the trip will not start and provide the defined support path;
- if assignment version changes, refresh details and ask for a new decision;
- handle no-data/timeout states without falsely displaying approval.

Driver UI:
- show vehicle assigned to this booking;
- show a clear “Waiting for passenger to confirm vehicle” status;
- disable/hide Start trip until server reports current approval;
- still handle server rejection because UI state can be stale;
- after vehicle change, show that passenger reconfirmation is required.

Admin/dispatch UI:
- select only eligible vehicles belonging to the assigned driver;
- show approval/inspection state and expiry;
- require a reason for substitutions;
- retain assignment history.

## 8. Migration order and rollout plan

This is a gated, staged change. Do not run against production now.

1. **Recovery gate:** obtain a full restorable backup of database, Auth identities and Storage objects; perform a restore test. Existing Free project has no configured development branch.
2. **Environment gate:** create an isolated test project/database without copying live personal data unnecessarily.
3. **Schema inventory:** reconcile all 38 existing migrations and current definitions for vehicle registration, driver verification, assignment RPCs, trip status transitions, RLS, Storage buckets and frontend callers.
4. **Expand migration:** add vehicle eligibility fields, booking vehicle ID, assignment version, confirmation history and audit structures as nullable/backward-compatible additions.
5. **Backfill gate:** no automatic assignment from “latest vehicle” is allowed. Existing bookings must remain unassigned until an authorized, verified assignment is made. Since current driver and vehicle counts are zero, do not fabricate sample production data.
6. **RPC migration:** add assignment, passenger read/decision, reassignment and revised trip-start functions; revoke obsolete or overly broad execute grants only after caller inventory.
7. **RLS/grants migration:** apply least privilege and verify customer/driver/admin separation.
8. **Frontend integration:** implement passenger confirmation and driver waiting states against the new RPC contract.
9. **Test:** run all acceptance and regression cases below in isolation.
10. **Preview gate:** deploy only to a preview environment and verify with synthetic accounts; no production deploy.
11. **Release gate:** obtain explicit approval after backup restore, security review, QA and operational support readiness.

## 9. Acceptance and regression test matrix

| Test | Expected outcome |
|---|---|
| Booking has no vehicle | Trip cannot start |
| Vehicle belongs to another driver | Assignment rejected |
| Vehicle is pending/rejected/suspended | Assignment and start rejected |
| Inspection expired | Assignment and start rejected |
| Required colour/plate/photo missing | Vehicle not eligible for dispatch |
| Passenger has not responded | Start rejected |
| Passenger accepts exact assignment version | Start may proceed after arrival |
| Passenger rejects | Start rejected and support workflow raised |
| Passenger attempts another booking's decision | Denied |
| Driver attempts another driver's status change | Denied |
| Vehicle changed after acceptance | Old confirmation invalidated |
| Replayed confirmation for old version | Denied/no effect on new assignment |
| Concurrent reassignment and start | Row locking yields safe single outcome |
| Vehicle added after assignment | Existing booking remains bound to prior vehicle |
| Driver becomes suspended | Start rejected |
| Notification/outbox delivery fails | Core assignment/decision/state transaction remains durable |
| Customer cannot read another passenger's confirmation | Denied |
| Driver cannot read private vehicle documents | Denied |
| Admin action | Authorized and audited |

## 10. Operational and legal caveats

- Vehicle inspection, insurance, roadworthiness, licensing and passenger disclosure requirements must be reviewed for each Nigerian state and service class before launch.
- A passenger approval prompt is not a substitute for driver identity verification, vehicle inspection or emergency response operations.
- A vehicle photo must be current and genuinely depict the assigned vehicle; establish update and review procedures.
- Define what support does when a passenger rejects a vehicle; do not promise 24/7 response until staffed and tested.
- Keep a retention schedule for assignment and confirmation records consistent with privacy obligations and legitimate safety/dispute needs.

## 11. Explicit non-actions

This proposal has not:
- modified the Supabase database;
- created or altered SQL migrations;
- changed RLS policies or grants;
- changed frontend code;
- changed Storage buckets;
- changed Auth settings;
- deployed to Cloudflare Pages;
- changed the production branch.

## 12. Go/no-go decision

**Current status: NO-GO for production implementation.**

Reasons:
- no verified restorable database/Auth/Storage backup;
- no isolated test environment;
- no end-to-end driver/vehicle test data;
- current passenger vehicle confirmation is not implemented or enforced;
- the current vehicle record lacks colour/photo/inspection lifecycle fields;
- no full regression run has been completed.

The next safe action is a complete migration-history and caller-compatibility inventory, then a test-project implementation only after recovery prerequisites are satisfied.
