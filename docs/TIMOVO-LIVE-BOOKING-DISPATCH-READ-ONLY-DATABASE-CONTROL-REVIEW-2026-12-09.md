# TIMOVO LIVE BOOKING AND DISPATCH — READ-ONLY DATABASE CONTROL REVIEW
**Date:** 9 December 2026  
**Status:** Read-only review; no database changes  
**Project:** xgtqeoeuxlvqwyqyolki  
**Repository:** XpensiveMide/Timovo  
**Branch:** feature/timovo-live-trip-map

## 1. Executive summary

A fresh read-only inspection was performed against the current Supabase project. The review focused on booking validation, driver offers, booking status notifications, safety-report notifications, vehicle identity and Supabase security advisories.

No critical-severity findings were returned by the Supabase project issue scanner during this check. Warning-level findings remain and require review. A scanner result of zero critical findings is not proof that the application is secure or operational.

No SQL migration, table change, policy change, trigger change, function deployment, project setting change or production deployment was performed.

## 2. Current operational data snapshot

The database inspection returned:
- profiles: 1 row;
- drivers: 0 rows;
- vehicles: 0 rows;
- bookings: 0 rows;
- driver_offers: 0 rows;
- service_cities: 37 Nigerian records, with 25 active and 12 inactive;
- 37 distinct state values represented in those records.

These are database configuration/data counts only. A configured active service area does not mean rides are being fulfilled there. With no driver or vehicle records, there is currently no evidence of a real driver supply pool in the inspected database.

The active/inactive service-area configuration should be reconciled against the actual pilot rollout plan. Do not advertise all configured states as operational coverage.

## 3. Supabase security and performance advisories

The current project issue scan returned no critical findings. Warning-level findings included:

### A. Leaked password protection disabled
Supabase Auth's leaked-password protection is disabled. This is a security hardening recommendation. Supabase documentation indicates this control may depend on plan availability; do not upgrade or incur a cost without explicit approval. Continue to enforce strong passwords, secure recovery and rate limits within available controls.

Reference: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection

### B. 17 SECURITY DEFINER functions executable by authenticated users
Supabase flags 17 exposed SECURITY DEFINER routines callable by authenticated users. This is a warning requiring function-by-function review, not an automatic vulnerability.

A sample of seven routines was inspected:
- admin_review_trip_safety_report
- admin_set_driver_verification
- admin_set_service_city_active
- customer_accept_driver_offer
- customer_cancel_pending_booking
- customer_get_assigned_driver_details
- submit_trip_safety_report

The inspected definitions used an empty search_path and explicit caller identity/ownership or admin-membership checks in their function bodies. The three sampled admin routines checked membership in public.admin_users. This is positive evidence for those inspected functions only; it must not be generalized to all 17 without reviewing each definition and its grants.

Recommended next review:
- inspect all 17 functions and every overload;
- verify search_path is pinned safely;
- verify all object references are schema-qualified;
- verify auth.uid() is checked where user context is required;
- verify object-level ownership/role checks, not merely that a user is signed in;
- review input bounds and state-transition constraints;
- verify EXECUTE grants for PUBLIC, anon, authenticated and service_role;
- retain SECURITY DEFINER only where it is required to perform a narrowly authorized operation.

Reference: https://supabase.com/docs/guides/database/database-linter#authenticated-security-definer-function-executable

### C. Four multiple-permissive-policy warnings
The scanner reports multiple permissive SELECT policies for authenticated users on:
- admin_users;
- driver_verification_documents;
- trip_reviews;
- trip_safety_reports.

This may be intentional where admin and owner access are combined, but overlapping permissive policies are OR-combined and can create confusing access behavior or unnecessary policy evaluation. Review the exact USING expressions and confirm the intended union of access. Do not merge or remove policies without proving equivalent access behavior.

Reference: https://supabase.com/docs/guides/database/database-linter#multiple-permissive-policies

## 4. Booking location validation — inconsistent rules

Two BEFORE INSERT triggers are installed on bookings:

### validate_new_booking()
The function:
- requires auth.uid() to be present;
- requires customer_id to match auth.uid();
- checks whether a service_cities row has the same city and is_active = true;
- sets status to pending and driver_id to null.

Its active-area lookup compares city only; it does not compare state in that check.

### validate_booking_location()
The function:
- requires state to be present;
- checks that a Nigerian service_cities row matches both state and city;
- does not check is_active = true in that state+city lookup;
- clears customer_offer.

The driver-offer validation function does check exact state and city and requires the service_cities row to be active.

### Risk and recommendation
The insert-time checks do not express one consistent canonical rule. A booking could pass one trigger's city-only active check and the other trigger's state+city existence check without the latter confirming that the exact state+city row is active. Driver offers later enforce the exact active state+city pair, which may cause a booking to be created but receive no valid driver offers.

A duplicate-city query returned no duplicate Nigerian city names in the current table, which reduces one specific ambiguity but does not fix the inconsistent predicate.

Before changing this, design one canonical validation predicate:
- normalize state and city consistently;
- require an exact state+city+country match;
- require is_active = true;
- use it in booking creation and driver-offer eligibility;
- ensure the frontend service list is sourced from the same active records;
- add regression tests for inactive areas and unsupported state/city combinations.

No live change was made.

## 5. Booking status notification is transaction-coupled

The current AFTER UPDATE status trigger calls notify_booking_status_change().

The function inserts notification rows for the customer and, when assigned, the driver. The inserts run synchronously inside the same database transaction as the booking status update.

Consequences:
- if a notification insert fails, the status update may fail and roll back;
- notification delivery is coupled to the booking transition;
- a future guest booking with no Auth customer ID cannot safely use this trigger unchanged because notifications.user_id is Auth-bound and NOT NULL.

Recommended design:
- add a transactional outbox in a future isolated migration;
- write the outbox event atomically with the booking status transition;
- deliver SMS/USSD/in-app notifications asynchronously;
- retry provider failures without rolling back the booking;
- make delivery idempotent and observable;
- retain a dead-letter and operations alert path.

The new outbox design is documented in the guest-booking migration package. No outbox was created.

## 6. Safety-report notification is also transaction-coupled

The AFTER INSERT trigger notify_new_trip_safety_report() inserts:
1. a notification for the reporter;
2. a notification for every row in admin_users.

If either notification insert fails, safety-report creation may fail with the same transaction. A safety incident report should not be lost merely because an in-app notification write failed.

Recommended future change:
- preserve the report insert as the durable primary record;
- write an outbox event in the same transaction;
- deliver reporter/admin notifications asynchronously;
- alert operations when no administrator recipient exists or delivery is exhausted;
- keep incident status and audit history independent from notification delivery.

This must be designed and tested in an isolated restored database before production consideration.

## 7. Vehicle identity is not bound to a booking

The inspected customer_get_assigned_driver_details(p_booking_id) routine:
- checks that the caller owns the booking;
- requires a driver assignment and an active trip state;
- returns driver profile details;
- retrieves the driver's latest vehicle row ordered by created_at DESC.

It does not retrieve a vehicle ID stored on the booking because the booking is not currently bound to a selected vehicle.

This means the returned vehicle can differ from the exact vehicle the passenger expected if the driver's registered vehicle changes or multiple vehicles exist.

Recommended future model:
- booking-bound vehicle_id;
- approved vehicle record with registration, make/model, colour and photo;
- explicit passenger vehicle confirmation before pickup;
- a reconfirmation and audit event if the vehicle changes;
- driver eligibility rechecked against the selected vehicle;
- no vehicle details disclosed until the correct booking/assignment authorization is met.

Do not treat the current latest-vehicle lookup as proof of booking-specific vehicle identity.

## 8. Driver-offer flow observations

The inspected offer validation function:
- requires authenticated driver identity to match the offer driver_id;
- enforces a minimum fare;
- locks booking then driver in a consistent order;
- checks driver approval, availability and exact operating state/city;
- requires an active service area;
- rejects offers for non-pending bookings and the driver's own booking.

The inspected customer acceptance function:
- requires an authenticated customer;
- locks the booking;
- checks booking ownership and pending/unassigned state;
- checks driver approval, availability and service area;
- locks the offer;
- sets the selected driver and agreed fare;
- rejects competing pending offers;
- marks the driver unavailable.

These are positive controls in the inspected functions. They still need end-to-end regression testing after any future schema change. The existing flow does not solve guest passenger authorization.

## 9. Ordered remediation priorities

1. Preserve the current authenticated passenger/driver flow; do not weaken Auth ownership.
2. Resolve the booking location predicate mismatch in an isolated restored copy.
3. Design and test notification outbox handling for booking status and safety reports.
4. Bind a specific approved vehicle to each assigned booking and require passenger confirmation.
5. Complete a full review of all 17 SECURITY DEFINER functions and grants.
6. Review the four overlapping SELECT policy groups for exact intended access.
7. Address leaked-password protection only within the plan's available controls and without unapproved spend.
8. Populate real driver and approved vehicle supply before claiming ride fulfilment in any city.
9. Keep guest/USSD booking behind the backup-and-restore gate and isolated migration rehearsal.

## 10. Current decision and change log

| Item | Result |
|---|---|
| Supabase issue scan, critical severity | No findings returned |
| Warning-level findings | Present; see above |
| Booking insert city/state/active checks | Inconsistent predicates identified |
| Booking status notifications | Synchronous DB transaction |
| Safety report notifications | Synchronous DB transaction |
| Passenger vehicle binding | Not present; latest vehicle is returned |
| Current drivers and vehicles | 0 and 0 |
| Guest booking endpoints | Not present in current function inventory |
| Production SQL changes | None |
| Edge Function deployments | None |
| Production deployment | None |

**Conclusion:** The existing authenticated booking and offer functions contain useful ownership and eligibility controls, but the booking-area predicate, transaction-coupled notifications and booking-to-vehicle identity need attention. The safe next step is to document and test these fixes against a restored isolated copy, not to edit the live database.
