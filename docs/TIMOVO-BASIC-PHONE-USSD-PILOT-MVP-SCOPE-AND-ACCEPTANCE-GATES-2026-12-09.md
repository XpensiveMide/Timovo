# TIMOVO BASIC-PHONE PILOT — GUEST MVP SCOPE AND ACCEPTANCE GATES
**Date:** 9 December 2026  
**Status:** Product/engineering decision proposal; no code or database changes  
**Target branch:** `feature/timovo-live-trip-map`

## 1. Decision

The first no-mobile-data release should be a deliberately narrow **USSD ride-request pilot**, not a promise that every TIMOVO feature works on a basic phone from day one.

USSD must work without a mobile data bundle, but requires cellular signal, a participating telecom network, an approved short code or provider route, and an available TIMOVO backend. SMS and human-assisted telephone requests can be subsequent channel adapters. A phone call to a human is not automatically a completed booking.

All requests must enter the same canonical booking and driver-offer system used by the app.

## 2. First-pilot scope

### Include
- Start a USSD session and show a clear TIMOVO welcome.
- Choose Ride (only after a specific ride service zone is activated).
- Choose pickup and destination from validated area choices or carefully bounded text.
- Confirm the request summary and consent before submission.
- Verify the passenger contact using a provider-supported method appropriate to the selected flow.
- Return a request reference and clearly say it is received, not yet confirmed.
- Allow the passenger to check status through the same verified channel.
- Send driver-proposed fare to the passenger and obtain explicit accept/reject decision.
- Confirm only after the driver/vehicle assignment and passenger acceptance rules pass.
- Send basic status notifications.
- Provide a staffed escalation route with published hours and an auditable case reference.

### Exclude from the first pilot unless separately designed and tested
- Guest-to-driver chat, voice notes, video calls and media sharing.
- Guest reviews and public reputation changes.
- Guest Paystack checkout, refunds or cashless settlement.
- Parcel, freight, executive and corporate bookings.
- Cross-city or nationwide availability claims.
- Emergency dispatch claims or guaranteed response promises.
- Automatic account creation from a phone number.
- Any direct guest access to Supabase tables.

These exclusions are deliberate safety boundaries, not permanent product limitations. The authenticated smartphone experience remains separate and must continue to work.

## 3. Identity and access model

A phone number is a contact address, not proof of identity. Caller ID alone is insufficient.

For the pilot:
1. The provider sends a signed callback to a server-side adapter.
2. TIMOVO verifies provider authenticity, session freshness and replay status.
3. A contact verification challenge is completed using a supported mechanism.
4. TIMOVO creates or resolves a guest principal server-side.
5. TIMOVO issues a short-lived, purpose-limited booking access grant.
6. The access grant permits only status lookup and the next valid action for that booking.
7. Fare acceptance and cancellation require a fresh, scoped proof appropriate to the channel.
8. Expired/revoked grants cannot be reused; the guest can re-verify contact to recover access.

Do not put an OTP, raw access token or service-role key in provider logs, USSD text, URL parameters or the client.

## 4. Database impact that must be addressed

The existing `bookings.customer_id` is NOT NULL and Auth-profile-bound. The current database has additional Auth assumptions:

- booking validation requires `auth.uid()`;
- booking INSERT RLS requires Auth ownership;
- status notification trigger writes to `notifications.user_id`, which is NOT NULL and Auth-bound;
- offer acceptance and cancellation functions require Auth ownership;
- guest messaging, reviews, safety reports and payment attempts have Auth-bound actor columns.

Therefore the pilot must not simply set customer_id to NULL. A reviewed principal model and atomic migration are required.

Recommended first-pilot scope:
- Keep guest principal and verification data in private tables.
- Add explicit booking principal association and enforce exactly one authenticated or guest principal.
- Add guest booking audit events and idempotency records.
- Add a notification outbox addressed to a guest principal/channel destination, with retries independent of booking transactions.
- Adapt booking creation, status lookup, fare acceptance and cancellation through narrow server-side functions.
- Keep guest chat, guest reviews and guest payments disabled until their own identity, privacy, support and dispute flows are complete.
- Guest safety reporting must still be possible through a secure, booking-scoped route or staffed support path. A report must be durably recorded even if notification delivery fails.

## 5. USSD interaction draft

The exact character limits and menu depth must be validated with the selected operator/provider.

**Welcome**
TIMOVO — Every Move, Elevated.
1. Request a ride
2. Check a request
3. Help

**Request a ride**
1. Select pickup area
2. Select destination area
3. Confirm trip details
4. Confirm you agree to submit

**Submission result**
“Request received: [short reference]. This is not yet a confirmed ride. We will notify you when a driver responds.”

**Fare decision**
“Driver fare: ₦[server-verified amount]. 1 Accept  2 Reject”

**Confirmation**
“Ride confirmed. Driver and vehicle details are available through your verified TIMOVO channel. If anything does not match, do not enter the vehicle; contact TIMOVO support.”

**No service**
“TIMOVO is not yet available for this area. No booking was created.”

**No driver**
“No driver is currently available. No ride has been confirmed.”

Do not show an estimated fare or ETA unless produced by a validated pricing/routing source. The driver proposes the fare; the passenger explicitly accepts it.

## 6. Reliability and abuse controls

- Provider signature and timestamp verification.
- Unique provider event ID; duplicate event returns the original response.
- Idempotency key on final passenger confirmation.
- Session expiry and strict state transitions.
- Rate limits per provider, phone hash, session and IP where available.
- Limits on failed OTP attempts and resend frequency.
- No caller-controlled booking status, customer ID, driver ID, agreed fare or payment status.
- Atomic offer acceptance and cancellation with row locks.
- Outbox-based notification delivery with retry/dead-letter handling.
- Redacted logs and retention schedule.
- Provider outage handling that clearly says request was not submitted.
- USSD session timeout recovery without duplicate booking.
- Human support escalation with ownership and audit.

## 7. Pilot readiness gates

A city/service zone is eligible only when all of these are true:
- Service zone is explicitly activated and has tested pickup/destination coverage.
- Real, approved drivers and inspected vehicles are onboarded and available.
- Driver operations and support coverage are staffed for published operating hours.
- Fare decision and cancellation policy are published.
- Provider contract, callback authentication and test environment are confirmed.
- End-to-end test handset and network tests pass across target networks.
- Restore and rollback are rehearsed.
- Privacy notice, consent and retention are reviewed.
- Safety reporting route is staffed and tested.
- Existing authenticated booking regression tests pass.
- No unresolved critical/high security findings remain for the guest flow.

A configured city row or a successful USSD callback alone does not establish operational availability.

## 8. Acceptance tests

1. Basic phone with no data bundle can start a USSD session where cellular service and provider routing are available.
2. No cellular signal produces a clear unavailable outcome; no false success.
3. Invalid or inactive area does not create a booking.
4. No confirmation consent means no booking.
5. Duplicate final callback creates only one booking.
6. Invalid signature, stale timestamp and replay are rejected.
7. Unverified phone cannot retrieve booking status or accept a fare.
8. Guest access grant cannot access another booking.
9. Driver fare is sourced from the actual pending driver offer.
10. Silence, session timeout or SMS delivery receipt never counts as fare acceptance.
11. Booking confirmation is impossible without a valid driver and approved vehicle assignment.
12. Notification outage does not roll back a valid booking; delivery is retried.
13. Cancellation is authorized, audited and lifecycle-checked.
14. Guest safety report can be recorded and routed without a fabricated Auth user.
15. Existing app passenger/driver flows remain unchanged.
16. Support agent actions are authenticated and attributable.

## 9. Commercial/provider prerequisites

Before choosing a USSD route, obtain written answers on:
- setup, short-code lease and recurring fees;
- per-session or per-request price;
- who pays (TIMOVO or caller);
- supported Nigerian mobile networks and coverage;
- callback signature and IP/security model;
- session duration, character limits, menu depth and concurrency;
- sandbox/test short code;
- settlement, invoicing and service-level commitments;
- data processing, retention and incident notification obligations.

No provider, short code, price or coverage is assumed in this document. Prefer a sandbox and a low-cost pilot route; do not enter a paid contract until the economics are understood.

## 10. Current status and next engineering step

This document is a proposal. No guest endpoint, schema, USSD code, SMS integration, provider account, short code or production setting has been changed.

**Next safe engineering step:** prepare an isolated-environment migration package with additive schema, constraints, RPC/Edge Function contracts, test fixtures and rollback SQL. Do not execute it against the live Supabase project until a full backup and a demonstrated restore are available.
