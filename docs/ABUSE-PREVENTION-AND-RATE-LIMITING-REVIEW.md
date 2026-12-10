# TIMOVO Abuse Prevention and Rate-Limiting Review

**Date:** 7 December 2026  
**Scope:** Read-only review of the Supabase production schema and the TIMOVO feature-branch frontend.  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Production safety:** No database, policy, function, account, Storage, payment, or deployment settings were changed.

## Executive summary

TIMOVO has useful database-enforced protections against fare manipulation, unauthorized bookings, duplicate driver offers for the same booking, and unauthorized trip chat. However, the reviewed application does not show a general server-side rate-limiting or abuse-throttling layer for bookings, safety reports, chat messages, or driver offers. Frontend button disabling is only a user-experience measure; a modified client can call the Supabase API directly.

## Controls confirmed

1. **Passenger fare cannot override driver fare.** The database trigger `validate_booking_location()` sets `NEW.customer_offer := NULL` for every inserted booking. The frontend also submits `customer_offer: null`. The accepted fare is copied from the selected driver's offer by `customer_accept_driver_offer()`.
2. **Booking ownership and initial state are server-checked.** `validate_new_booking()` requires an authenticated caller whose ID matches `customer_id`, requires an active service city, and forces a new booking to `pending` with no assigned driver.
3. **Driver offer eligibility is server-checked.** `validate_driver_offer()` verifies the signed-in driver, minimum fare, driver approval and availability, matching operating location, pending booking, and active service city.
4. **Duplicate offers are database-blocked.** A unique index `driver_offers_booking_driver_unique` covers `(booking_id, driver_id)`. The current database has no duplicate pending driver/booking pairs. This is stronger than a frontend-only duplicate check.
5. **Offer acceptance is serialized.** `customer_accept_driver_offer()` locks the booking, driver and offer, checks ownership and current status, then assigns the driver and records the accepted driver fare.
6. **Trip chat is participant- and state-restricted.** RLS permits inserts only when the sender is the authenticated passenger or assigned driver and the booking is accepted, arrived, or in progress. Reads are restricted to booking participants.
7. **Safety reports are server-validated.** The report RPC verifies that the caller is a participant on the booking, derives the other party server-side, validates the category and 10–2,000-character description, and creates the report. Admin review is separately protected by an administrator check.
8. **User-visible text handling:** the inspected trip-chat and safety-report display paths use `textContent` for user-supplied message and report content rather than inserting those values as HTML.

## Gaps and risks

### 1. No general abuse throttling found

No rate-limit, throttle, or abuse-control table/object was found in the public schema inspected. The frontend disables buttons while individual requests are pending, but this does not prevent direct API calls, scripts, multiple tabs, or rapid repeated requests.

Prioritize server-side limits for:
- booking creation per authenticated passenger, with sensible cooldowns and active-request caps;
- safety-report submissions, without preventing urgent legitimate reports;
- trip-chat messages, with per-user and per-booking limits;
- driver-offer attempts and repeated invalid offer attempts;
- payment-checkout initiation and resend/recovery operations, coordinated with provider and Auth limits.

Use database- or Edge-Function-enforced controls with atomic counters/windows, clear expiry and an admin-reviewed override path. Avoid relying on IP-only limits because mobile networks and carrier NAT can group many legitimate users.

### 2. Chat body has no database length constraint

The frontend limits chat input to 1,000 characters, but the inspected `trip_messages` table definition exposes no database check constraint for body length. A modified client can bypass the HTML limit. Add server-side validation for non-empty trimmed content and a documented maximum length; consider per-message and per-booking rate limits.

### 3. Safety-report throttling and operational triage

The report RPC validates the participant and report content, but no duplicate or rate-limit throttle was found. A malicious participant could submit repeated reports. Introduce a careful throttle that does not suppress distinct reports or emergency disclosures. A rate limit is not a substitute for a staffed response process.

### 4. Booking volume and pending-request abuse

The booking trigger checks identity and active city, but the reviewed path has no per-user active-pending-booking cap or cooldown. A user could create many pending requests and burden local drivers. Define a fair cap/cooldown, allow cancellation, and avoid blocking a passenger who needs a legitimate new trip.

### 5. Driver offer uniqueness trade-off

The unique index on `(booking_id, driver_id)` blocks a driver from submitting a second offer for the same booking even after a prior offer is rejected. This prevents offer spam, but may prevent a legitimate revised quote. Keep this protection unless product rules explicitly require quote revision; if revisions are allowed, implement a controlled update/revision workflow rather than dropping uniqueness.

### 6. Authentication abuse controls not independently verified

The connected project inspection did not establish the current Auth dashboard rate-limit, CAPTCHA, email provider, or abuse settings. These must be checked in Supabase Auth settings before release. Do not claim they are enabled based only on frontend behavior. The previously reviewed project also has leaked-password protection disabled on the current Free tier; do not upgrade or enable paid-only features without the user's explicit budget approval.

### 7. Payment checkout abuse

The checkout function has server-side booking ownership and fare checks, but rate-limiting and concurrent checkout protections remain release blockers from the separate payment review. A client-generated idempotency key alone is not sufficient to stop many simultaneous requests with different keys.

## Current data snapshot

At the time of this read-only review:
- pending driver offers: 0;
- duplicate pending driver/booking pairs: 0;
- bookings created in the previous 24 hours: 0;
- offers created in the previous 24 hours: 0;
- safety reports created in the previous 24 hours: 0.

These are point-in-time counts, not evidence that the controls have been load-tested or that abuse cannot occur.

## Recommended remediation order

1. Add database-enforced chat message length validation and test RLS with passenger, assigned driver, unrelated user, and completed/cancelled trip.
2. Design and implement atomic server-side throttles for booking creation, chat, reports, offers, and checkout.
3. Decide and document the active pending-booking limit and whether driver quote revisions are permitted.
4. Verify Supabase Auth CAPTCHA and rate-limit settings in the dashboard.
5. Add automated negative tests for direct API calls, rapid repeated submissions, duplicate requests, concurrent offer acceptance, and role/ownership tampering.
6. Revisit the payment concurrency/idempotency release blockers in the payment review.
7. Complete database and Storage backup/restore testing before any production schema or policy change.

## Scope limitations

This review did not perform load testing, penetration testing, external network testing, CAPTCHA verification, or a real payment. The feature-branch frontend was inspected as source; it was not runtime-tested in a browser or on a real device. No production changes were made. The app must not be described as fully abuse-proof or production-ready on the basis of this review alone.
