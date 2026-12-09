# TIMOVO — Vehicle Approval Acceptance Tests and Safe Implementation Contract

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Design and test contract only. Not implemented or deployed.

## 1. Purpose

Ensure the passenger sees and explicitly approves the exact vehicle assigned to their booking before the driver can start the trip. The approval must be attached to a specific booking and a specific vehicle record, not merely to a driver's latest vehicle.

This contract follows the read-only findings in:
- `TIMOVO-BOOKING-BOUND-VEHICLE-IDENTITY-AND-PASSENGER-CONFIRMATION-REVIEW-2026-12-09.md`
- `TIMOVO-PASSENGER-VEHICLE-APPROVAL-GATE-FRONTEND-BACKEND-REVIEW-2026-12-09.md`
- `TIMOVO-VEHICLE-APPROVAL-MIGRATION-HISTORY-AND-FRONTEND-CALLER-COMPATIBILITY-INVENTORY-2026-12-09.md`

## 2. Required passenger experience

When a driver accepts a booking, TIMOVO must present a booking-specific vehicle card containing:
- driver display name and approved driver identity;
- vehicle type, make, model, colour and registration plate;
- a recent, approved vehicle exterior photo where available;
- a clear status: **Awaiting your approval**, **Vehicle approved**, or **Vehicle rejected / replacement required**.

The passenger must be able to:
- approve the displayed vehicle;
- reject it because it does not match, is unsafe, or is otherwise unacceptable;
- report a mismatch or safety concern;
- see when the vehicle or driver changes.

Do not expose identity documents or private verification images in the passenger card. Vehicle photos should be exterior-only and separately governed from driver identity documents.

## 3. Required backend contract

### Booking-bound assignment

- Every assigned booking must reference the exact vehicle record selected by the driver/dispatch process.
- The vehicle must belong to the driver assigned to that booking.
- The vehicle must be active, verified/approved and eligible for the requested service.
- A driver's most recently created vehicle must never silently replace the vehicle already bound to a booking.
- Existing pending bookings must continue to work without a vehicle assignment.
- A booking with a missing, inactive, unapproved, or mismatched vehicle must not pass the approval gate.

### Approval record and history

Use a dedicated booking-vehicle approval record/history design rather than relying only on a mutable boolean on `bookings`. The implementation should preserve:
- booking ID;
- exact vehicle ID and driver ID;
- passenger ID who made the decision;
- decision (pending, approved, rejected, superseded, expired);
- decision timestamp;
- reason code for rejection where supplied;
- vehicle identity snapshot or immutable version reference sufficient to prove what the passenger saw;
- created/updated timestamps and actor.

A later vehicle replacement must create a new approval cycle and retain the prior decision. Do not overwrite the old approval as if it never happened.

### Authorization and trip-start enforcement

- Passenger approval RPC: authenticated booking owner only; must verify booking is still eligible and the assigned vehicle/driver pair has not changed.
- Driver cannot approve on behalf of the passenger.
- Driver cannot mark the trip `in_progress` unless the current booking-bound vehicle approval is approved.
- The trip-start check must be enforced in the database/RPC transaction, not only by disabling a frontend button.
- Use row locks or equivalent concurrency-safe checks so a simultaneous vehicle replacement and trip-start request cannot bypass approval.
- Admin/dispatch override, if ever introduced, must be a separate audited policy with restricted roles and explicit reason; it must not silently impersonate passenger consent.

## 4. State transitions

| Event | Required result |
|---|---|
| Driver assigned, vehicle selected | Bind vehicle to booking; approval becomes pending |
| Passenger approves current vehicle | Record approved decision for that exact vehicle |
| Passenger rejects current vehicle | Record rejection; trip remains blocked; require a replacement or cancellation |
| Driver changes vehicle | Supersede prior pending/approved assignment; bind new vehicle; require fresh passenger approval |
| Driver changes after passenger approval | Old approval cannot authorize new vehicle |
| Passenger cancels while approval pending | Follow existing cancellation rules; retain approval history |
| Driver attempts trip start without approval | Reject server-side; booking remains not started |
| Wrong passenger attempts approval | Reject authorization |
| Wrong driver attempts trip start | Reject authorization |
| Vehicle becomes inactive/unapproved before start | Block start and require revalidation/reassignment |
| Duplicate approval request | Idempotent response; no duplicate active approval cycle |
| Concurrent approval and vehicle replacement | Serialize; only the current booking/vehicle pair may be approved |
| Booking is already completed/cancelled | Reject new approval or assignment mutation |

The existing booking status enum should not be expanded casually. Approval is a separate workflow state; keep booking lifecycle and vehicle-consent lifecycle distinct unless a tested migration proves otherwise.

## 5. Acceptance test matrix

All tests must be executed against a disposable restored Supabase environment with realistic separate passenger, driver and admin accounts. A SQL-only test is insufficient for RLS and Auth behavior.

| ID | Scenario | Expected result |
|---|---|---|
| VA-01 | Passenger opens assigned booking | Exact booking-bound vehicle details are shown |
| VA-02 | Passenger approves matching vehicle | Approval stored against correct booking + vehicle + passenger |
| VA-03 | Passenger rejects vehicle | Rejection and reason stored; trip cannot start |
| VA-04 | Passenger A attempts to approve Passenger B's booking | Denied; no state change |
| VA-05 | Unassigned driver attempts to start booking | Denied |
| VA-06 | Assigned driver starts before passenger approval | Denied server-side |
| VA-07 | Assigned driver starts after approval | Allowed only if same vehicle and driver remain assigned and eligible |
| VA-08 | Driver changes vehicle after approval | Previous approval superseded; new approval required |
| VA-09 | Vehicle belongs to another driver | Assignment rejected |
| VA-10 | Vehicle is inactive or unapproved | Assignment/start rejected |
| VA-11 | Vehicle identity fields change after approval | Snapshot/version mismatch invalidates approval or requires new approval |
| VA-12 | Two simultaneous start requests | Only valid transition succeeds once |
| VA-13 | Vehicle replacement races with trip start | Transaction/locking prevents stale approval from authorizing start |
| VA-14 | Duplicate passenger approval request | Idempotent; no duplicate active decision |
| VA-15 | Passenger refreshes or signs in on another device | Current approval state is recovered from server |
| VA-16 | Rejected vehicle replaced with another | New vehicle shown and separately approved |
| VA-17 | Booking cancelled/completed | Approval actions no longer mutate the booking |
| VA-18 | Passenger tries to read another booking's approval history | Denied by authorization/RLS |
| VA-19 | Public/unauthenticated caller attempts approval RPC | Denied |
| VA-20 | Vehicle photo URL points to private driver identity document | Never exposed; only approved vehicle exterior image is available |
| VA-21 | Realtime notification is delayed or missed | Refresh/poll retrieves authoritative server state; no unsafe start |
| VA-22 | Old frontend client calls legacy trip-start RPC | Backend still enforces approval; legacy caller cannot bypass the gate |
| VA-23 | RPC error/timeout after approval click | UI shows pending/unknown and refreshes server state; never claims approval until confirmed |
| VA-24 | Admin review of a mismatch | Access controlled and audit history retained |

## 6. Frontend behavior requirements

- Show a blocking approval panel before pickup/trip start.
- The driver can mark arrival, but cannot start the trip until the passenger approval is confirmed by the server.
- If the passenger rejects, show a clear next step without pressuring the passenger to accept.
- A vehicle change must visibly alert the passenger and reset approval.
- Do not rely on client-side state, local storage, hidden form fields, or a disabled button as proof of consent.
- Handle slow network/realtime disconnection safely: server state wins; unknown state is not approval.
- Provide accessible text labels and clear plate/colour display, not colour alone.

## 7. Migration and release safety

Before any implementation migration:
1. Complete full database, Auth and Storage backups, including Storage object bytes.
2. Restore those backups into a disposable environment and prove the restore.
3. Confirm the actual migration execution role.
4. Reconcile the migration against all 39 hosted migration sources already restored to source control.
5. Preserve existing booking insert contracts and pending bookings.
6. Add booking-bound vehicle linkage, approval history, constraints, indexes, RLS and guarded RPCs as one reviewed migration package.
7. Update every frontend caller and any server-side function that reads or changes booking assignment/status.
8. Run the acceptance matrix above plus existing booking, cancellation, payment, dispatch and realtime regressions.
9. Review schema and security advisors after the isolated migration.
10. Only then prepare a separate production release proposal and obtain explicit approval.

No schema change should be applied to production from this document.

## 8. Explicit non-goals

This contract does not:
- claim that vehicle approval is implemented;
- approve or verify any real driver or vehicle;
- create a vehicle-photo bucket or change Storage policies;
- alter booking statuses or existing customer/driver RPCs;
- deploy frontend changes;
- change production data, secrets, Auth, payments, or RLS.

## 9. Release-blocking conditions

Do not launch the vehicle-approval feature if any of the following is true:
- driver can start through any legacy RPC without server-side approval;
- the passenger's approval is not tied to the exact vehicle and driver assignment;
- vehicle replacement does not reset approval;
- approval history can be overwritten or forged by the driver;
- cross-user approval/read attempts succeed;
- the passenger sees private identity documents;
- concurrency tests permit stale approval to authorize trip start;
- restore and rollback have not been proven in an isolated environment.
