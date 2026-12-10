# TIMOVO GUEST BOOKING — EXISTING DEPENDENCY AND IMPACT MAP
**Date:** 9 December 2026  
**Status:** Read-only dependency review; no code or database changes  
**Branch:** `feature/timovo-live-trip-map`

## 1. Purpose

Map the existing authenticated booking dependencies that must be redesigned before a guest/USSD passenger can use the canonical TIMOVO booking system.

This is a focused impact map based on live schema metadata, RLS policy definitions, and stored function definitions. It is not a complete formal proof of every frontend query or external integration.

## 2. Current booking ownership chain

Current authenticated path:

`auth.users.id → profiles.id → bookings.customer_id`

Important constraints:
- `profiles.id` is a foreign key to `auth.users.id`.
- `bookings.customer_id` is NOT NULL and references `profiles.id`.
- `bookings.cancelled_by` references `auth.users.id`.
- `validate_new_booking()` rejects a null `auth.uid()` and requires `new.customer_id = auth.uid()`.
- The customer INSERT RLS policy requires the authenticated user to own the booking, with pending status and no assigned driver.

**Impact:** a guest principal cannot be added safely by only adding a phone field or changing the frontend. The canonical ownership model, triggers, RLS, functions and related records need a coordinated design.

## 3. RLS dependencies

### `bookings`
- SELECT: customer owner, assigned driver, or an eligible approved/available local driver for pending bookings.
- INSERT: authenticated customer only, with `customer_id = auth.uid()`, pending status and null driver.
- Guest access cannot be added as a broad anon SELECT/INSERT policy. It needs a narrow server-side boundary and booking-scoped authorization.

### `driver_offers`
- SELECT: driver who made the offer or authenticated customer owning the linked booking.
- INSERT: driver identity must equal `auth.uid()`.
- Guest fare review must not grant direct broad access to this table. A narrowly scoped server-side response should expose only the selected offer's necessary fields.

### `profiles`
- SELECT and UPDATE: own profile only for authenticated users.
- Guest contact details should not be placed in a public or broadly readable profile row.

### `notifications`
- SELECT/UPDATE: own `user_id`.
- Guest notifications need a separate delivery/ownership model; do not create a fake Auth user just to satisfy the current notification foreign key.

## 4. Stored function impact inventory

| Function | Current ownership assumption | Required guest design action |
|---|---|---|
| `validate_new_booking()` | Requires authenticated `auth.uid()` to equal customer_id | Preserve for app inserts; introduce a separate server-controlled guest creation path with explicit principal constraint |
| `customer_accept_driver_offer(uuid)` | Requires Auth and booking.customer_id ownership | Add a separate guest decision operation bound to a verified, booking-scoped grant |
| `customer_cancel_pending_booking(uuid,text)` | Requires Auth and customer_id ownership; records cancelled_by Auth UUID | Design guest cancellation principal/audit field without fabricating an Auth user |
| `customer_cancel_assigned_booking(uuid,text)` | Same; only assigned pre-trip states | Same, plus preserve lifecycle/cancellation rules |
| `customer_get_assigned_driver_details(uuid)` | Requires Auth and customer_id ownership | Guest driver/vehicle disclosure only through a booking-scoped, verified status channel |
| `get_trip_counterpart_profile(uuid)` | Requires Auth; expects customer or driver UUID | Decide whether guest passengers receive a restricted counterpart summary without a profiles row |
| `get_trip_counterpart_reputation(uuid)` | Requires Auth; expects profile UUID | Avoid leaking guest contact data; define guest display/reputation policy |
| `submit_trip_review(uuid,int,text)` | Auth user must be a trip participant; reviewer/reviewee are profile UUIDs | Decide whether guest review is allowed and how a verified guest principal is represented |
| `submit_trip_safety_report(uuid,text,text)` | Auth user must be passenger or assigned driver; reporter/reported are UUIDs | Provide a safe guest incident path with auditable guest identity and restricted access |
| `validate_driver_offer()` | Driver Auth identity; checks pending booking and city | Keep driver authentication and eligibility checks unchanged; ensure guest-owned pending bookings are visible only to eligible drivers |
| `driver_cancel_assigned_booking(uuid,text)` | Driver Auth identity | No guest ownership change required, but notifications and audit must still work |
| `notify_booking_status_change()` | Existing notification model is user-ID oriented | Add guest delivery through a protected contact channel without exposing the phone or making SMS delivery a source of truth |

This list is the set of relevant function definitions surfaced by the focused source scan, not a claim that no other functions or frontend queries depend on these columns.

## 5. Foreign-key and record relationships

Existing booking references include:
- `driver_offers.booking_id → bookings.id`
- `trip_messages.booking_id → bookings.id`
- `driver_locations.booking_id → bookings.id`
- `trip_updates.booking_id → bookings.id`
- `notifications.booking_id → bookings.id`
- `trip_payment_attempts.booking_id → bookings.id`
- `trip_reviews.booking_id → bookings.id`
- `trip_safety_reports.booking_id → bookings.id`

Additional identity references:
- `trip_reviews.reviewer_id/reviewee_id` use user/profile identity.
- `trip_safety_reports.reporter_id/reported_user_id` use user/profile identity.
- `notifications.user_id` is user-ID oriented.
- `bookings.cancelled_by` references Auth users.

**Impact:** booking guest ownership can be separated from Auth only if all related features decide how to represent a guest participant. The existence of a booking FK alone does not make messages, reviews, safety reporting, payments or notifications guest-ready.

## 6. Additional safety and privacy dependencies

### Counterpart profile and reputation
Current counterpart functions expect a profile UUID. A guest has no public profile by default. Do not create a shadow profile or expose a phone number simply to make these functions return data.

### Driver and vehicle disclosure
The current assigned-driver function is authenticated-customer-only and returns driver contact plus the latest vehicle record for the driver. A future guest channel must not inherit this broad result blindly. It should return only approved, booking-bound driver and vehicle details after assignment, and vehicle selection must be tied to the booking rather than inferred from a driver's newest vehicle.

### Payments
Payment attempts reference the booking. Guest payment must be assessed separately for payer identity, payment reconciliation, receipt delivery, refund ownership and support recovery. A phone number or USSD session is not payment authorization.

### Safety reports and reviews
Current functions require Auth participation and UUID reviewer/reporter identities. Guest reporting must remain possible through a safe assisted route even if guest reviews are deferred. Do not silently map a guest to a staff account.

## 7. Recommended design boundary

Keep existing authenticated app paths intact. Add a separate, narrowly scoped server-side guest service with:
- a guest principal;
- booking-scoped access grants;
- verified contact challenge;
- provider callback authentication and replay protection;
- idempotent booking creation;
- minimal status/offer responses;
- explicit fare consent;
- a guest cancellation route with audit history;
- secure support and safety escalation.

Do not grant `anon` direct access to `bookings`, `driver_offers`, `profiles`, `notifications` or guest identity tables to make USSD work.

## 8. Implementation gates

Before migration:
1. Inspect frontend booking creation and all client queries referencing `customer_id`, `cancelled_by`, driver offers and notifications.
2. Inspect full trigger definitions and all relevant table grants/RLS.
3. Define guest identity semantics and a booking principal XOR constraint.
4. Decide how payments, reviews, messages, safety reports, support and cancellation are represented for guest passengers.
5. Produce a migration with compatibility and rollback plan.
6. Test in an isolated restored environment.
7. Run app regression tests and guest authorization tests.
8. Only then consider a provider sandbox.

## 9. Current status

This document records a read-only inspection. It does not modify schema, functions, policies, application code, customer data or deployment. Guest booking, USSD, SMS and phone booking are not live. No telecom provider or short code has been selected.
