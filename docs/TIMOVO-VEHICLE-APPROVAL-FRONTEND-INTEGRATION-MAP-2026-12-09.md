# TIMOVO — Vehicle Approval Frontend Integration Map

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Inspected source:** `index.html`, blob `436fff15d2cafb3752eaa1acc322595e224e3614`  
**Status:** Read-only caller map and implementation plan. No application code changed.

## 1. Purpose

Translate the existing vehicle-approval contract into exact frontend integration points, so a later implementation changes the correct paths without overlooking legacy trip-start callers.

## 2. Verified current frontend call sites

### Passenger assigned-driver/vehicle card

In `index.html`, function `renderAssignedDriverIdentity(container, bookingId)` begins around line 624.

Current behavior:
- Calls `customer_get_assigned_driver_details(p_booking_id)`.
- Displays verified-driver label, driver name, vehicle make/model/type and plate.
- Shows a `tel:` link when a phone is returned.
- Does not display vehicle colour or vehicle photo.
- Does not bind the displayed vehicle to a booking-specific vehicle ID in the current returned UI contract.
- Has no approve, reject, mismatch-report or replacement-approval controls.

Passenger booking renderer calls this function for bookings with a driver in accepted, arrived or in_progress states around lines 915–916.

### Passenger booking acceptance

Around line 932, the passenger accepts a driver fare using:
`customer_accept_driver_offer(p_offer_id)`.

The UI then reports that the booking is assigned and reloads bookings. The current frontend flow has no visible passenger vehicle-approval step between offer acceptance and driver arrival.

### Driver trip lifecycle

Around lines 1460–1490, the driver active-trip renderer maps:
- accepted → “I've arrived at pickup”;
- arrived → “Start trip”;
- in_progress → “Complete trip”.

All three call the same RPC:
`driver_update_trip_status(p_booking_id, p_next_status)`.

The arrived → in_progress transition is therefore the critical UI action to pair with database-enforced passenger approval. The frontend must not be treated as the security boundary; the RPC must reject trip start unless the current booking-bound vehicle approval is valid.

## 3. Required frontend integration

1. Extend the assigned-identity panel to render the exact assigned vehicle's type, make, model, colour, plate and approved exterior photo.
2. Add a passenger approval state panel with explicit Approve and Reject actions, plus a mismatch/safety-report route.
3. On approval click, call a dedicated authenticated passenger RPC. Show “approved” only after the server confirms success; on timeout/error, reload authoritative server state.
4. When assignment changes, refresh the card and show that a new approval is required. Never retain a stale green/approved state.
5. In the driver active-trip card, retain the arrival action but display a waiting state instead of enabling Start trip until the passenger approval is confirmed.
6. Keep the existing `driver_update_trip_status` call shape if compatibility requires it, but enforce the gate inside the database function/transaction. A client-only guard is insufficient.
7. Ensure every other caller of `driver_update_trip_status` and any alternate trip-start path is inventoried and cannot bypass the server-side gate.
8. Preserve current chat, emergency assistance, safety-report, cancellation, payment and review UI behavior.

## 4. Safe implementation sequence

- First complete and prove database + Auth + Storage backups and restore into an isolated disposable project.
- Add a reviewed migration for booking-bound vehicle identity and immutable approval history.
- Update guarded assignment/approval/trip-start RPCs in the same migration series, preserving legacy callers safely.
- Update `renderAssignedDriverIdentity` and passenger booking rendering.
- Update the driver active-trip card at the arrived → in_progress action.
- Add tests for old clients, direct RPC calls, concurrent vehicle replacement/start, wrong passenger, wrong driver, inactive vehicle and stale approvals.
- Run the full existing booking, cancellation, payment, dispatch, messaging, realtime and review regression suite.
- Review RLS, grants, security advisors and rollback in the isolated environment before any production proposal.

## 5. Compatibility and release blockers

- Do not change production or merge to `main`.
- Do not add a vehicle photo URL from the private driver-document bucket.
- Do not trust a client-supplied vehicle ID, driver ID or approval flag without server-side ownership and eligibility checks.
- Do not silently select the driver's latest vehicle for an existing booking.
- Do not let an older frontend or direct RPC invocation start a trip without current approval.
- Do not claim the feature is implemented until both database enforcement and passenger/driver UI are deployed and tested.

## 6. Verification boundary

This review fetched the current feature-branch `index.html` and inspected the exact functions/callers listed above. It did not modify application code, run browser tests, apply SQL, deploy a preview, or touch production.
