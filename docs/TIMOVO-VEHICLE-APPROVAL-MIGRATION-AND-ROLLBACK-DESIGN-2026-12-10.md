# TIMOVO Vehicle Approval Migration and Rollback Design — 2026-12-10

## Status and safety boundary

**Review-only design. Not an executable migration. Not approved for deployment.**

This design is based on read-only inspection of the live schema and function definitions on 2026-12-10. No SQL was applied, no repository migration was added under `supabase/migrations/`, no booking/driver/payment/location row was changed, and no deployment was made.

The current project has no isolated Supabase branch and the documented backup folders are empty. Do not execute this design against the live project. The isolated environment and verified restore gates remain mandatory.

## Verified live implementation facts

- `public.driver_offers` contains `id`, `booking_id`, `driver_id`, `offered_fare`, `status`, `created_at`; it has no vehicle identifier.
- `public.vehicles` contains `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`. It has no colour, image, vehicle review status, evidence expiry, or revision.
- `public.bookings` has no `vehicle_id`, assignment revision, vehicle snapshot, or passenger vehicle-consent fields.
- `driver_verification_documents` is driver-linked, not vehicle-linked. Existing registration/insurance approvals cannot be assigned to a particular vehicle by inference.
- `validate_driver_offer()` locks the booking then driver and checks driver approval, availability, area, active city and pending booking. It does not check a vehicle.
- `customer_accept_driver_offer(uuid)` locks booking, driver and offer, checks current driver eligibility, assigns the driver/fare and rejects competing offers. It does not bind a vehicle.
- `customer_get_assigned_driver_details(uuid)` checks customer ownership and active trip state, then selects the driver's newest vehicle by `created_at DESC LIMIT 1`.
- `driver_update_trip_status(uuid,text)` enforces accepted → arrived → in_progress → completed, but does not check a vehicle or passenger approval before `in_progress`.
- Booking update protection relies on the transaction-local `timovo.accept_offer` setting. Preserve that protected service path; do not weaken the trigger.

## Proposed additive data model (names provisional)

### 1. Vehicle record

Extend `vehicles` with:
- `colour` (nullable until product decides mandatory facts);
- `approval_status` with explicit states such as `legacy_unreviewed`, `pending_review`, `approved`, `rejected`, `suspended`, `expired`;
- `approval_revision` or equivalent version incremented on material identity/evidence changes;
- reviewer and review timestamps, plus suspension/revocation metadata where appropriate.

Existing vehicle rows must be assigned a non-approved legacy state, not silently grandfathered as approved. Existing driver-level documents remain legacy evidence until an authorized reviewer explicitly links/reviews them for a particular vehicle.

### 2. Vehicle evidence

Prefer a dedicated `vehicle_verification_documents` table rather than overloading driver identity documents. Each row should bind:
- vehicle ID and driver ID together (composite ownership integrity);
- document type;
- private Storage object key;
- review state, reviewer, review timestamp;
- expiry and revocation timestamps/reason where applicable.

Retain the existing private `driver-documents` bucket and its ownership/admin access pattern. Never expose object keys, private URLs, document contents or reviewer notes to passengers. A vehicle must not become eligible merely because its driver has an approved driver profile.

### 3. Offer and booking binding

Add nullable `vehicle_id` to `driver_offers` and nullable booking assignment fields:
- exact `vehicle_id`;
- assignment revision;
- assignment timestamp;
- safe identity snapshot: type, make, model, colour and plate;
- approval state for the current assignment.

Use a composite foreign key or equivalent server-side check to prove that the selected vehicle belongs to the offering driver. New offers in the new flow must specify one vehicle. Existing historical offers may remain null; do not backfill a vehicle by selecting the newest row.

The snapshot is important: later edits or new vehicle registrations must not silently change what an already-booked passenger sees.

### 4. Passenger decision and audit

Store the current passenger decision against booking ID, passenger ID, exact vehicle ID and assignment revision. Derive passenger identity from `auth.uid()` and decision time from the database. Record approved, declined and invalidated outcomes. Preserve a durable audit trail of changes; do not let a replay approve a different booking or a later assignment revision.

The passenger-facing RPC must return only safe public vehicle facts and the current approval state. Do not add broad passenger SELECT access to `vehicles` or evidence tables.

## Transaction design and function changes

The following existing functions must be changed together in one isolated, tested migration:
1. `validate_driver_offer()`
2. `customer_accept_driver_offer(uuid)`
3. `customer_get_assigned_driver_details(uuid)`
4. `driver_update_trip_status(uuid,text)`

Add a narrowly scoped passenger decision RPC and, if needed, a controlled vehicle replacement/reassignment RPC.

### Required locking and validation contract

Use one documented lock order consistently across offer submission, acceptance, replacement and review/revocation paths. The candidate order is booking → driver → offer → vehicle → current approval record. Confirm this against every cancellation/admin path before implementation to avoid deadlocks.

At offer submission:
- derive the driver from `auth.uid()`;
- lock and validate the pending booking and driver using existing checks;
- require a selected vehicle owned by that driver;
- require vehicle approval and all mandatory evidence to be current;
- reject missing, legacy-unreviewed, pending, rejected, suspended, expired or revoked vehicle records.

At offer acceptance:
- re-lock and revalidate booking, driver, offer, selected vehicle and evidence;
- ensure the offer is still pending and belongs to the booking/driver;
- atomically bind that exact vehicle and safe snapshot to the booking;
- create a pending passenger approval for the new assignment revision;
- preserve existing fare behaviour: driver proposes, passenger accepts; `customer_offer` remains null;
- accept exactly one offer, reject competitors, and mark the assigned driver unavailable as today.

At passenger display:
- require signed-in customer ownership;
- return the bound booking snapshot, not a query for the driver's newest vehicle;
- return no private evidence paths, document contents or reviewer notes.

At passenger decision:
- derive passenger identity and timestamp server-side;
- lock the booking and current assignment;
- accept a decision only for the current vehicle ID and revision;
- make duplicate same-decision submissions idempotent;
- reject cross-customer, stale-revision and replay attempts.

At trip start:
- retain the existing assigned-driver and lifecycle checks;
- before `in_progress`, require an approved passenger decision for the exact current booking vehicle and assignment revision;
- recheck vehicle approval and required evidence validity;
- reject direct RPC calls that bypass the UI;
- arrival must not imply consent.

At replacement:
- bind the replacement vehicle and increment assignment revision atomically;
- invalidate the previous approval;
- create a new pending passenger decision;
- prevent trip start until the passenger approves the replacement.

If evidence is revoked after a trip has started, do not abruptly remove passenger access or location visibility. Use a separately designed human safety escalation path.

## Legacy booking compatibility — unresolved release blocker

Existing accepted/arrived bookings have no booking-bound vehicle. Do not infer the vehicle from the driver's current/latest vehicle list and do not present an inferred vehicle as one the passenger previously approved.

Before release, product and operations must choose a documented policy for these in-flight legacy bookings: manual confirmation, reassignment, cancellation/support review, or a tightly bounded transition period with an explicit passenger confirmation. The database guard must not silently exempt legacy trips from safety checks. This policy is not decided in this design.

## Rollback design

Rollback must be a controlled application-mode rollback, not destructive schema reversal.

- Stop creating new vehicle-bound assignments through the new workflow only after an approved operational decision.
- Preserve vehicle evidence, approval decisions, assignment snapshots and audit history.
- Do not drop columns/tables, delete audit rows, or rewrite old booking history during rollback.
- Do not restore the old trip-start RPC if doing so would remove the passenger-approval guard for a booking that has already entered the new flow.
- Keep a fail-closed distinction between legacy assignments and new assignments. If the new flow is disabled, new bookings may be paused or routed to a documented support path until a safe compatible mode is approved.
- Re-forward must be tested after rollback in the isolated environment.

A concrete rollback SQL script cannot be finalized until the feature-control mechanism and legacy-booking policy are approved. An unconditional `DROP TABLE`, column drop, or old-function restore would risk deleting audit evidence or silently bypassing consent and is therefore explicitly rejected.

## Required read-only verification after isolated migration

Verify at minimum:
- columns, foreign keys, unique constraints and check constraints;
- RLS enabled on all new tables;
- no passenger direct SELECT policy on vehicle evidence;
- exact function owners, SECURITY DEFINER settings, empty search_path and EXECUTE grants;
- new-offer vehicle requirement and vehicle/driver composite ownership;
- legacy offers and bookings remain unchanged and are clearly marked;
- assigned-driver RPC returns the booking-bound snapshot;
- passenger decision is bound to auth.uid(), booking, vehicle and revision;
- direct driver trip-start call fails without current passenger approval;
- vehicle swap invalidates approval;
- evidence expiry/revocation blocks new assignment/start as specified;
- payment, fare, notifications, location, cancellation, booking and messaging regressions pass.

## Acceptance tests required before any live release

1. No vehicle, foreign-owned vehicle, legacy-unreviewed vehicle, pending/rejected/suspended/expired/revoked vehicle: offer rejected.
2. Two vehicles on one driver: the explicitly selected vehicle is the one bound and displayed.
3. Register a newer vehicle after assignment: old booking snapshot remains unchanged.
4. Two competing offers accepted concurrently: exactly one driver and vehicle binding wins.
5. Passenger approves current assignment: start may proceed if all other guards pass.
6. Passenger declines: start denied.
7. Passenger approves vehicle A; driver tries vehicle B: old approval invalidated and start denied.
8. Driver calls trip-start RPC directly without approval: denied by database.
9. Passenger tries another customer's booking or stale revision: denied.
10. Existing accepted/arrived booking with no vehicle ID: follows approved legacy policy; no guessed vehicle.
11. Private evidence never appears in passenger RPC output.
12. Existing payment, fare, booking, notification, cancellation, messaging and location behaviour remains intact.
13. Rollback preserves evidence and audit history; re-forward succeeds.

## Decisions still required

- Mandatory identity fields per vehicle class, including when a registration plate is legally required.
- Evidence set by vehicle class and evidence expiry/review policy.
- Whether vehicle photo is mandatory or optional at first release.
- Authorized vehicle reviewers and escalation route.
- Legacy accepted/arrived booking treatment.
- Passenger decline outcome: rematch, support review or cancellation.
- Whether a replacement is permitted after arrival and who authorizes it.

Do not encode unresolved choices as SQL constraints or invent legal/operational rules.

## Source of truth and implementation gate

This design supplements:
- `TIMOVO-VEHICLE-APPROVAL-GATE-SAFE-IMPLEMENTATION-CONTRACT-AND-TEST-MATRIX-2026-12-10.md`
- `TIMOVO-BOOKING-TO-VEHICLE-APPROVAL-GATE-BACKEND-FRONTEND-GAP-REVIEW-2026-12-10.md`
- `TIMOVO-VEHICLE-DATA-EVIDENCE-AND-ACCESS-CONTROL-GAP-AUDIT-2026-12-10.md`
- `TIMOVO-ENVIRONMENT-BACKUP-AND-SAFE-IMPLEMENTATION-GATE-2026-12-10.md`

**Next gate:** complete a full recoverable backup and restore, provision an isolated non-production environment with explicit cost approval if needed, resolve the product decisions, then prepare and test a concrete forward/rollback migration there. Production database changes and production deployment require separate explicit authorization.
