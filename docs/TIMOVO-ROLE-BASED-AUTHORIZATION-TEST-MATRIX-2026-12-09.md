# TIMOVO Role-Based Authorization Test Matrix
**Date:** 2026-12-09  
**Status:** Test design only — NOT executed  
**Target branch:** `feature/timovo-live-trip-map`

## Purpose and safety boundary

Define repeatable authorization tests for TIMOVO passengers, drivers, administrators and anonymous visitors before any production permission or application changes.

This document is a test plan, not evidence that the controls pass. No tests in this matrix have been run against production users, bookings, messages, locations or verification records. Do not use real customer accounts or real trip records. Do not change production RLS policies, grants, functions, Edge Functions or data as part of this plan.

The Supabase project currently has no verified isolated staging environment. Until a separate safe test environment is available at no cost, execution remains blocked. Do not create a paid project, enable paid infrastructure, or copy production personal data into a test environment.

## Test identities and fixtures

Create synthetic identities only in an isolated test project:
- **ANON:** no authenticated session.
- **PASSENGER_A / PASSENGER_B:** two unrelated passenger accounts.
- **DRIVER_A / DRIVER_B:** two unrelated driver accounts.
- **DRIVER_PENDING:** driver whose verification is pending or rejected.
- **ADMIN:** explicitly allow-listed administrator.
- **NON_ADMIN:** ordinary authenticated account with no admin role.

Synthetic fixtures should include:
- One active service city and one inactive service city.
- One pending booking owned by PASSENGER_A and one by PASSENGER_B.
- One active trip assigned to DRIVER_A and PASSENGER_A.
- One completed trip with the same participants.
- One unrelated trip assigned to DRIVER_B.
- Approved, pending, rejected and unavailable driver states.
- Two vehicles with distinct make/model, colour and registration values.

Use generated identifiers and fake contact details. Never copy production names, phone numbers, email addresses, precise location history, messages, verification documents or payment data.

## Authorization matrix

| ID | Actor | Attempt | Expected result |
|---|---|---|---|
| AUTH-01 | ANON | Call every RPC intended only for signed-in users | Denied; no private data or state change |
| AUTH-02 | PASSENGER_B | Read or mutate PASSENGER_A's booking | Denied; no data leakage |
| AUTH-03 | PASSENGER_B | Cancel, edit or accept an offer on PASSENGER_A's booking | Denied; booking unchanged |
| AUTH-04 | DRIVER_B | Update status, location or trip details for DRIVER_A's assigned trip | Denied; no state change |
| AUTH-05 | NON_ADMIN | Approve/reject a driver or change verification status | Denied |
| AUTH-06 | NON_ADMIN | Activate/deactivate a service city or change platform-wide settings | Denied |
| AUTH-07 | NON_ADMIN | Review, resolve or access another user's safety report outside permitted participant scope | Denied |
| AUTH-08 | DRIVER_PENDING | Go online, submit an offer or accept an assignment | Denied until approval requirements are met |
| AUTH-09 | Approved but unavailable driver | Offer on or accept a booking | Denied while unavailable |
| AUTH-10 | Approved available DRIVER_A | Offer on an eligible pending booking in an active service area | Allowed |
| AUTH-11 | DRIVER_A | Offer on a booking in an inactive or unsupported service area | Denied |
| AUTH-12 | DRIVER_A | Offer on a cancelled, completed or already assigned booking | Denied |
| AUTH-13 | PASSENGER_A | View private details for an unrelated trip | Denied |
| AUTH-14 | DRIVER_A | View private details for a trip not assigned to them | Denied |
| AUTH-15 | Trip participant | Send trip message during an active trip | Allowed only to the assigned passenger/driver participants |
| AUTH-16 | Unrelated user | Read or send messages in another trip | Denied |
| AUTH-17 | Assigned DRIVER_A | Publish location for their active trip | Allowed subject to active assignment |
| AUTH-18 | DRIVER_B or unrelated user | Publish location for DRIVER_A's trip | Denied |
| AUTH-19 | Passenger/driver participant | Access counterpart live location | Allowed only for the active trip and defined sharing period |
| AUTH-20 | Former participant | Access live location after trip completion/cancellation or expiry | Denied after the documented retention window |
| AUTH-21 | PASSENGER_A | Submit review for a completed trip they participated in | Allowed once, subject to review rules |
| AUTH-22 | Unrelated user or non-participant | Review a trip they did not participate in | Denied |
| AUTH-23 | Participant | Submit a safety report for their trip | Allowed |
| AUTH-24 | Unrelated user | Read another trip's private safety report | Denied unless authorized staff workflow permits it |
| AUTH-25 | ADMIN | Perform documented admin review actions | Allowed and auditable |
| AUTH-26 | Any actor | Attempt to change their own role or add themselves to admin allow-list | Denied |
| AUTH-27 | Passenger | Confirm assigned vehicle details before pickup | Returned vehicle must match the assigned driver's approved vehicle |
| AUTH-28 | Driver | Substitute another vehicle after passenger confirmation without re-approval | Denied or requires explicit passenger re-confirmation and audit trail |
| AUTH-29 | Any actor | Supply malformed IDs, invalid status transitions or another user's identifiers to RPC inputs | Rejected safely; no data leak or partial mutation |
| AUTH-30 | Any actor | Replay the same state-changing request | Idempotent or rejected; no duplicate offer, review, payment attempt or trip transition |

## Required evidence for each test

Record:
1. Test ID and date.
2. Synthetic actor role and fixture IDs (never credentials).
3. Exact operation and sanitized request shape.
4. Expected outcome and actual outcome.
5. Database state before and after, using only synthetic records.
6. Relevant application/API response and sanitized logs.
7. Pass/fail/blocked, reviewer and defect reference.

A denied request must not reveal whether another user's private record exists. Confirm that no partial write occurred after a denied request.

## Special checks

### Booking and trip ownership
- Authorization must be checked server-side, not only by hiding buttons in the app.
- Verify ownership and assignment at the time of each state-changing operation.
- Validate allowed state transitions and prevent race conditions from producing two drivers for one booking.

### Driver eligibility and service areas
- Check verification approval, availability, service-city activation and booking eligibility server-side.
- A driver must not bypass eligibility by calling an RPC directly.

### Messages and location privacy
- Only current trip participants should access trip-specific messages and live location.
- Define and test when sharing starts and stops, retention duration, and deletion behavior.
- Do not expose exact coordinates to unrelated users or third-party map services unnecessarily.

### Vehicle identity
- Return the exact vehicle assigned to the booking, not merely a driver's default vehicle.
- Passenger confirmation must be bound to that booking and vehicle.
- Any vehicle substitution must trigger a fresh confirmation and audit record.

### Administrator controls
- Admin authorization must be enforced server-side using a trusted allow-list or equivalent protected role system.
- Ordinary users must not be able to grant themselves admin access or invoke privileged review actions.

## Execution gates

1. Obtain a verified backup and demonstrate a successful restore before risky changes.
2. Establish an isolated test environment without paid upgrades and without copying production personal data.
3. Confirm schema, RPC signatures and RLS policies in that environment.
4. Run this matrix using synthetic accounts and fixtures.
5. Fix failures in a feature branch; add regression tests.
6. Re-run the complete matrix and record evidence.
7. Review privacy, abuse prevention, audit logging and rollback.
8. Only then consider a separately approved production change and deployment.

## Current status

- Matrix authored: **yes**.
- Tests executed: **no**.
- Isolated test environment verified: **no**.
- Full database/Auth/Storage backup: **not yet completed**.
- Restore test: **not yet completed**.
- Production permissions or data changed by this document: **no**.

**Release rule:** Any failed or untested critical authorization case blocks launch of the affected feature. Documentation is not a substitute for executed evidence.
