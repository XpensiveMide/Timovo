# TIMOVO — Booking Validation, Trigger Order and Notification Failure Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project reviewed:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of live PostgreSQL function definitions, trigger definitions and service-area data. No SQL writes, migrations, deployments, or production configuration changes were made.

## Executive summary

The database currently has two separate BEFORE INSERT triggers on `public.bookings` that both validate the requested location, but they enforce different predicates. PostgreSQL runs same-event, same-timing triggers alphabetically by trigger name. The resulting combined validation is not a single canonical check for an active state/city pair.

The driver-offer validation and offer-acceptance function are more consistent: both require an active Nigerian service-city row matching the booking's state and city. Booking insertion should use that same canonical rule.

The notification triggers also perform notification inserts synchronously in the same transaction as booking status changes and driver-offer creation. If a notification insert raises an error, the originating transaction can fail too. This is a reliability coupling, not proof that a failure has occurred.

## Verified database evidence

### 1. Two booking-location BEFORE INSERT triggers

The live `bookings` table has both:

- `validate_booking_location_before_insert` → `validate_booking_location()`
- `validate_new_booking_trigger` → `validate_new_booking()`

Both are BEFORE INSERT triggers. PostgreSQL orders triggers of the same kind alphabetically by trigger name, so `validate_booking_location_before_insert` runs before `validate_new_booking_trigger`.

The first function checks that:
- state is nonblank;
- a row exists for the exact state and city;
- country is Nigeria.

It does **not** require `is_active = true`.

The second function checks that:
- the authenticated user owns the booking;
- some active service-city row has the requested city name.

It does **not** match state or country in that active-row check.

Together, these checks do not express the intended single predicate: exact Nigerian state + city + active status. They are also duplicated validation paths that can drift independently.

A read-only check for duplicate Nigerian city names currently returned no rows. That reduces the chance of a present-day cross-state name collision, but it does not correct the predicate or prevent future configuration drift.

### 2. Driver offer checks use the stronger location predicate

The live `validate_driver_offer()` function checks:
- approved driver status;
- driver availability;
- driver's operating state and city matching the booking;
- booking still pending;
- booking not owned by the driver;
- exact matching Nigerian service-city row with `is_active = true`.

The live `customer_accept_driver_offer(p_offer_id)` function repeats the key driver and active-area checks before assigning the driver and accepting the offer.

This creates an avoidable mismatch: booking creation does not share the same canonical active-area rule that later driver offer and acceptance paths enforce.

### 3. Notification inserts are synchronous trigger work

Verified triggers:
- `trg_notify_booking_status_change` AFTER UPDATE OF status on `bookings`;
- `trg_notify_new_driver_offer` AFTER INSERT on `driver_offers`.

Their functions insert rows into `public.notifications` during the originating database transaction. PostgreSQL trigger work is transactional. If a notification insert fails and the error is not caught, the booking status update or driver-offer insert can be rolled back with it.

This is a resilience concern because notification delivery should not be able to prevent the core trip state transition. It is not evidence that notification failures have already happened.

## Recommended correction design

### A. One canonical active-area validator

Before changing production, design and test one reusable predicate or validator that requires all of the following:
1. nonblank state and city;
2. `country = 'Nigeria'`;
3. exact normalized state and city match;
4. `is_active = true`.

Use the same rule for:
- booking creation;
- driver operating-area selection (which should not allow a driver to select an inactive area);
- driver offer submission;
- offer acceptance;
- any future USSD, SMS, IVR, AI-assisted, or agent-assisted booking channel.

Avoid a city-only active lookup. Normalize values consistently (for example, trim whitespace and use case-insensitive comparison) and consider a canonical service-area ID as the long-term identifier rather than trusting free-text city/state pairs.

### B. Simplify booking INSERT trigger ownership

Avoid two independent BEFORE INSERT triggers validating overlapping location rules. In an isolated test database:
- consolidate booking ownership and active-area validation into a clearly owned validation path, or
- retain separate triggers only if their responsibilities are deliberately non-overlapping and documented.

Preserve the current authenticated-customer ownership rule. Do not weaken `auth.uid()` enforcement or allow anonymous clients to insert bookings.

### C. Decouple notifications from trip-state writes

Preferred design:
- write a durable notification/outbox event as part of the core transaction;
- process delivery asynchronously with retry, idempotency and dead-letter handling;
- ensure a downstream notification delivery failure cannot reverse an accepted booking or driver offer.

If a full outbox is deferred, at minimum make the notification trigger's failure policy explicit and test it. Do not silently swallow errors without an observable retry/alert path, because that can lose notifications invisibly.

### D. Regression tests required before release

Run only in an isolated test database with synthetic users and data.

| Test | Expected result |
|---|---|
| Active exact Nigerian state/city | Booking accepted for validation |
| Inactive exact Nigerian state/city | Booking rejected |
| City active only in a different state | Booking rejected |
| Same city text with wrong state | Booking rejected |
| Non-Nigerian service-area row | Booking rejected |
| Blank state or city | Booking rejected |
| Driver offers from inactive area | Offer rejected |
| Area deactivated after booking creation, before offer | Offer rejected |
| Notification insert deliberately fails | Core booking/offer transaction still commits only if durable outbox design supports it |
| Duplicate notification event delivery | No duplicate user-visible notification |

The notification-failure test must validate the selected outbox/retry architecture rather than assume an unhandled trigger exception can be ignored safely.

## Safety and rollout boundary

- This review was read-only.
- No live database objects or rows were changed.
- No Auth, Storage, payment, or Edge Function changes were made.
- No production deployment was triggered.
- Do not apply the proposed SQL to the live project until a restorable backup and isolated test environment are available.
- Supabase Free currently has no configured development branch for this project; creating a paid/usage-billed branch is not assumed or authorized here.

## Next recommended work

Prepare a reviewed migration proposal and SQL regression-test script for an isolated database. Keep it as a proposal until a backup/restore path and test environment exist. In parallel, inspect the vehicle-to-booking relationship and define the booking-bound vehicle confirmation contract; do not change live vehicle assignment yet.
