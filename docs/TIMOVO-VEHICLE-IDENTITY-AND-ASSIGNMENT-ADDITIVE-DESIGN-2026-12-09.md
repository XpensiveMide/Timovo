# TIMOVO Vehicle Identity and Assignment — Additive Design Proposal
**Date:** 2026-12-09  
**Status:** Design only; no migration or application code change  
**Inspected project:** `xgtqeoeuxlvqwyqyolki`  
**Inspected branch:** `feature/timovo-live-trip-map`

## Executive decision

Do not implement a frontend-only vehicle selector. The exact vehicle must be selected on a driver offer, validated on the server, carried into the accepted booking atomically, and returned from the booking-specific record to the passenger.

The current schema has no vehicle reference on either `driver_offers` or `bookings`. The current assigned-driver RPC selects the driver's newest vehicle by `created_at`. The `vehicles` table has no vehicle-level verification status, colour or photo fields. Driver approval currently requires approved identity, licence, vehicle-registration and insurance documents plus at least one registered vehicle; it does not approve each vehicle record individually.

## Read-only schema facts

### `vehicles`
- Primary key: `id` UUID.
- Owner: `driver_id` FK to `drivers.id`.
- Current attributes: `vehicle_type`, `make`, `model`, `plate_number`, `created_at`.
- `plate_number` is unique.
- RLS currently lets drivers insert, update and select their own vehicle rows.
- No vehicle-level review status, colour, photo path, active/retired state or booking link was found.
- No vehicle table trigger was found in the inspected trigger set.

### `driver_offers`
- Primary key: `id`; foreign keys to `bookings.id` and `drivers.id`.
- Current attributes: `booking_id`, `driver_id`, `offered_fare`, `status`, `created_at`.
- No vehicle reference.
- INSERT RLS checks that `driver_id=auth.uid()`; the BEFORE INSERT trigger additionally checks approved/available driver, booking state, operating area, active city and minimum fare.

### `bookings`
- Primary key: `id`; foreign keys to customer profile and driver.
- Existing fields include `vehicle_type`, `driver_id`, `status`, `agreed_fare`, route and timestamps.
- No selected vehicle reference or passenger vehicle-confirmation fields.
- Booking update/delete is protected by a trigger; any future assignment/substitution changes must preserve its existing invariants and internal transaction flags.
- Existing payment attempts reference booking ID with RESTRICT deletion. Do not repurpose booking IDs or rebuild booking/payment history.

### Assignment RPCs
- `customer_accept_driver_offer(p_offer_id)` locks the booking, driver and offer; verifies passenger ownership, pending booking/offer, approved and available driver and active operating area; then assigns driver and fare and updates offer statuses in one transaction.
- It currently has no vehicle parameter or vehicle eligibility check.
- `customer_get_assigned_driver_details(p_booking_id)` verifies the signed-in customer owns the active booking, then selects the assigned driver's latest vehicle by `created_at`. It does not identify a vehicle selected for that booking.
- `admin_set_driver_verification` requires approved driver identity, licence, vehicle-registration and insurance documents and at least one registered vehicle. It sets driver approval, not a separate per-vehicle approval.

## Recommended additive data model

Treat the following as a design candidate, not executable SQL. Exact names and constraints must be reviewed against the complete migration history and trigger implementation after a verified restore.

### Vehicle record additions
- `colour` — required for newly submitted vehicles, with a safe legacy nullable period.
- `photo_path` — private Storage object path; never a public bucket URL by default.
- `review_status` — proposed values `pending`, `approved`, `rejected`, `suspended`; default pending for newly registered vehicles.
- `review_note`, `reviewed_at`, `reviewed_by` — audit fields.
- `is_active` — allow drivers/admins to retire a vehicle without deleting history.
- Optionally store a verified registration-document reference if document review needs to identify which vehicle a document supports. Do not assume one driver's uploaded document uniquely identifies one of multiple vehicles.

### Offer-to-vehicle binding
Add a nullable `vehicle_id` reference to `driver_offers` for backward-compatible schema rollout. The offer validation function must verify:
1. selected vehicle exists and belongs to `new.driver_id`;
2. vehicle is active and approved;
3. driver is approved and available;
4. vehicle is compatible with the booking's requested `vehicle_type` and service rules;
5. booking is still pending and in an active operating area;
6. any required vehicle photo/document review is complete.

A composite ownership constraint or equivalent server-side invariant should prevent a driver from attaching another driver's vehicle. A plain FK to `vehicles.id` alone proves existence, not ownership.

### Booking-to-vehicle binding
Add a nullable `assigned_vehicle_id` reference to `bookings`. During `customer_accept_driver_offer`, copy the selected offer's vehicle ID into the booking in the same locked transaction that assigns driver and fare. Verify that the vehicle still belongs to the assigned driver and remains approved/active at acceptance time.

Preserve all current booking lock ordering and transaction guards. Review `protect_booking_records` before changing this RPC: assignment must remain allowed only through the intended server-side acceptance path.

### Passenger confirmation and substitution
Candidate booking fields:
- `vehicle_confirmed_at` and `vehicle_confirmed_by` for passenger acknowledgement.
- A controlled vehicle-change request/status and audit history, preferably a separate append-only event table rather than overwriting the old vehicle details.
- Record old vehicle, proposed new vehicle, actor, reason, timestamps and passenger decision.
- Do not permit trip start after a vehicle substitution until the passenger has confirmed the new identity, except a separately designed, audited support override.

Do not rely only on the current vehicle row for historical trips. If vehicle details can later be edited, preserve a booking-time identity snapshot (type, make, model, colour, plate and photo reference) or immutable version record so a completed booking retains the identity actually presented to the passenger.

## Storage and privacy design

- Keep vehicle photos in a private bucket.
- Add narrowly scoped upload/read policies for authenticated vehicle owner and authorized reviewers.
- Pass private object paths through the database; generate short-lived signed URLs for authorized passenger/reviewer views.
- Do not expose driver document objects or unrelated vehicle photos to passengers.
- Define photo size/type limits, moderation/rejection flow, deletion and retention before launch.
- Existing `driver-documents` storage must not be repurposed for public vehicle images without inspecting its current policies and contents.

## Rollout sequence — no live action taken

1. Complete full database, Auth and Storage backups and verify an isolated restore.
2. Capture exact current definitions for all affected functions, triggers, RLS policies, grants, Storage policies and payment relations.
3. Build an isolated test copy with synthetic drivers, multiple vehicles, offers, bookings and payment attempts.
4. Add nullable fields and indexes only in the isolated environment; do not backfill legacy bookings by guessing the latest vehicle.
5. Add server-side vehicle ownership, status and compatibility validation to offer creation and acceptance.
6. Update the offer UI to require a valid vehicle selection; display a clear reason when none is eligible.
7. Update passenger details RPC/UI to return the booking-bound vehicle, not the driver's newest vehicle.
8. Add passenger confirmation and audited substitution flow.
9. Run authorization, race-condition, rollback, legacy-booking, multi-vehicle, payment-linkage and privacy tests.
10. Obtain separate explicit approval before production migration, deployment or data changes.

## Minimum test cases

- Driver A cannot submit an offer using Driver B's vehicle ID.
- A pending, rejected, suspended or inactive vehicle cannot be offered.
- Vehicle type mismatch is rejected server-side.
- A driver with two vehicles can select either eligible vehicle; accepted booking shows precisely the chosen one.
- If the selected vehicle becomes ineligible before acceptance, acceptance fails safely and booking remains pending.
- Two passengers/offers racing for one booking cannot create conflicting assignments.
- Repeated acceptance is idempotent or returns a safe already-assigned error.
- Vehicle substitution records the old and new vehicle and requires passenger reconfirmation.
- Passenger A cannot retrieve passenger B's vehicle or driver details.
- Historical bookings without vehicle IDs do not display a guessed current vehicle.
- Completed booking history remains accurate if the driver's vehicle record is later edited or retired.
- Existing payment attempts and booking foreign keys remain intact.

## Current constraints and blockers

- Full database/Auth/Storage backup and isolated restore have not been completed.
- No isolated test database is available/verified.
- Existing migration source files are incomplete in the repository.
- Existing live records must be preserved; current row-count metadata shows no live rows in the inspected booking/driver/vehicle tables at audit time, but this is not a substitute for backup or proof that no Auth/Storage data exists.
- No tests in this proposal were executed against live bookings.
- No migration, SQL write, Storage policy change, code edit or deployment was performed.

## Final recommendation

Adopt the offer-selected vehicle as the single source of truth, bind it to the booking at acceptance, and require explicit passenger confirmation. Add vehicle-level review and immutable trip-time identity. Keep the rollout additive and gated behind a verified backup and isolated restore.
