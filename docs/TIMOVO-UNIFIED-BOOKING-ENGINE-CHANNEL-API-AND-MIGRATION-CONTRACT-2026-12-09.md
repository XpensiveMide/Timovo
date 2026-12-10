# TIMOVO UNIFIED BOOKING ENGINE — CHANNEL API AND MIGRATION CONTRACT
**Date:** 9 December 2026  
**Status:** Engineering contract proposal; documentation only  
**Target branch:** `feature/timovo-live-trip-map`

## 1. Goal

Provide one canonical booking lifecycle for:
- TIMOVO smartphone/web app;
- USSD on basic phones without a data bundle;
- SMS-assisted request/status interactions;
- human phone-assisted bookings.

All channels must converge on the same validated booking and dispatch domain. Channel adapters collect and authenticate input; they do not independently dispatch drivers, invent fares or bypass business rules.

## 2. Architecture

```text
App ───────────────┐
USSD provider ─────┤
SMS provider ──────┼──> Channel adapters / API gateway
Voice support ─────┘              |
                                  v
                       Identity + consent checks
                                  |
                                  v
                       Canonical booking service
                                  |
                   service-zone + request validation
                                  |
                                  v
                          Existing bookings
                                  |
                         Driver dispatch/offers
                                  |
                   passenger fare consent / decision
                                  |
                                  v
                   confirmed trip + notifications
```

The provider boundary must be treated as untrusted. The central service is the authority for identity, service coverage, fare consent, assignment and trip state.

## 3. API surface (logical contract)

These are proposed endpoint operations, not deployed URLs or existing functions. Final route names should follow the project's Edge Function conventions.

### A. Provider callback
**Purpose:** receive a USSD gateway event.

Input must be mapped from the provider's actual signed callback schema:
- provider key/identifier;
- provider event ID;
- provider session ID;
- short-code/service identifier;
- caller MSISDN if contractually supplied;
- menu input and session status;
- provider timestamp;
- signature/authentication metadata.

Processing:
1. Authenticate provider callback.
2. Validate timestamp and replay window.
3. Enforce payload size, rate and input limits.
4. Store redacted event with a unique provider-event key.
5. Load/update the short-lived session.
6. Return the next concise USSD menu or outcome.
7. On final consent, call the canonical request operation with an idempotency key.

The provider callback must never receive a service-role key or direct database credentials.

### B. Create guest request
**Logical operation:** `create_guest_booking_request`

Required server-validated fields:
- guest principal reference created by a verified contact process;
- channel and provider/session correlation;
- active service type;
- active service-zone ID;
- pickup and destination references/descriptions;
- service-specific mandatory fields;
- consent notice/version and confirmation timestamp;
- idempotency key.

Server must derive booking state, currency, timestamps and eligibility. Caller cannot set driver ID, agreed fare, confirmed status, payment status, staff role or arbitrary owner IDs.

Return only:
- opaque request reference;
- safe initial status (`received`, `pending_dispatch`, `needs_clarification`, `unsupported_area`, `no_driver_available`, `failed`);
- safe next-step instruction;
- expiry time if relevant.

Do not return private driver details before assignment.

### C. Check guest request status
**Logical operation:** `get_guest_booking_status`

Require a fresh verified challenge or an unexpired, narrowly scoped access grant. Resolve one booking only. Return minimum fields needed for the passenger:
- request reference;
- service type;
- coarse status;
- pickup/destination summary where appropriate;
- whether an offer needs a decision;
- whether driver assignment is confirmed;
- next safe action.

Do not return full profile, full phone number, payment secrets, unrelated trip history, internal dispatch notes or another user's data.

### D. Decide driver offer
**Logical operations:** `accept_guest_driver_offer` and `reject_guest_driver_offer`

Require:
- a guest principal bound to the booking;
- a current, valid access grant with fare-decision permission;
- exact current offer ID;
- explicit passenger decision;
- fresh challenge when risk or time elapsed requires it.

The server must lock/recheck booking and offer state, verify offer expiry and driver eligibility, record the exact decision and prevent double acceptance. No acceptance on timeout, silence, SMS delivery receipt or USSD session completion.

### E. Cancel guest request
**Logical operation:** `cancel_guest_booking`

Require a booking-scoped cancellation grant, lifecycle validation and a reason where required. Record a guest-principal audit actor, not a fabricated Auth UUID. Follow published cancellation and fee policy. Do not allow a reference number alone to cancel.

### F. Human-assisted request
A staff tool must authenticate staff, enforce role and purpose limits, record the agent identity and caller consent, and use the same canonical create-request operation. Staff must not create a booking that bypasses passenger confirmation of service, locations or fare.

## 4. Canonical booking contract

The canonical booking service must accept a typed command, not arbitrary table JSON.

Conceptual command:
- `principal_type`: `authenticated_user` or `verified_guest`;
- `principal_id`: server-resolved identity reference;
- `channel`: `app`, `ussd`, `sms`, `voice_assisted`;
- `service_type`;
- `service_zone_id`;
- `pickup_location_ref` and display label;
- `destination_location_ref` and display label;
- `service_details`;
- `consent_version` and `consent_at`;
- `idempotency_key`;
- `requested_at`.

The caller cannot choose trusted fields such as status, driver assignment, agreed fare, verification state, provider authentication outcome, payment outcome or timestamps.

The existing authenticated app path should remain compatible during the transition. A shared internal service may be introduced only after app regression tests demonstrate that current booking creation still works.

## 5. State machine and user-facing language

Keep channel session state separate from booking state.

Booking lifecycle (proposed refinement; reconcile with existing status/state columns before migration):
1. `received` — server accepted the request and issued a reference.
2. `validating` — service and locations are being checked.
3. `pending_dispatch` — eligible local drivers may see the request.
4. `offer_available` — one or more driver-proposed fares are available.
5. `awaiting_passenger_decision` — passenger has not accepted a fare.
6. `confirmed` — one driver/vehicle assignment is confirmed and passenger has been informed.
7. `arrived` — assigned driver has arrived.
8. `in_progress` — trip started.
9. Terminal outcomes: `completed`, `cancelled`, `expired`, `no_driver_available`, `rejected`, `failed`.

Do not directly replace current database status constraints with these labels without a compatibility plan. Existing statuses include pending/accepted/arrived/in_progress/completed/cancelled and additional state fields.

Exact passenger messages:
- **Received:** “TIMOVO received your request. It is not yet a confirmed ride.”
- **Awaiting offer:** “We are checking for an eligible driver.”
- **Fare decision:** “A driver has proposed a fare. Review and accept or reject it.”
- **Confirmed:** “Your ride is confirmed. Check the assigned driver and vehicle details.”
- **No driver:** “No driver is currently available for this request.”
- **Failure:** “We could not submit your request. No ride was booked.”

## 6. Data model proposal — no DDL applied

A separate private schema or tightly protected tables should be considered for:
- guest principals;
- guest contact verification challenges;
- guest booking access grants;
- channel sessions;
- provider callback events;
- idempotency records;
- guest-principal audit events.

Canonical bookings need an explicit principal model. A proposed XOR rule is:
- authenticated booking: `customer_id` present, guest principal absent;
- guest booking: `customer_id` absent, guest principal present.

This requires reviewing every foreign key, trigger, function, RLS policy and frontend assumption around `customer_id` before making it nullable. Do not apply the XOR change until a complete migration and rollback plan exists.

Do not store plaintext OTPs, raw reusable access grants or unredacted provider callback payloads. Use keyed hashes for phone lookup, protected encryption for contact data where necessary, strict retention, and server-held secrets.

## 7. Security controls

- HTTPS only.
- Provider callback signature/authentication verification.
- Timestamp and replay protection.
- Unique provider event IDs and idempotency constraints.
- Rate limiting by provider, phone/contact hash, session and risk signal.
- Strict input validation and allow-listed menu values.
- No direct anon CRUD access to bookings or guest tables.
- Service-role credentials only in server-side secrets.
- Narrow server operations; no generic arbitrary SQL/RPC interface.
- Safe search path and schema-qualified references for any SECURITY DEFINER functions.
- Minimal responses and redacted logs.
- Staff RBAC and audit trails.
- Access grants expire and can be revoked.
- Phone-number recycling/shared-phone recovery safeguards.
- Separate consent for marketing; booking consent is not marketing consent.

## 8. Migration and compatibility sequence

### Phase 0 — preserve and prepare
- Obtain a full logical database backup plus separate Auth and Storage export plan.
- Rehearse restore into an isolated Supabase project.
- Record current schema/migration state and frontend commit.
- Establish a development-only environment and test accounts.

### Phase 1 — identity foundation
- Finalize guest principal, contact verification, access grant and account-link design.
- Add private guest identity/session/event tables additively in isolated environment.
- Keep existing bookings and authenticated app path unchanged.
- Add security tests proving anon cannot read/write private records.

### Phase 2 — canonical booking service
- Extract/reuse server-side booking validation for both authenticated and guest paths.
- Preserve existing `validate_new_booking()` guard for direct authenticated app inserts until a tested refactor is approved.
- Design booking principal XOR constraint and migrate dependent functions/policies atomically.
- Implement idempotency and audit events.
- Add tests for old app path and new guest path.

### Phase 3 — status and passenger decisions
- Implement scoped status retrieval, fare accept/reject, cancellation and support escalation.
- Preserve driver eligibility and booking-bound vehicle verification.
- Test concurrent offers, replay, expiry, retries and shared-phone scenarios.

### Phase 4 — channel adapters
- Connect one USSD provider sandbox.
- Add SMS/voice only after sender ID, callback and cost validation.
- Test with basic phones and target Nigerian networks.
- Verify exact tariffs, network reach and session behavior.

### Phase 5 — limited pilot
- Pilot only in one city/service zone with approved drivers, vehicles, support ownership and real operating hours.
- Monitor failure, duplicate, no-driver, delivery and complaint rates.
- Expand only after acceptance gates pass.

## 9. Required tests before pilot

1. Existing signed-in passenger can still create, view and cancel bookings.
2. Existing driver can still see only eligible local requests and submit offers.
3. USSD provider callback authentication and replay rejection work.
4. Verified guest can submit exactly one request per confirmation.
5. Unverified caller cannot submit.
6. Duplicate callbacks/retries return the same request reference.
7. Guest cannot access another guest's booking or infer booking data by UUID.
8. Fare cannot be accepted without explicit passenger consent.
9. Only one offer can be accepted under concurrency.
10. Guest cancellation obeys lifecycle and fee rules.
11. No-driver, invalid-location, timeout and provider outage messages are accurate.
12. Driver and vehicle details are disclosed only after booking-bound assignment.
13. Staff actions are attributable and audited.
14. Logs do not contain OTPs, reusable grants or unnecessary personal data.
15. Restore and rollback procedures are demonstrated.

## 10. Decisions still requiring product/provider approval

- First pilot city and operating zone.
- USSD provider and short-code type.
- Whether provider session costs are paid by TIMOVO or passenger.
- Phone verification channel and fallback for customers unable to receive SMS.
- Whether fare acceptance is completed by USSD, callback or a verified alternative.
- Staff support hours and escalation ownership.
- Data retention and privacy notice.
- Exact service types enabled in the pilot.

No provider, short code, fee, launch date or active coverage is assumed by this proposal.

## 11. Current status

This document is an implementation contract proposal only. It does not apply SQL, change RLS, deploy Edge Functions, connect telecom providers, change app code, alter customer records or activate no-data booking. Production and `main` remain untouched.
