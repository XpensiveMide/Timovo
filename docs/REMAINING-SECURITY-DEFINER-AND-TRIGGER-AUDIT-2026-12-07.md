# TIMOVO — Remaining SECURITY DEFINER Function and Trigger Audit

**Date:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of all public-schema SECURITY DEFINER routines, function EXECUTE privileges, function search_path settings, and public-table trigger attachments. This report complements the earlier selected-function review.  
**Change status:** No database functions, privileges, triggers, rows or policies were changed.

## Executive summary

The live database contains **28 public-schema SECURITY DEFINER functions**. The inspection found:
- No anonymous-role EXECUTE grants on the 28 routines.
- 17 routines are executable by the authenticated role; these are application RPCs and are expected to enforce their own caller authorization.
- The remaining 11 are trigger/event functions and are not directly executable by anon or authenticated roles.
- All 28 have an explicit function-level `search_path` setting, either an empty search path (forcing schema-qualified references) or `pg_catalog`.
- The inspected trigger functions are attached to expected booking, driver, offer, location, document, message, review and safety-report events.

These are positive controls, but they do not establish that every business rule is complete. Several known gaps remain around vehicle-to-booking binding, one-active-trip enforcement, account restrictions, safety-report workflow and immutable admin review history.

## 1. Inventory and privilege results

The catalog query enumerated 28 functions with `prosecdef=true` in schema `public`.

- `anon`: EXECUTE false for every inspected function.
- `authenticated`: EXECUTE true for 17 application RPCs.
- Trigger-only functions: EXECUTE false for anon and authenticated.
- Function configuration: all 28 have an explicit `search_path` setting. Most use an empty path; selected internal trigger routines use `pg_catalog`.

The application RPCs rely on internal authorization checks, typically `auth.uid()`, booking ownership/assignment checks, or membership in `public.admin_users`. Authenticated EXECUTE by itself is not a defect when the function correctly authorizes every request.

## 2. Positive controls confirmed

### Administrative actions
- Driver verification approval/rejection checks that the caller is in `admin_users`.
- Approval requires the four required driver document categories to be approved and at least one vehicle row to exist.
- Service-city activation/deactivation checks admin membership; deactivation takes drivers in that area offline.
- Safety-report review checks admin membership and limits status values to the supported set.

### Passenger and driver trip actions
- Offer acceptance checks that the caller owns the booking, locks the booking/driver/offer, and verifies driver approval, availability and operating area.
- Passenger cancellation checks booking ownership and the permitted pending/assigned pre-start states.
- Driver cancellation checks the assigned driver identity and permits cancellation only before trip start.
- Driver trip status updates check assignment and enforce accepted → arrived → in_progress → completed progression.
- Trip reviews and safety reports check that the caller is a participant in the relevant completed/assigned trip and validate inputs.

### Location and notification triggers
- Driver location writes verify the caller is the driver, the driver is approved, and the location belongs to an active assigned trip.
- Completed/cancelled trips trigger removal of the associated driver-location row.
- Notification trigger functions are not directly executable by ordinary API roles and are invoked through table triggers.

## 3. Outstanding business-rule and authorization gaps

### P0 — Exact approved vehicle is not bound to the accepted booking
Offer acceptance assigns a driver but does not persist a selected, approved vehicle ID on the booking. The assigned-driver-details function retrieves the driver's most recently created vehicle, rather than the vehicle approved and committed to that specific trip. Driver approval requires at least one vehicle row but does not prove that the particular vehicle displayed to the passenger has been reviewed and approved.

**Required repair:** introduce a vehicle-specific review state and immutable `booking.vehicle_id` (or equivalent trip vehicle snapshot). The offer must identify the exact approved vehicle; acceptance must lock and persist it; passenger details must return that exact snapshot, including colour, make/model, type and plate. Do not infer a vehicle from the driver's latest record.

### P0 — No database-enforced one-active-trip-per-driver invariant
The inspected acceptance routine checks availability and locks the selected driver, but the review did not establish a unique constraint or equivalent database invariant preventing the same driver from being assigned to two active bookings through every possible write path.

**Required repair:** implement a database-enforced invariant for one active trip per driver and make all assignment paths use it. Include concurrency tests with simultaneous offer acceptance.

### P1 — Driver can be marked available without active-trip exclusion
The availability routine verifies approved driver, registered vehicle and active service city, but does not itself reject going online while an active assigned trip exists. This is a known state-integrity gap.

**Required repair:** prevent `is_available=true` whenever an accepted/arrived/in-progress trip exists, using a transaction-safe server-side check and invariant.

### P1 — Safety-report workflow has no strict transition graph or immutable review history
The admin review function validates allowed status names and admin membership, but it does not enforce a strict transition graph, require a meaningful resolution/dismissal reason, or append a separate immutable audit event for every review change.

**Required repair:** define explicit transitions (open → under_review → resolved/dismissed), required reason fields, reviewer identity, timestamps, and append-only admin review events. Restrict edits after closure except through a documented reopen workflow.

### P1 — Account restriction/appeal checks are not part of trip RPCs
The reviewed driver and booking routines do not show a unified account restriction/suspension/appeal check. The existing driver verification state is not a complete user misconduct or safety restriction model.

**Required repair:** add an authoritative account eligibility/restriction state and enforce it consistently in booking creation, offers, offer acceptance, availability, messaging and trip transitions. Include notice, reason, expiry/review and an appeal path; emergency protective restrictions need a controlled exception process.

### P2 — Admin review notification does not equal staffed response
The safety-report trigger and review routine create in-app notifications. This does not prove an administrator has received, acknowledged or acted on an urgent report.

**Required repair:** distinguish received, queued, delivered, acknowledged and resolved states. Do not claim that a response team has been notified unless an actual monitored escalation channel confirms delivery and acknowledgement.

### P2 — Driver service-area/vehicle-arrangement changes need lifecycle rules
The self-service routines update only the caller's driver row and take a driver offline when the service area is changed. Availability checks later require an active city. However, the service-area setter accepts a valid but inactive city, and the vehicle-arrangement setter does not establish any actual vehicle ownership/permission or vehicle-level approval.

**Required repair:** keep the driver offline until the new area is active and the selected vehicle arrangement and exact vehicle have passed their respective verification requirements.

## 4. Trigger attachment review

The inspected non-internal public-table triggers include:
- Booking: protected-record guard, status notification, completed-trip location cleanup and booking-location validation.
- Driver offers: offer validation and customer notification.
- Drivers: sensitive-field protection.
- Driver locations: active assigned-trip ownership validation.
- Driver verification documents: review-status notification.
- Profiles: role/system-field protection and updated-at maintenance.
- Trip messages: counterpart notification.
- Trip reviews: review notification.
- Trip safety reports: report-received and admin notification.

All inspected SECURITY DEFINER trigger functions use an explicit empty search path or `pg_catalog`. This is a positive hardening measure; schema-qualified table references remain important for functions with an empty search path.

## 5. Safe implementation order

1. Complete Phase 0 full database and Storage backup, recover migration provenance and rehearse restore in isolation.
2. Design the exact vehicle approval and immutable trip-vehicle snapshot model.
3. Add and test the one-active-trip-per-driver database invariant under concurrency.
4. Enforce active-trip exclusion in driver availability.
5. Implement account restrictions with fair review/appeal controls.
6. Add append-only safety-report/admin review history and operational escalation.
7. Test every RPC with passenger A, passenger B, driver A, driver B, unapproved driver and admin test accounts.
8. Re-run function privilege/search_path and trigger audits after changes.

## Stop gates

- No SECURITY DEFINER routine, trigger, grant, policy or database row was changed.
- No destructive or unauthorized RPC test was run.
- Catalog inspection cannot prove that all possible client write paths are blocked; test with isolated synthetic accounts after a trusted backup/restore.
- Production migrations and dispatch activation remain blocked until Phase 0 is complete and the P0 invariants are implemented and tested.

## Conclusion

**Status: Good baseline privilege isolation; critical dispatch invariants still outstanding.** No anonymous EXECUTE exposure was found among the 28 inspected public SECURITY DEFINER functions, and explicit search_path settings are present. The most important remaining risks are exact approved-vehicle binding and database-enforced one-active-trip-per-driver, followed by account restrictions and safety-report auditability.
