# TIMOVO vehicle approval — live policy audit and migration blueprint

**Date:** 2026-12-07
**Status:** branch-only implementation blueprint; not applied
**Production impact:** none. The active Supabase project was inspected using read-only SQL only.
**Branch:** `feature/timovo-live-trip-map`

## 1. Additional live findings confirmed

This audit inspected the definitions of the current production RPCs and RLS policies.

### `public.vehicles` policies

The table currently has these policies:
- Drivers add own vehicles: INSERT check is only `driver_id = auth.uid()`.
- Drivers update own vehicles: UPDATE USING and WITH CHECK are only `driver_id = auth.uid()`.
- Drivers view own vehicles: SELECT is limited to `driver_id = auth.uid()`.

There is no vehicle-specific admin review policy. There are no approval columns to protect yet. Once approval fields are added, the existing broad owner UPDATE policy must be narrowed or paired with a database trigger that rejects any owner attempt to set or alter reviewer/status fields. Do not assume RLS alone protects columns.

### `driver_verification_documents` review controls

Existing document policies already separate driver submissions from admin review:
- Drivers can insert their own documents only in pending state, with review fields null.
- Drivers can view their own documents.
- Admins are selected through `public.admin_users` for document review and global review visibility.
This is a useful pattern, but it should not be copied blindly: vehicle approval must bind the review to a specific vehicle and must preserve a review history when vehicle identity details change.

### Dispatch functions

The live definitions confirm four important gaps:
1. `driver_set_availability(true)` requires a registered vehicle but not an approved vehicle.
2. `validate_driver_offer()` locks the booking then driver and checks driver approval/availability/city, but not vehicle approval.
3. `customer_accept_driver_offer()` locks booking then driver and checks driver approval/availability/city, but not vehicle approval.
4. `customer_get_assigned_driver_details()` returns the newest vehicle row by `created_at`, regardless of approval. It may therefore return a vehicle that has not been reviewed.

The offer-validation and acceptance functions both lock booking then driver. Keep that lock order in the future vehicle-aware dispatch path; add vehicle-row locks only after the driver row, in a consistent deterministic order, to avoid introducing deadlocks.

## 2. Migration blueprint — not executable until backup and staging exist

### A. Vehicle state and audit history

Add a vehicle review state to `public.vehicles`:
- `verification_status text NOT NULL DEFAULT 'pending'`, constrained to pending/approved/rejected;
- `review_note text` with a bounded length;
- `reviewed_at timestamptz`;
- `reviewed_by uuid REFERENCES auth.users(id)`;
- `updated_at timestamptz NOT NULL DEFAULT now()` if consistent with existing timestamp conventions.

Create a separate append-only `vehicle_review_events` audit table containing vehicle ID, actor ID, old/new status, note, timestamp and a minimal change reason. Only the trusted admin workflow can append review events; drivers cannot write this table. Do not store private document bytes or unnecessary personal data in the event log.

Existing vehicles must be backfilled to `pending`, not approved. Existing active assigned trips need an explicit reconciliation plan before enforcing the new gate.

### B. Prevent self-approval and preserve review integrity

- Replace or narrow the existing owner UPDATE policy after tests; an owner can edit only permitted vehicle details for their own vehicle.
- Add a trigger that rejects driver-authenticated changes to `verification_status`, `reviewed_at`, `reviewed_by`, and review-only fields, even if a future policy is accidentally widened.
- Admin approval/rejection must use one narrow SECURITY DEFINER RPC with fixed search_path, `auth.uid()` validation against `admin_users`, bounded reason, row lock, and append-only audit event.
- On material edits (plate number, vehicle type, make/model, ownership/arrangement identity), reset status to pending and clear current reviewer fields while preserving the prior event history.
- Do not permit driver ownership reassignment through the normal update path.

### C. Dispatch gate — all four paths must agree

1. `driver_set_availability(true)`: require an approved driver, an approved eligible vehicle, valid arrangement, active service city and no active assigned trip.
2. `validate_driver_offer()`: under locks, re-check at least one approved vehicle and its eligibility. Do not rely on a previous online toggle.
3. `customer_accept_driver_offer()`: after booking and driver locks, lock/re-check the selected eligible vehicle before accepting. The chosen vehicle must remain approved at commit time.
4. `customer_get_assigned_driver_details()`: return a specifically selected approved vehicle for the active booking. If no approved vehicle is eligible, fail closed and alert operations; never fall back to the newest unreviewed row.

A driver may have multiple vehicles. The accepted booking should ideally store a `vehicle_id` snapshot/reference at acceptance so the displayed vehicle is the exact vehicle that was eligible at dispatch. Define how a vehicle can be retired/revoked during an active trip before implementing this field. Do not silently substitute a different vehicle for an already accepted trip.

### D. Availability intent

The current schema has `drivers.is_available` but no separate explicit offline preference. Do not automatically set `is_available=true` when a trip closes. If automatic availability restoration is desired later, first add a separate driver-controlled availability intent and derive effective availability from that intent plus driver, vehicle, service-area and active-trip eligibility.

## 3. Concurrency and lock-order rules

The current offer path locks booking then driver. The future implementation must document and consistently use:

1. booking row (where a booking is involved);
2. driver row;
3. vehicle row(s), in stable UUID order.

Vehicle review/edit operations must not lock vehicle and then attempt to lock a booking or driver, which would reverse the order. Prefer a review transaction that locks the driver first and vehicle second, and never reaches back to booking rows; active-trip reconciliation should be handled separately. If a status change affects an online driver, atomically prevent new offers and safely set effective availability false.

The selected vehicle must be rechecked while locked inside acceptance. A browser pre-check is not a concurrency control.

## 4. RLS and access tests

Run as anon, passenger, owning driver, different driver, admin and service role:
- driver cannot approve/reject their own vehicle or set reviewer identity;
- another driver cannot read or edit a vehicle;
- passenger cannot read vehicle review notes or private evidence;
- non-admin cannot approve/reject or read all vehicles;
- admin can review but cannot bypass audit trail;
- driver can see their own review outcome and reason;
- vehicle material edit invalidates approval;
- approved status cannot be restored by the driver after an edit.

Review Storage bucket policies separately. The private driver document bucket must enforce owner upload and authorized reviewer access by path and row linkage; a database document status alone does not protect object bytes.

## 5. Test and release order

1. Export database and private Storage objects and verify checksums.
2. Restore into a disposable environment; no verified restore exists yet.
3. Snapshot active trips, current vehicles, and document-to-vehicle matching; resolve missing associations.
4. Implement schema, RLS, admin RPC and audit history in staging.
5. Test owner edits, self-approval attempts, admin review, multiple vehicles and rejected/pending vehicles.
6. Update availability, offer validation, acceptance and assigned-driver details together.
7. Race vehicle approval/revocation against offer submission and acceptance.
8. Run all booking, driver, payment, location, chat and auth regressions.
9. Deploy under a controlled rollback plan; only then consider city-specific driver onboarding.

**Decision:** the live policy/function gap is confirmed. Do not apply a migration or alter production dispatch until a full database and private Storage backup has been restored successfully in a disposable environment. Public launch remains NO-GO.
