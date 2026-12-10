# Vehicle Approval Queue and Admin Review Audit — 2026-12-07

## Scope

Read-only inspection of live Supabase RLS policies, administrative RPCs, and the feature-branch admin dashboard. No production data, schema, policies, or application code were changed.

## Confirmed live policy findings

### Vehicles
RLS is enabled. The inspected policies allow authenticated drivers to:
- insert their own vehicle rows;
- update their own vehicle rows;
- select their own vehicle rows.

There is no admin SELECT/UPDATE policy shown for `vehicles`, and the table has no vehicle approval/review columns in the previously inspected live schema. There is no vehicle-specific approval workflow in the current admin dashboard.

### Driver verification documents
RLS is enabled. The inspected policies allow:
- drivers to insert and read their own documents;
- admins to read all driver verification documents;
- admins to update document review status, reviewer, and review time, with admin membership enforced.

The admin dashboard loads private driver documents, creates short-lived signed links, and offers approve/reject actions. This is a document review queue, not a vehicle approval queue.

### Admin membership
`admin_users` has RLS enabled. Authenticated users can select only their own membership row under the inspected policies. The frontend also checks the signed-in user's membership before loading the admin dashboard. Sensitive admin RPCs inspected independently check `auth.uid()` against `admin_users`.

## Critical distinction in current driver approval RPC

The live `admin_set_driver_verification` function checks that required driver documents have been approved and that the driver has at least one registered vehicle before approving the driver.

It does **not** establish that the vehicle itself has been reviewed or approved. The vehicle existence check is not a vehicle-safety review.

The dispatch/availability checks previously audited also do not enforce a vehicle-level approval state.

## Consequence

The current system separates driver-document review from neither vehicle evidence nor vehicle approval. A driver may have approved driver documents and a registered vehicle, but the database has no distinct vehicle approval record to prove that the specific vehicle has passed review.

This also means the passenger's vehicle card cannot safely label a vehicle as verified based only on the driver's verification status.

## Required admin workflow

1. Driver registers a specific vehicle with colour, make/model, type, plate, optional year/capacity and clear vehicle photographs.
2. Driver submits vehicle-specific registration and insurance evidence linked to that exact vehicle ID.
3. Admin sees a dedicated vehicle-review queue separate from driver identity documents.
4. Admin checks the vehicle details and evidence, then records approved/rejected status, reviewer, timestamp and a reason where rejected.
5. Any material vehicle identity edit (especially plate, colour, make/model, or photo) invalidates or suspends approval until re-reviewed.
6. Driver availability and offer/accept dispatch validate an approved vehicle.
7. The booking stores the exact approved vehicle ID when the driver offer is accepted.
8. Passenger sees only approved, passenger-safe identity fields for that exact booking vehicle.

## Security and integrity requirements

- Do not grant broad client-side vehicle UPDATE rights that let a driver edit approval fields.
- Keep approval changes behind an admin-authorized server-side function or tightly constrained RLS policy.
- Ensure the approval operation checks admin membership server-side.
- Ensure evidence object paths are bound to the vehicle and owning driver; do not rely on filename or client-supplied IDs.
- Keep registration/insurance evidence private; passenger-facing photos must be separately approved and served through controlled access.
- Record reviewer and timestamps, and preserve an audit trail for decisions and re-review.
- Avoid silently approving legacy vehicle rows. They should enter a review-needed state until checked.

## Acceptance tests

- A driver with approved identity documents but an unreviewed vehicle cannot go online or receive/accept a dispatch offer.
- An admin can review a vehicle without gaining broad rights to edit unrelated driver data.
- A non-admin cannot read the admin queue or approve a vehicle by direct API call.
- A driver cannot set their own vehicle approval status.
- Editing plate/colour/make/model or replacing a display photo causes re-review.
- A booking cannot bind to a vehicle belonging to another driver or a vehicle that is not approved.
- Passenger display shows only the approved vehicle bound to that booking.

## Status

**AUDIT ONLY — NOT IMPLEMENTED.** The live schema/policies and admin UI inspected do not provide a vehicle-level approval workflow. Do not treat driver approval as vehicle approval, and do not enable vehicle dispatch based on registration-row existence alone.
