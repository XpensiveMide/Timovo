# TIMOVO Vehicle Eligibility Schema, RLS and Migration Dependency Inventory

**Date:** 2026-12-09  
**Project reviewed:** `xgtqeoeuxlvqwyqyolki`  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Method:** Read-only inspection of live catalog definitions and feature-branch source  
**Status:** Findings and migration dependencies only. No SQL, RLS, grants, data or frontend changes.

## Executive summary

A deeper read-only catalog review found two additional design risks that must be resolved before implementing vehicle approval:

1. **Vehicle rows currently have no protective trigger.** RLS limits a driver to their own vehicle row, but the driver's UPDATE policy does not restrict which columns can be changed. A driver can therefore update their own vehicle identity fields, including plate/type/make/model, without a database-level review/version reset mechanism. Once review fields are added, a careless migration could also let the driver set their own approval status or reviewer metadata.
2. **Vehicle plate numbers are globally unique today.** The current `vehicles_plate_number_key` constraint applies across the entire table, not per fleet owner or vehicle operator. This can obstruct legitimate partner/fleet workflows where multiple driver accounts are authorized to use the same physical vehicle, unless product policy deliberately forbids simultaneous duplicate registrations.

The migration must protect vehicle identity and review metadata, define fleet/partner ownership semantics, and preserve existing data and booking behavior.

## Verified current schema

### `public.vehicles`

Current columns:
- `id uuid NOT NULL DEFAULT gen_random_uuid()`
- `driver_id uuid NOT NULL`
- `vehicle_type text NOT NULL`
- `make text NULL`
- `model text NULL`
- `plate_number text NULL`
- `created_at timestamptz NOT NULL DEFAULT now()`

Constraints:
- primary key on `id`;
- foreign key `driver_id → drivers(id)` with ON DELETE CASCADE;
- vehicle type check permits `car`, `motorcycle`, `van`, `truck`;
- unique constraint `vehicles_plate_number_key` on `plate_number` globally.

Indexes:
- primary key;
- `vehicles_driver_created_at_idx(driver_id, created_at DESC)`;
- global unique plate-number index.

No vehicle-specific review status, approval history, expiry, service compatibility, colour, model year, capacity, exterior photo, or immutable identity version exists.

### `public.drivers`

Current relevant fields:
- `id` references `profiles(id)` with ON DELETE CASCADE;
- `verification_status` defaults to pending; allowed values pending/approved/rejected;
- `is_available` defaults false;
- `vehicle_arrangement` allows own_vehicle/partner_vehicle/rented_leased/no_vehicle;
- partner owner name/phone/permission fields;
- rental provider and agreement reference;
- operating state and city.

The existing driver protection triggers protect some driver-level approval and availability fields. They do not provide vehicle-row protection.

### `public.bookings`

- `customer_id` is NOT NULL and references profiles.
- `driver_id` is nullable and references drivers.
- `service_type` is NOT NULL and currently constrained to ride/express/logistics/executive/business.
- `vehicle_type` is a separate nullable text field.
- There is no booking-bound `vehicle_id` and no vehicle approval reference.
- Existing status values are pending/accepted/arrived/in_progress/completed/cancelled.

### `public.driver_offers`

- Contains booking_id, driver_id, offered_fare, status and created_at.
- Unique index prevents duplicate offers by the same driver for the same booking.
- No vehicle ID is bound to the offer.

## Verified RLS and trigger behaviour

### Vehicles

Existing RLS policies:
- INSERT: authenticated driver may insert a row where `driver_id = auth.uid()`.
- SELECT: driver may view own vehicle rows.
- UPDATE: driver may update own vehicle rows where both old/new `driver_id = auth.uid()`.
- No driver DELETE policy was returned.

There are **no triggers currently attached to `vehicles`** in the inspected public schema.

Important distinction: RLS checks row ownership; it does not restrict a user to editing only selected columns. The current UPDATE policy does not compare old and new plate/type/make/model values and there is no vehicle review trigger. The future design must add column-level privilege controls and/or a carefully designed trigger/RPC workflow. RLS alone is not enough to protect review metadata.

### Drivers

The current driver table has:
- `protect_driver_sensitive_fields`: protects identity key, verification status, created_at and availability changes outside the approved availability context/admin path.
- `protect_driver_status`: protects verification-status changes and some availability transitions.

These controls do not imply that vehicle identity or review fields are protected. Keep driver approval independent from vehicle approval.

### Bookings and offers

- Bookings have validation and protection triggers, including `validate_new_booking`, location validation, and `protect_booking_records`.
- Driver offers have `validate_driver_offer` (BEFORE INSERT) and `notify_new_driver_offer` (AFTER INSERT).
- `validate_driver_offer` checks authenticated caller, fare floor, booking/driver row locks, driver approval/availability/area, booking pending state and active city; no approved-vehicle check.
- The customer acceptance RPC locks booking, driver and offer, then assigns driver/fare and closes pending offers; no vehicle binding or vehicle revalidation.
- Trip-start RPC locks the booking and validates assigned driver/status, but no passenger vehicle approval gate.

## Migration risks and decisions required

### 1. Protecting vehicle identity and review fields

Do not simply add `review_status` and leave the current UPDATE policy unchanged. The driver must not be able to:
- set or alter review status;
- set reviewer ID, review timestamp or admin decision;
- modify approval/expiry fields controlled by TIMOVO;
- change a material identity field after approval while retaining approval;
- move a vehicle to another driver's account to evade its history.

Recommended approach for isolated implementation:
- explicitly grant only the intended driver-editable columns, or route edits through a narrow authenticated RPC;
- create a database trigger that detects material identity changes and invalidates/supersedes the current approval/version;
- create a separate admin-only review RPC that updates review status and appends immutable review history;
- ensure trigger bypass is not available to authenticated callers;
- test both PostgREST direct UPDATE and RPC paths using real separate driver/admin identities.

Avoid broad SECURITY DEFINER functions that accept arbitrary column JSON or arbitrary reviewer IDs.

### 2. Global plate uniqueness and fleet ownership

Current global uniqueness means the same plate cannot appear in two vehicle rows, regardless of whether the rows represent the same physical vehicle and authorized drivers.

Before changing this:
- define whether a physical vehicle can be assigned to more than one driver account;
- define whether a fleet owner owns one canonical vehicle record with multiple authorized drivers, or each driver has a separate vehicle-use record;
- decide whether simultaneous online use of the same vehicle is prohibited;
- normalize plate values for case, spaces and punctuation before duplicate matching;
- preserve human review for suspected duplicates; plate duplication is not always fraud.

Preferred architecture to evaluate: separate canonical fleet/vehicle asset ownership from driver authorization/vehicle assignment. A single physical vehicle record can then have controlled authorized-driver relationships, with concurrency rules preventing two drivers from using it for conflicting active trips. This is more accurate than blindly removing the unique constraint or changing it to a per-driver unique index.

Do not drop `vehicles_plate_number_key` in production as a shortcut. Any change needs a data audit, duplicate detection, fleet policy, and tested rollback.

### 3. Vehicle arrangement and evidence

Driver-level `partner_vehicle_permission` and `rental_agreement_reference` are not proof that a specific vehicle is authorized. Evidence and permission should attach to the specific vehicle/fleet relationship, not only to the driver profile. Existing fields may be retained for backward compatibility during a staged migration, but should not silently satisfy the new per-vehicle verification requirement.

### 4. Existing bookings and legacy offers

- Existing bookings have no vehicle ID. Keep historical rows NULL; never infer the vehicle from a driver's latest vehicle.
- Existing driver offers have no vehicle ID. Historical offers should remain readable.
- New accepted offers must select and bind a current eligible vehicle transactionally.
- Pending offers created before rollout require an explicit compatibility policy: either revalidate and select a vehicle at acceptance, or expire/reject them with clear handling. Do not let old offers bypass new eligibility.
- Preserve existing booking service-type and status constraints unless a separately reviewed product decision requires a change.

### 5. Service compatibility is not the same as requested vehicle_type

A booking contains both `service_type` and nullable `vehicle_type`. The future eligibility rule must define precedence and compatibility:
- `service_type` selects the service category (ride, express, logistics, executive, business);
- booking `vehicle_type`, if populated, may impose a more specific vehicle requirement;
- vehicle approval defines the services the physical vehicle is permitted to perform.

Do not compare only a free-text vehicle type to the booking service type. Define a controlled compatibility matrix and reject ambiguous/unmapped values safely.

### 6. Cascading deletion and audit retention

Current `vehicles.driver_id` FK cascades on driver deletion. A future design with bookings, approval records, safety evidence and audit history must decide how to preserve the identity of a vehicle used on historical trips. Do not allow deletion of a driver/vehicle record to erase legally or operationally required booking evidence. Consider restricted deletion, retirement/anonymization, and immutable snapshots subject to legal retention policy.

## Required isolated test cases added by this inventory

| ID | Test | Expected |
|---|---|---|
| VE-SCHEMA-01 | Driver updates own make/model/plate after approval | Approval/version invalidated; new review required |
| VE-SCHEMA-02 | Driver directly updates review_status to approved | Denied |
| VE-SCHEMA-03 | Driver directly updates reviewed_by/reviewed_at | Denied |
| VE-SCHEMA-04 | Driver changes vehicle driver_id to another account | Denied |
| VE-SCHEMA-05 | Admin review RPC approves a vehicle | Decision and audit event commit atomically |
| VE-SCHEMA-06 | Non-admin calls admin review RPC | Denied |
| VE-SCHEMA-07 | Two authorized drivers request same physical fleet vehicle | Fleet policy and active-use lock determine safe outcome |
| VE-SCHEMA-08 | Duplicate normalized plate is submitted | Flag/review according to fleet policy; no silent data loss |
| VE-SCHEMA-09 | Existing accepted booking has NULL vehicle_id | Historical trip remains readable; no guessed assignment |
| VE-SCHEMA-10 | Pending legacy offer is accepted after rollout | New eligibility is checked; no legacy bypass |
| VE-SCHEMA-11 | Vehicle identity edit races with passenger approval | Only current revision can be approved |
| VE-SCHEMA-12 | Driver/vehicle retirement with historical trips | Audit and trip history remain available |
| VE-SCHEMA-13 | Driver changes service type or requested vehicle type to bypass compatibility | Database rejects incompatible offer/assignment |
| VE-SCHEMA-14 | Direct PostgREST UPDATE bypasses frontend form | Same protections as normal UI path |

## Safe build order

1. Decide canonical fleet ownership and whether one vehicle can have multiple authorized drivers.
2. Define plate normalization and duplicate review policy.
3. Confirm the full backup and restore gates; current Dropbox recovery folders were previously empty and are not a complete backup.
4. Restore into an isolated, explicitly approved development project.
5. Reconcile this report with all 39 recovered migration sources and the exact restored catalog.
6. Implement vehicle identity revisioning and protected update/review workflows first.
7. Implement fleet authorization and service eligibility.
8. Implement online/offer/acceptance binding and passenger approval/trip-start enforcement.
9. Run all tests in this document plus the prior vehicle eligibility and passenger approval matrices.
10. Only after restore, rollback, RLS, concurrency and frontend regression pass should a separate release proposal be prepared.

## Scope and non-actions

Read-only review only. No SQL was applied; no constraints, policies, triggers, grants, functions or data were changed. No application code, Storage bucket, secrets, Auth settings or deployment were changed.

## Related documents

- [Vehicle registration, verification and fleet eligibility](TIMOVO-VEHICLE-REGISTRATION-VERIFICATION-AND-FLEET-ELIGIBILITY-SPECIFICATION-2026-12-09.md)
- [Vehicle eligibility, availability and dispatch enforcement review](TIMOVO-DRIVER-VEHICLE-ELIGIBILITY-AVAILABILITY-AND-DISPATCH-ENFORCEMENT-REVIEW-2026-12-09.md)
- [Vehicle eligibility implementation package and migration build contract](TIMOVO-VEHICLE-ELIGIBILITY-IMPLEMENTATION-PACKAGE-AND-MIGRATION-BUILD-CONTRACT-2026-12-09.md)
- [Vehicle approval acceptance tests and safe implementation contract](TIMOVO-VEHICLE-APPROVAL-ACCEPTANCE-TESTS-AND-SAFE-IMPLEMENTATION-CONTRACT-2026-12-09.md)
