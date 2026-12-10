# TIMOVO Booking and Trip Authorization Code Review
**Date:** 2026-12-09  
**Status:** Read-only code review; findings not behaviorally tested  
**Target branch:** `feature/timovo-live-trip-map`

## Scope and safety

Reviewed selected public PostgreSQL function definitions and RLS policies for bookings, driver offers, drivers, vehicles, trip messages, driver locations, trip reviews and safety reports in the connected TIMOVO Supabase project.

This review used read-only metadata/definition queries. It did not read customer rows, execute application RPCs as users, change policies/functions/data, deploy code, or test live trips. It is not a penetration test or proof that the app is secure.

## Controls visible in the inspected code

1. **Offer acceptance:** `customer_accept_driver_offer` checks the authenticated customer owns the booking, booking is pending/unassigned, offer is pending, and driver is approved, available and serving the booking's state/city in an active Nigerian service city. It locks booking/driver/offer rows before applying assignment.
2. **Offer creation:** `validate_driver_offer` checks the authenticated user is the driver, fare is at least ₦100, driver is approved and available, operating state/city match, booking is pending and not the driver's own, and the service city is active.
3. **Passenger cancellation:** both pending and assigned cancellation functions check booking ownership and allowed status before changing it.
4. **Driver cancellation/status:** `driver_cancel_assigned_booking` checks the booking is assigned to the caller and is not started. `driver_update_trip_status` checks assignment and enforces accepted → arrived → in_progress → completed transitions.
5. **Availability:** `driver_set_availability` requires approved status, a registered vehicle and an active service area before setting a driver online.
6. **Location writes:** `validate_driver_location_write` checks caller equals the driver ID, driver is approved, and the booking is assigned to that driver and in an active trip state.
7. **Messages:** insert policy requires sender identity and membership in an assigned active trip. Read policy limits messages to booking participants.
8. **Reviews and reports:** review RPC checks completed-trip status and passenger/assigned-driver participation; safety-report RPC checks trip participation and validates category/description. Admin review RPC checks membership in `admin_users`.
9. **Driver approval:** `admin_set_driver_verification` checks admin membership and requires approved identity, driver's licence, vehicle registration and insurance documents, plus at least one registered vehicle.

These are source-code observations only. Runtime behavior still requires synthetic-account tests.

## Findings requiring attention

### FIND-01 — Passenger vehicle details are not bound to the vehicle assigned to the booking
**Priority: High — identity and passenger-safety correctness**

`customer_get_assigned_driver_details(p_booking_id)` correctly verifies that the caller owns the booking and that the booking is in an assigned active state. However, it fetches the driver's most recently created vehicle using `ORDER BY created_at DESC LIMIT 1`, rather than resolving a vehicle ID stored on the booking/assignment. It does not prove that this particular vehicle is the one assigned to this trip, or that its own verification/approval state is valid.

**Risk:** If a driver has multiple vehicles or registers a new vehicle after assignment, the passenger may see details for a different vehicle than the one actually arriving.

**Recommended resolution:** Introduce a booking-bound vehicle reference in a reviewed migration only after backup/restore and schema compatibility checks. At offer acceptance/assignment, bind the approved vehicle selected for that offer. Return only that exact vehicle. If it changes, invalidate the prior passenger confirmation, require fresh confirmation and write an audit event. Verify the vehicle's approval status independently of the driver's status.

**Tests:** AUTH-27 and AUTH-28, with two synthetic vehicles and a vehicle substitution attempt.

### FIND-02 — Service-area selection accepts inactive service-city rows
**Priority: Medium — availability consistency**

`driver_set_service_area` checks that the state/city exists in `service_cities` for Nigeria, but does not require `is_active=true`. It does set the driver unavailable when the area changes. The separate `driver_set_availability` and offer checks do require an active service city.

**Risk:** A driver may save an inactive area as their operating area and receive confusing eligibility behavior, even though going online should later be blocked.

**Recommended resolution:** Decide whether drivers may preselect future/inactive cities. If not, require active status when saving. If preselection is intentional, label the area as unavailable and keep the online/offer server-side checks. Do not change this until product behavior is decided.

**Tests:** AUTH-08 to AUTH-11 for active and inactive service cities.

### FIND-03 — Booking validation is split across two triggers and should be verified as a combined invariant
**Priority: Medium — consistency and regression risk**

`validate_new_booking` checks caller ownership, positive optional fare and an active service city by city name. `validate_booking_location` checks state/city match and Nigeria, but does not check `is_active`. The two functions together appear intended to enforce both rules, but this review did not inspect trigger attachment/order or execute inserts.

**Risk:** If either trigger is detached, altered, or bypassed by another write path, city-only validation could accept a mismatched or inactive location.

**Recommended resolution:** Verify trigger attachment and every booking write path. Consolidate the invariant in a single clearly tested server-side validation path when safe. Ensure it checks the complete state + city + country + active status tuple. Add a regression test for same city name in different states and inactive cities.

**Tests:** AUTH-11 and AUTH-29 plus cross-state duplicate-city fixture.

### FIND-04 — Trip message history remains readable to former participants
**Priority: Low / product-policy decision — retention and privacy**

The `trip_messages` SELECT policy permits the booking's customer or assigned driver to read messages based on participant identity, without requiring the booking to remain active. The INSERT policy does require an active trip.

**Interpretation:** This may be intentional so participants can retain access to their own trip history after completion. It is not evidence of cross-user access.

**Required decision:** Define a retention policy for message history and whether former participants retain access indefinitely, for a limited period, or until deletion. Ensure support/admin access is separately controlled and audited. Do not silently remove historical access without product/legal review.

**Tests:** AUTH-15 and AUTH-16, plus a completed-trip history/retention test.

### FIND-05 — Driver's own location rows remain readable to that driver
**Priority: Low / privacy-retention decision**

The `driver_locations` SELECT policy allows a driver to read rows where `driver_id=auth.uid()`, while assigned passengers can read locations only during accepted/arrived/in-progress states. This is not cross-user exposure in the inspected policy, but the driver's own historical rows may remain accessible after a trip.

**Required decision:** Define location retention and deletion. Test that passengers lose access after the active-trip state ends and that unrelated users cannot read coordinates. Review whether drivers need access to their own historical coordinates at all.

**Tests:** AUTH-17 to AUTH-20 plus synthetic post-trip reads.

## Other important notes

- The RLS policy for `driver_offers` limits reads to the offer's driver or the booking's customer; inserts require `driver_id=auth.uid()`, while the trigger performs the deeper eligibility checks.
- The `drivers` update policy permits a driver to update their own row, but trigger guards protect verification status and sensitive availability changes. This needs negative tests for direct table updates, not just UI tests.
- `vehicles` policies allow drivers to manage and view their own vehicles. The inspected policy set does not itself establish a passenger-facing booking-specific vehicle approval workflow.
- `trip_reviews` read policies expose reviews to the reviewer, reviewee and admins. Review submission is restricted by the RPC to completed-trip participants and duplicate submissions are rejected by a unique-violation handler.
- `trip_safety_reports` read policies expose reports to the reporter and admins; the admin review RPC checks the admin allow-list.

## Recommended next actions (documentation/review only)

1. Resolve FIND-01 as the highest-priority design issue before passenger vehicle-confirmation UI is treated as reliable.
2. Inspect the vehicle schema and any existing booking vehicle reference before proposing a migration.
3. Verify trigger attachments for booking validation and all write paths.
4. Decide retention policy for trip messages and location history.
5. Add these findings to the synthetic authorization test runbook.
6. Execute tests only in an isolated test environment using synthetic accounts and data, after a verified backup and restore.

## Current status

- Read-only code and RLS inspection: **completed for listed scope**.
- Synthetic runtime authorization tests: **not run**.
- Production changes: **none**.
- Database backup and restore: **still outstanding**.
- Launch readiness: **not established**.
