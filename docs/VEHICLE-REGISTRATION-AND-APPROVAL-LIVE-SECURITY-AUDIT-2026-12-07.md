# Vehicle Registration and Approval Live Security Audit — 2026-12-07

## Scope and safety

Read-only inspection of the live `public.vehicles` table, its columns, RLS policies and API grants, plus the development-branch vehicle registration and dispatch UI.

No production schema, policies, grants, records, or application code were changed.

## Live table structure

The live `vehicles` table contains only:

- `id` UUID primary identifier
- `driver_id` UUID, not null
- `vehicle_type` text, not null
- `make`, `model`, `plate_number` text, nullable
- `created_at` timestamp, not null

There is no vehicle approval status, reviewer, review timestamp, rejection reason, document linkage, or vehicle-change audit field.

RLS is enabled. The table owner is `postgres`; FORCE ROW LEVEL SECURITY is not enabled.

## Live RLS policies

- INSERT: authenticated driver can insert rows only with `driver_id = auth.uid()`.
- SELECT: authenticated driver can read only rows where `driver_id = auth.uid()`.
- UPDATE: a policy exists for own rows, with ownership preserved in `WITH CHECK`.

The live Data API table grants returned for `anon` and `authenticated` show authenticated has INSERT and SELECT only. No table-level UPDATE grant was returned, so the UPDATE policy alone does not establish that ordinary authenticated clients can update vehicle rows.

No administrator SELECT policy was found on `vehicles` in the inspected policy set.

## Development-branch application behavior

The driver form inserts vehicle type, make, model, plate number and the signed-in driver's ID directly into `vehicles`. It reports success immediately after that insert. The driver's vehicle list reads only the current driver's own rows.

The admin dashboard has a document-review interface, but this inspected code does not show a corresponding vehicle review queue or approval action.

The online-readiness UI counts registered vehicle rows. The previously reviewed availability, offer-validation and customer-acceptance database functions check for a vehicle row or driver availability, but do not verify an approved vehicle lifecycle because no such lifecycle exists in the live table.

## Findings and impact

1. **No vehicle approval state exists.** A newly registered vehicle has no pending/approved/rejected status and cannot be distinguished from an inspected vehicle using the live schema.
2. **No administrator vehicle review path was identified.** The inspected table policies provide no admin SELECT path, and the development dashboard code does not expose a vehicle approval queue.
3. **Dispatch eligibility is not tied to a reviewed vehicle.** Existing checks use driver approval/availability and vehicle existence, not a separately approved vehicle.
4. **Vehicle changes need a re-review rule.** Once an approval lifecycle is added, material changes to plate, vehicle identity, or registration evidence must invalidate or suspend the previous approval until rechecked.
5. **Data integrity should link evidence to the exact vehicle.** A general vehicle-registration document record is not sufficient to prove which registered vehicle it supports where a driver has multiple vehicles.

These are design and control gaps. This audit does not establish that a specific unapproved vehicle is currently being used for a live trip.

## Recommended remediation — design only, not applied

1. Design a vehicle review lifecycle with pending, approved, rejected and suspended states; reviewer identity/time; reason; and audit history.
2. Link vehicle-registration and insurance evidence to a specific vehicle ID, while retaining identity and licence documents at driver level.
3. Add a tightly scoped admin review path with explicit RLS and grants; do not expose all vehicle records to every authenticated user.
4. Enforce at least one currently approved vehicle in every server-side path that can make a driver available, validate an offer, accept an offer, or expose assigned-driver vehicle details.
5. Define multi-vehicle behavior: dispatch must select a specific approved vehicle for the trip, and the driver must not switch to an unapproved vehicle mid-trip.
6. Require re-review after material vehicle changes and safely take the driver offline when no approved eligible vehicle remains.
7. Add tests for owner isolation, admin review, forged ownership, multiple vehicles, rejected/suspended vehicles, vehicle changes after approval, race conditions, and dispatch attempts with no approved vehicle.
8. Recover authoritative migration provenance and complete a verified backup/restore rehearsal before applying any schema or policy changes.

## Status

**AUDIT ONLY — NOT FIXED.** No vehicle approval workflow is implemented in the live schema. Do not treat driver approval plus a registered vehicle row as proof that the vehicle itself has been inspected or approved. This is a pre-launch blocker for dispatch safety.
