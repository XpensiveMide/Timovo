# TIMOVO ANY-NETWORK BOOKING — BACKEND READINESS AUDIT
**Date:** 9 December 2026  
**Status:** Read-only inspection; no database or application changes  
**Project:** TIMOVO Supabase project `xgtqeoeuxlvqwyqyolki`  
**Repository branch:** `feature/timovo-live-trip-map`

## 1. Executive finding

The current backend is not ready to accept unauthenticated USSD bookings. A separate channel adapter and carefully designed guest/contact identity model are required. USSD must not bypass the existing customer ownership checks, fare-consent rules, driver verification, service-area rules or audit controls.

No database changes, edge-function deployments, provider connections or user-record changes were made during this review.

## 2. Read-only evidence

The live Supabase schema inspection returned these relevant table counts:
- `profiles`: 1 row.
- `drivers`: 0 rows.
- `vehicles`: 0 rows.
- `bookings`: 0 rows.
- `driver_offers`: 0 rows.
- `service_cities`: 37 rows.
- `trip_messages`, `driver_locations`, `trip_updates`: 0 rows each.

The database contains 15 public tables in the inspected schema, all reported with RLS enabled. This audit did not independently prove every policy's correctness.

The active Supabase Edge Functions returned:
- `trip-payment-checkout` (JWT verification enabled);
- `paystack-webhook` (JWT verification disabled, as a provider webhook).

No USSD, SMS, IVR or guest-booking Edge Function was listed.

## 3. Why a USSD booking cannot use the current insert path

### A. Booking ownership is tied to Auth

The `public.bookings.customer_id` column is a required UUID foreign key to `public.profiles.id`, and profiles are tied to `auth.users.id`.

The existing `validate_new_booking()` trigger explicitly rejects an insert when `auth.uid()` is null or the new `customer_id` does not equal `auth.uid()`.

Therefore a provider callback cannot safely create a booking by pretending to be a normal signed-in customer. The callback has no passenger Supabase Auth session, and the trigger is intentionally enforcing authenticated ownership.

### B. Current booking state is ride-app centric

The inspected booking columns include customer ID, service type, pickup, destination, city, optional vehicle type, customer offer, currency, status, driver ID, state, lifecycle timestamps, cancellation fields and agreed fare.

The current service types are `ride`, `express`, `logistics`, `executive` and `business`. The status check currently allows `pending`, `accepted`, `arrived`, `in_progress`, `completed` and `cancelled`.

There is no channel field, guest contact reference, provider session correlation, explicit consent timestamp, request expiry field or channel idempotency field visible in the inspected booking table.

Do not add columns blindly. First decide whether channel/session data belongs in separate private tables and how the canonical booking state should evolve without breaking the existing app.

### C. Fare acceptance assumes an authenticated customer

The inspected `customer_accept_driver_offer(p_offer_id uuid)` function reads `auth.uid()`, rejects a null user, and checks that the authenticated user owns the booking before accepting a driver's offer. That is a valuable safeguard and must not be weakened to accommodate USSD.

A USSD passenger needs a secure way to review and explicitly accept/reject a driver-proposed fare. A booking reference alone must not authorize fare acceptance or reveal private trip data.

### D. Driver availability is not yet operationally evidenced

The inspected database currently has zero driver and vehicle rows. The existing driver availability function requires an approved driver, a registered vehicle and an active service city. This means a USSD test can validate intake and safe pending/no-driver responses, but cannot demonstrate a real ride fulfilment journey yet.

The service-city table has 37 rows, but configured city rows are not proof of active, staffed, driver-covered operations.

## 4. Security implications

Do not:
- remove or weaken the `auth.uid()` check in the existing customer booking trigger;
- allow an unauthenticated provider to insert directly into `public.bookings`;
- expose a Supabase service-role key to a USSD aggregator or browser;
- use a caller's phone number alone as proof of account ownership;
- let a booking reference alone authorize cancellation, fare acceptance or access to driver details;
- create a public SECURITY DEFINER RPC as a shortcut around RLS;
- store OTPs, provider secrets or full callback payloads without a retention/redaction policy.

The eventual adapter should authenticate provider callbacks and call a narrow server-side booking service. That service must create an auditable contact/guest identity reference, enforce rate limits, validate active service zones, apply idempotency, and preserve the existing app ownership model.

## 5. Required architecture decision before schema work

Choose one of these patterns after security and product review:

### Preferred: separate guest/contact identity linked to canonical booking
A USSD caller is represented by a server-controlled contact identity or guest-booking principal. The booking stores a controlled reference to that identity without falsely claiming the caller is an authenticated app user. App-account linking can happen later through verified phone ownership.

This requires a carefully designed ownership/authorization model for status lookup, cancellation, fare acceptance, disputes and data access.

### Alternative: provision a real customer Auth identity
A server-side process creates or links a Supabase Auth identity only after a verified, compliant phone-verification process. The booking remains tied to a real Auth user.

This must be assessed against Supabase Auth phone-provider support, OTP delivery costs, shared/recycled phone numbers, account recovery and consent. Do not create accounts silently or assume phone verification is available without a configured provider.

Neither approach is implemented by this audit. Do not decide by simply making `customer_id` nullable: that alone would not solve authorization, ownership, notifications, fare acceptance or cancellation.

## 6. Recommended delivery sequence

1. Review current booking creation, driver offer, cancellation, notification and RLS paths as one end-to-end workflow.
2. Design guest/contact identity and account-linking semantics, including shared phones and recycled numbers.
3. Define canonical booking state, source-channel metadata, consent and expiry rules.
4. Design private session/event/idempotency storage and a narrowly scoped server-side USSD adapter.
5. Design secure passenger status and fare acceptance through a verified return channel.
6. Build automated tests for duplicate callbacks, retries, replay, timeout, no-driver, invalid location, consent and unauthorized access.
7. Implement only in an isolated development environment after a backup/restore path exists.
8. Connect a provider only after procurement, privacy/legal review and explicit budget approval.
9. Pilot in one verified service zone with real approved drivers and staffed support.

## 7. Acceptance criteria

The backend is not USSD-ready until:
- a basic-phone caller can submit through an approved code without an app or data bundle;
- the provider callback is authenticated and replay-protected;
- the same callback retry creates exactly one canonical request;
- the request has a safe, auditable passenger/contact identity;
- the passenger can securely check status and accept/reject a proposed fare;
- app and USSD requests use the same driver eligibility, vehicle approval and dispatch rules;
- no-driver, timeout and failure outcomes are truthful;
- privacy, retention, support and cancellation controls pass review;
- end-to-end tests pass in a real pilot environment.

## 8. Explicit non-claims

This audit does not implement USSD or guest booking, does not activate any city, does not add drivers, does not modify existing bookings or profiles, does not connect a telecom provider and does not deploy code. TIMOVO's no-data booking remains a planned capability until all launch gates pass.
