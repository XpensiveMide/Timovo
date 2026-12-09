# TIMOVO GUEST BOOKING — VERIFIED DATABASE DEPENDENCY MAP
**Date:** 9 December 2026  
**Status:** Read-only schema and routine inspection; no database changes  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Branch:** `feature/timovo-live-trip-map`

## 1. Executive finding

A guest/USSD booking is not a change to one column. The current authenticated customer identity is embedded in booking validation, RLS, offer acceptance, cancellation, notification triggers, messaging, reviews, safety reports, payment attempts and counterpart-profile functions.

**Do not make `bookings.customer_id` nullable in production as a standalone change.** It would not create a secure guest flow and could cause status changes to fail through notification triggers.

## 2. Verified booking and identity constraints

- `profiles.id` is UUID primary key and references `auth.users.id` through `profiles_id_fkey`.
- `bookings.customer_id` is currently NOT NULL and references `profiles.id` through `bookings_customer_id_fkey`.
- `bookings.cancelled_by` references `auth.users.id` through `bookings_cancelled_by_fkey` (ON DELETE SET NULL).
- `validate_new_booking()` rejects when `auth.uid()` is null or `new.customer_id` differs from `auth.uid()`; it sets status to pending and driver_id to null.
- `validate_booking_location()` requires state/city to match a row in `service_cities` and clears `customer_offer`.
- Customer INSERT RLS requires `customer_id = auth.uid()`, pending status and no assigned driver.
- Booking SELECT RLS allows the authenticated customer, assigned driver or eligible approved local driver to read rows.
- No public views were returned by `pg_views` for schema public.

## 3. Exact dependent foreign keys

| Source | Column | Target | Delete behavior |
|---|---|---|---|
| bookings | customer_id | profiles.id | NO ACTION |
| bookings | cancelled_by | auth.users.id | SET NULL |
| bookings | driver_id | drivers.id | NO ACTION |
| driver_offers | booking_id | bookings.id | CASCADE |
| trip_updates | booking_id | bookings.id | CASCADE |
| driver_locations | booking_id | bookings.id | CASCADE |
| trip_messages | booking_id | bookings.id | CASCADE |
| trip_reviews | booking_id | bookings.id | CASCADE |
| trip_safety_reports | booking_id | bookings.id | CASCADE |
| trip_payment_attempts | booking_id | bookings.id | RESTRICT |
| notifications | booking_id | bookings.id | CASCADE |

Additional Auth-bound identity columns:
- `notifications.user_id` → `auth.users.id` (CASCADE; NOT NULL).
- `trip_messages.sender_id` → `auth.users.id` (CASCADE; NOT NULL).
- `trip_reviews.reviewer_id` and `reviewee_id` → `auth.users.id` (CASCADE; NOT NULL).
- `trip_safety_reports.reporter_id` and `reported_user_id` → `auth.users.id` (CASCADE; NOT NULL).
- `trip_payment_attempts.payer_id` → `auth.users.id` (RESTRICT; NOT NULL).
- `driver_locations.driver_id` → `auth.users.id`.

The database currently has zero bookings, driver rows, vehicle rows, driver offers, messages, reviews, safety reports and payment attempts at inspection time. This does not remove the need for safe migration and compatibility.

## 4. Verified triggers and guest incompatibilities

### bookings
- `validate_new_booking_trigger` → `validate_new_booking()`: explicitly requires Auth UID and matching customer ID.
- `validate_booking_location_before_insert` → `validate_booking_location()`: validates configured city/state and clears customer offer.
- `protect_booking_records_trigger` → `protect_booking_records()`: blocks authenticated direct updates/deletes unless the transaction sets the internal offer-acceptance setting.
- `trg_notify_booking_status_change` → `notify_booking_status_change()`: on status change inserts a notification with `user_id = new.customer_id`. The notifications user_id column is NOT NULL and references Auth users. If a guest booking has customer_id NULL, a status update can fail and roll back because this trigger attempts an invalid notification insert. This is a critical required change before guest booking.
- `trg_clear_completed_trip_location` clears live driver location outside active statuses.

### driver_offers
- `validate_driver_offer_trigger` → `validate_driver_offer()`: requires `auth.uid()` and `new.driver_id = auth.uid()`, approved/available driver, matching operating state/city and pending booking.
- `trg_notify_new_driver_offer` → `notify_new_driver_offer()`: reads booking customer_id and skips notification if it is null. It does not provide a guest notification path.

### trip_messages
- RLS requires sender_id = auth.uid() and an active authenticated booking participant.
- Sender FK is Auth-bound.
- Notification trigger only recognizes customer_id or driver_id as Auth IDs. Guest messaging requires a separate authenticated, booking-scoped adapter or a redesigned actor model; never accept a caller-supplied sender UUID.

### trip_reviews
- Review table reviewer_id/reviewee_id are Auth UUID FKs.
- `submit_trip_review()` requires Auth and determines the other party from customer_id or driver_id.
- Review notification trigger targets reviewee_id as Auth user.
- Guest passenger ratings need a guest actor/review provenance design and abuse controls; do not fabricate Auth users.

### trip_safety_reports
- reporter_id and reported_user_id are Auth UUID FKs.
- `submit_trip_safety_report()` requires Auth and a booking participant.
- Notification trigger sends to reporter_id and admin users; this assumes the reporter has an Auth identity.
- A guest incident-report channel must authenticate booking-scoped access and create a durable guest actor audit record. A safety report must not be lost because an SMS notification fails.

### trip_payment_attempts
- payer_id is a NOT NULL Auth user FK with RESTRICT delete behavior.
- Payment attempt rows are linked to bookings; booking deletion is restricted while attempts exist.
- Existing `trip-payment-checkout` Edge Function requires a verified Auth bearer token, email and customer_id ownership. It accepts an Auth-owned booking only.
- Existing Paystack webhook is provider-authenticated and verifies transaction reference, amount and currency. Guest payment requires a server-side verified contact/payment identity and a separate safe payer model; do not bypass payment verification or put a service key in the client.

## 5. Relevant RLS findings

- `bookings`: authenticated SELECT and INSERT policies only; INSERT ownership is Auth-bound.
- `driver_offers`: authenticated SELECT for offering driver or booking customer; INSERT requires driver_id = auth.uid().
- `notifications`: authenticated users can read/update only their own Auth user rows.
- `trip_messages`: authenticated trip participants only; message sender must equal auth.uid().
- `trip_reviews`: SELECT for admins, reviewees and reviewers; writes go through the Auth-bound RPC.
- `trip_safety_reports`: SELECT for admins and reporters; writes go through the Auth-bound RPC.
- `trip_payment_attempts`: SELECT for payer_id = auth.uid(); checkout creation is server-side.
- No anon guest access policy was found for these tables. Do not add broad anon SELECT/INSERT/UPDATE policies.

## 6. Other relevant existing function behavior

- `customer_accept_driver_offer(p_offer_id)` requires Auth UID, locks booking and driver, validates offer/driver/city, sets accepted status and agreed fare, and updates offer/availability. It cannot currently accept a guest offer.
- `customer_cancel_pending_booking` and `customer_cancel_assigned_booking` require Auth ownership and set cancelled_by to the Auth UUID.
- `customer_get_assigned_driver_details` requires Auth ownership and returns the latest vehicle record for the assigned driver, not a vehicle ID bound to the booking. This is a separate passenger vehicle-identity issue to fix before a live pilot.
- `get_trip_counterpart_profile` and `get_trip_counterpart_reputation` require Auth and infer the counterpart from customer_id/driver_id.
- Existing booking notification trigger is synchronous; notification insertion failure can prevent the triggering booking status update from completing. A future notification outbox/worker should decouple booking state from delivery reliability.

## 7. Migration design implications

Before any DDL:
1. Keep the current authenticated path working.
2. Add guest principal and verified-contact tables in a private schema with RLS and no direct anon CRUD.
3. Add booking-scoped access grants with purpose, permissions, expiry, revocation and hashed secret material.
4. Introduce a canonical booking principal model with a database-enforced XOR rule: exactly one of authenticated customer or guest principal.
5. Rework all dependent functions/triggers atomically so guest identity is supported only in deliberate server operations.
6. Keep notification delivery asynchronous via an outbox; do not let SMS/provider outages roll back a booking.
7. Decide whether guest messaging/reviews/payments are enabled in the first pilot. If not, explicitly disable those features for guest bookings rather than leaving unsafe partial paths.
8. Preserve durable incident and audit evidence with a guest actor reference; do not create synthetic Auth users.
9. Test existing app, driver, payment and cancellation flows before and after migration.
10. Rehearse restore and rollback in an isolated database first.

## 8. Non-goals and safety boundary

This was a read-only inspection. No SQL DDL, RLS, trigger, function, Edge Function, frontend or provider settings were changed. No guest/USSD booking is live. No telecom provider or short code is connected. Production and `main` remain untouched.
