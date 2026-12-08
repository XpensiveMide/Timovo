# TIMOVO — Exact Vehicle Approval and Booking Identity Repair Design

**Prepared:** 8 December 2026  
**Live project inspected:** `xgtqeoeuxlvqwyqyolki`  
**Code inspected:** `feature/timovo-live-trip-map`  
**Type:** Design and read-only schema/UI audit. This is not an applied migration.  
**Safety rule:** Preserve existing users, vehicle rows, driver records and trip history. Do not automatically treat legacy vehicles as approved.

## 1. Executive finding

The current database does not yet provide a reliable, immutable link between the exact vehicle approved by TIMOVO and the vehicle the passenger is told to expect.

The live `vehicles` table currently contains:
- `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`.
- No vehicle colour.
- No per-vehicle approval status, reviewer, review timestamp, expiry or rejection reason.
- No per-vehicle ownership/permission evidence reference.

The live `bookings` table contains `driver_id`, but no `vehicle_id` or immutable vehicle identity snapshot. `driver_offers` also has no `vehicle_id`.

The driver approval routine currently accepts any one vehicle row as sufficient evidence that a driver has a vehicle. It checks the four required driver document categories, but does not verify that a specific vehicle has passed a vehicle-level review.

The passenger detail RPC currently selects the driver's most recently created vehicle by `created_at desc limit 1`. That is not proof that the selected vehicle was approved or that it is the vehicle committed to the accepted offer.

The passenger UI displays make, model, type and plate, but has no colour to display.

## 2. Additional security finding — drivers can edit their vehicle rows

The current RLS policies allow authenticated drivers to:
- Insert vehicle rows where `driver_id = auth.uid()`.
- Select their own vehicle rows.
- Update their own vehicle rows.

There is no vehicle-specific trigger in the inspected public-table trigger inventory that prevents a driver from changing a plate, make, model or vehicle type after driver approval.

This means the current system does not establish that the vehicle identity previously reviewed remains unchanged. A driver could update their own vehicle details after the driver's account was approved.

**Priority:** P0 before public dispatch. A vehicle identity must be reviewed, locked to a booking, and protected from unreviewed edits.

## 3. Target data model — additive and preservation-first

### A. Extend `vehicles` (do not replace it)

Proposed additive fields:
- `colour text` — required before approval.
- `approval_status text not null default 'pending'` — allowed values: pending, approved, rejected, suspended.
- `reviewed_at timestamptz`.
- `reviewed_by uuid` referencing the admin identity.
- `review_note text`.
- `approval_expires_at timestamptz` (where documents or inspections expire).
- `ownership_type text` — owner, partner, rented_leased.
- `ownership_evidence_path text` — private Storage object path, not a public URL.
- `identity_version integer not null default 1` — incremented whenever identity fields change.
- `updated_at timestamptz`.

Add database checks for supported approval and ownership values. Normalize plate numbers consistently before enforcing uniqueness (trim, uppercase and remove permitted separators); first audit existing duplicates and resolve them without deleting records.

Do not automatically mark existing vehicles approved. Existing rows remain present and are assigned a review state that requires a controlled re-verification process. Any temporary dispatch hold must be communicated and handled with care so drivers are not silently or arbitrarily punished.

### B. Bind each offer to one exact vehicle

Add `vehicle_id uuid` to `driver_offers`, referencing `vehicles(id)`.

When a driver submits an offer:
1. Server derives driver identity from `auth.uid()`; it never trusts a client-supplied driver ID.
2. Server verifies that the vehicle belongs to that driver.
3. Server verifies `approval_status='approved'`, no expiry/suspension, active service area, eligible driver account and no active trip.
4. Server stores the exact vehicle ID with the offer.
5. Offer identity becomes immutable once submitted; changing vehicle requires withdrawing and submitting a new offer.

The client should not be able to insert an offer for another driver's vehicle.

### C. Bind the accepted booking to the same vehicle

Add `vehicle_id uuid` to `bookings` and an immutable `vehicle_identity_snapshot jsonb` (or normalized snapshot columns) containing at least:
- Vehicle ID and identity version.
- Vehicle type.
- Make and model.
- Colour.
- Registration plate.
- Driver ID.
- Timestamp the assignment was accepted.

At acceptance, the server must:
1. Lock the booking, selected offer, driver and vehicle in a consistent lock order.
2. Confirm booking belongs to the caller and remains pending.
3. Confirm offer belongs to that booking and driver.
4. Confirm offer's vehicle belongs to that driver and is still approved, current and eligible.
5. Confirm vehicle identity version has not changed since offer creation.
6. Enforce one active booking per driver with a database-level concurrency-safe invariant.
7. Persist `driver_id`, `vehicle_id` and the immutable identity snapshot in the same transaction.
8. Reject all other pending offers for that booking and any conflicting offers for the assigned driver.
9. Set driver unavailable in that same transaction.

The snapshot protects passengers and trip history if the vehicle record is edited or updated later. Never resolve an active trip's identity by querying the driver's latest vehicle.

### D. Passenger identity RPC and display

Change `customer_get_assigned_driver_details(p_booking_id)` so it:
- Requires an authenticated caller.
- Confirms caller is the booking's customer.
- Returns details only for an assigned active trip.
- Reads the immutable booking snapshot, not a lateral query for the latest vehicle.
- Confirms the snapshot is present and internally consistent.
- Returns driver name, contact information subject to the existing trip privacy rules, vehicle type, make, model, colour, plate, and a verified-vehicle indicator.

Passenger card should display the identity in a clear, high-contrast format:
- **Vehicle:** make + model.
- **Type:** car / motorcycle / van / truck.
- **Colour:** exact registered colour.
- **Plate:** exact registration number.
- **Driver:** name and verified-driver marker.

The passenger should see these details as soon as the driver is assigned, before relying on the live map. If the assigned vehicle identity cannot be verified, do not show a misleading substitute. Show a clear safety message and block trip start until the assignment is corrected through a controlled support/admin process.

## 4. Vehicle review and document workflow

Separate driver identity approval from vehicle approval.

- Driver identity documents continue to establish the person's eligibility.
- Each vehicle needs its own registration and roadworthiness/insurance evidence as required by local law and TIMOVO's policy.
- Partner/rental vehicles need recorded permission or a valid rental/lease evidence reference.
- Admin review must be vehicle-specific and record reviewer, time, decision and reason.
- Vehicle approval expires when required documents expire or the vehicle is suspended.
- Rejected vehicles can be corrected and resubmitted; keep the previous review history.
- A driver with multiple vehicles can only offer an individually approved vehicle.
- Do not expose private document paths or signed URLs to passengers.

A vehicle identity change (plate, make, model, type or colour) must invalidate its approval and increment `identity_version`. If that vehicle is assigned to an active trip, block the edit until the trip is safely closed. Do not allow drivers to alter a committed booking snapshot.

## 5. RLS, grants and trigger requirements

The current own-row vehicle UPDATE policy is too broad for a reviewed identity model.

Proposed controls:
- Drivers may create a vehicle as pending.
- Drivers may edit draft/pending/rejected vehicles only through a controlled update path.
- Any identity-field edit resets review state to pending, clears reviewer metadata, increments identity version and takes the driver offline until reapproval.
- Drivers cannot set approval fields, review notes, reviewer IDs, expiry overrides or identity version directly.
- Admin vehicle review must use an authenticated admin-only RPC with an explicit status transition and required reason.
- A trigger must reject unauthorized changes to protected fields and prevent edits to a vehicle bound to an active booking.
- Passengers must not read the full vehicle table or private evidence. The assigned-trip RPC returns only the minimum required identity data.
- Review all table grants, RLS policies and SECURITY DEFINER function EXECUTE privileges after the change.

Do not rely on frontend validation for any of these rules.

## 6. Existing data and rollout safety

Preservation rules:
- Do not delete or recreate existing driver or vehicle records.
- Do not rewrite old completed bookings to pretend a vehicle was known when it was not.
- Existing completed/cancelled trips remain historically unchanged.
- Existing active bookings require a preflight reconciliation before any schema enforcement. If no exact vehicle can be established, place the booking into a safe manual review path rather than guessing.
- Legacy vehicles should be reviewed and approved individually before being eligible for new offers.
- Keep a before/after count and mapping of every affected driver, vehicle and active booking.
- Deploy additive schema and server logic in a controlled sequence only after Phase 0 backup and restore are passed.
- Do not merge to production until synthetic passenger/driver tests and concurrency tests pass.

## 7. Required tests before release

1. Driver A cannot submit an offer using Driver B's vehicle ID.
2. A pending, rejected, suspended or expired vehicle cannot be offered.
3. A driver cannot edit a plate or colour after approval without triggering re-review.
4. A driver cannot edit vehicle identity while the vehicle is assigned to an active trip.
5. Passenger A can see the assigned vehicle for their own booking.
6. Passenger A cannot query Passenger B's vehicle identity using a guessed booking ID.
7. The passenger sees the exact selected vehicle, even if the driver later registers another vehicle.
8. The booking snapshot remains unchanged if the driver's vehicle record changes after trip completion.
9. Two simultaneous offer acceptances cannot assign two active bookings to one driver.
10. A driver cannot go online while an accepted, arrived or in-progress trip exists.
11. A driver cannot start a trip if the assigned vehicle is suspended or its identity cannot be confirmed.
12. Admin review actions require admin membership and record reviewer, timestamp and reason.
13. Legacy records remain present and existing completed-trip history remains unchanged.
14. Run RLS, direct API and function privilege tests using separate synthetic passenger, driver and admin accounts.

## 8. Implementation order and gate

1. Complete Phase 0: exact migration provenance, full database + Storage backup, encrypted offsite copies and isolated restore rehearsal.
2. Build a read-only preflight report of existing vehicles, duplicate/blank plates, active bookings and driver/vehicle counts.
3. Prepare additive SQL migration drafts and rollback plan on the feature branch.
4. Implement vehicle-specific review and protected update path.
5. Bind vehicle IDs to offers and accepted bookings; persist immutable snapshots.
6. Update passenger RPC and UI to show colour, make/model, type and plate.
7. Add one-active-trip-per-driver database invariant and availability exclusion.
8. Test using synthetic accounts and isolated data.
9. Re-run RLS, trigger, function privilege and regression audits.
10. Only then consider reviewed promotion to production.

**Current release decision: NO-GO.** Phase 0 is still blocked. This document is a design only; no live SQL, data, policies, RPCs, UI, deployment or driver state was changed.
