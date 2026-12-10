# TIMOVO — Role-Based Authorization Test Matrix
Date: 2026-12-10
Repository: XpensiveMide/Timovo
Target branch: feature/timovo-live-trip-map

## Purpose and safety boundary

This document defines the authorization tests required before a controlled TIMOVO pilot. It is a test plan, not evidence that the tests have passed. No tests in this document have been executed.

**Production safety:** Do not run destructive, mutating, or cross-account tests against the live Supabase project or real bookings. Do not create fake records in production. Execute only in a separate isolated test project or a disposable local Supabase environment with synthetic identities and data. If a separate environment cannot be provisioned at zero cost, keep the tests blocked; do not upgrade a paid plan or use production as a substitute.

Preserve all existing accounts, profiles, bookings, messages, verification records, and database data. Do not bulk-revoke grants, rewrite SECURITY DEFINER functions, or change RLS policies merely to make a test pass.

## Known baseline from read-only review

- The public application schema contains 15 tables, all with RLS enabled.
- 28 public SECURITY DEFINER functions were reviewed.
- 17 of those functions have EXECUTE permission for authenticated users.
- 0 of those functions have EXECUTE permission for anon.
- 11 are not callable by anon or authenticated roles and appear service-role/trigger-oriented.
- Function definitions showed a range of checks involving auth.uid(), admin_users, booking ownership, trip participation, and input validation.
- The exact authorization behavior still requires isolated behavioral testing.
- No test outcomes are asserted by this document.

## Test identities and fixtures

Create synthetic identities only in the isolated environment:

- P-A: passenger A.
- P-B: unrelated passenger B.
- D-A: approved, active driver A.
- D-B: unrelated approved driver B.
- D-P: driver pending verification.
- D-S: suspended or unavailable driver.
- ADM: authorized administrator.
- U: authenticated ordinary user with no driver/admin privileges.
- ANON: unauthenticated client.

Create synthetic fixtures:
- Booking A owned by P-A and assigned to D-A.
- Booking B owned by P-B and assigned to D-B.
- One pending, unassigned booking in an enabled test service area.
- One booking in a disabled service area.
- One completed booking for review tests.
- Driver A's approved vehicle and a different unapproved vehicle.
- Synthetic messages, location updates, safety reports, and reviews linked only to these fixtures.

Never reuse real users, phone numbers, vehicle plates, payment credentials, or customer records.

## Authorization test cases

| ID | Actor | Attempt / expected control | Expected result |
|---|---|---|---|
| AUTH-001 | ANON | Call every client-exposed privileged RPC | Denied; no privileged operation or data disclosure |
| AUTH-002 | U | Read or change another user's profile/private fields | Denied; only explicitly public profile fields may be visible |
| AUTH-003 | P-A | Read, cancel, modify, or accept Booking B | Denied; Booking B remains unchanged |
| AUTH-004 | P-B | Read, cancel, modify, or accept Booking A | Denied; Booking A remains unchanged |
| AUTH-005 | D-A | Change trip status, assignment, or details for Booking B | Denied; Booking B remains unchanged |
| AUTH-006 | D-B | Change trip status, assignment, or details for Booking A | Denied; Booking A remains unchanged |
| AUTH-007 | U | Approve, reject, suspend, or verify a driver | Denied; verification state unchanged |
| AUTH-008 | D-P | Go online, receive eligible offers, or accept a trip before approval | Denied |
| AUTH-009 | D-S | Go online or accept a trip while suspended/unavailable | Denied |
| AUTH-010 | D-A | Offer on a pending booking in a disabled service area | Denied |
| AUTH-011 | D-A | Offer on a pending booking outside the driver's enabled/eligible service area | Denied |
| AUTH-012 | D-A | Offer on an already assigned, cancelled, or otherwise ineligible booking | Denied |
| AUTH-013 | ADM | Perform an explicitly authorized admin action | Allowed and auditable, subject to the action's intended rules |
| AUTH-014 | U | Activate/disable service cities or review safety reports | Denied |
| AUTH-015 | P-A | Read messages or trip updates belonging only to Booking B | Denied |
| AUTH-016 | D-A | Read messages or trip updates belonging only to Booking B | Denied |
| AUTH-017 | Non-participant | Read trip-specific counterpart contact details or precise live location | Denied |
| AUTH-018 | D-B | Publish a location update for Booking A | Denied |
| AUTH-019 | D-A | Publish location for Booking A when it is not an active assigned trip | Denied |
| AUTH-020 | P-A | Send trip message to a booking where P-A is not a participant | Denied |
| AUTH-021 | D-A | Send trip message to a booking where D-A is not a participant | Denied |
| AUTH-022 | P-A / D-A | Access allowed trip communication during their active assigned booking | Allowed only for the two authorized participants and within intended trip state |
| AUTH-023 | P-A | Submit a review for a trip P-A did not take or before completion | Denied |
| AUTH-024 | D-A | Submit a review for a trip not assigned to D-A or not completed | Denied |
| AUTH-025 | Non-participant | View or alter another trip's safety report | Denied, except narrowly authorized admin review |
| AUTH-026 | U | Delete/truncate sensitive location, messages, verification, review, or safety-report data outside permitted ownership rules | Denied |
| AUTH-027 | D-A | Return vehicle details for Booking A | Passenger-facing result matches the vehicle approved for D-A and assigned to Booking A |
| AUTH-028 | D-A | Substitute an unapproved vehicle or alter plate/vehicle identity after assignment | Denied or requires the documented re-verification and passenger re-approval flow |
| AUTH-029 | ADM | Review/resolve a safety report | Allowed only for an authorized admin; action and actor are auditable |
| AUTH-030 | Any role | Submit malformed IDs, another user's IDs, invalid state transitions, or oversized/untrusted input | Rejected safely; no cross-account side effects |

## Required verification evidence

For each case, record:
1. Test ID and date.
2. Environment identifier (never credentials).
3. Synthetic actor role and fixture IDs.
4. Exact RPC/API or UI operation exercised.
5. Expected result and actual result.
6. Database state before and after, using only synthetic records.
7. Relevant sanitized logs or screenshots.
8. Pass/fail/blocked status and reviewer.

A test is not a pass merely because the UI hides a button. Verify server-side denial and confirm that the protected record did not change.

## Acceptance criteria

- All unauthorized cross-account reads and writes are denied server-side.
- Anonymous clients cannot execute privileged operations.
- Admin-only actions require an authenticated, authorized admin.
- Driver eligibility, verification, service-area, availability, and booking-state rules are enforced server-side.
- Trip messages and precise location are restricted to the correct active trip participants.
- Vehicle identity shown to the passenger is bound to the approved vehicle assigned to that booking.
- Denied requests do not leak private data or partially mutate records.
- Security-relevant admin actions are auditable.
- No unresolved critical/high authorization failures remain before pilot approval.

## Blockers and non-claims

- This matrix has not been executed.
- No isolated test project or disposable local environment has been confirmed as available.
- No production database, permissions, users, bookings, or storage records were changed to create this plan.
- Passing this matrix alone would not establish payment reconciliation, emergency response readiness, privacy retention compliance, or overall production readiness.
- Do not claim TIMOVO is secure or launch-ready until the tests are executed, evidence is reviewed, and the backup/restore gate is satisfied.

## Next safe step

Use the exact function signatures and authorization branches from the reviewed source to map each case to its corresponding RPC/API. Then execute the cases only in an isolated zero-cost environment. If that environment is unavailable, retain this as a blocked pre-launch gate.
