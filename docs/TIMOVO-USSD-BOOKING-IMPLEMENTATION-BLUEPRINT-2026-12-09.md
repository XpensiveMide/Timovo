# TIMOVO USSD BOOKING — IMPLEMENTATION BLUEPRINT
**Date:** 9 December 2026  
**Status:** Provider-neutral engineering blueprint; not deployed  
**Branch:** `feature/timovo-live-trip-map`

## 1. Objective

Enable a person with a basic phone or a smartphone without a data bundle to request an eligible TIMOVO service through an approved USSD channel. USSD is an additional entry point to the existing TIMOVO booking and dispatch domain, not a separate ride system.

The system must never imply that a ride is confirmed merely because a USSD session completed. A booking is confirmed only after the canonical backend and dispatch workflow report a confirmed assignment.

## 2. Non-negotiable constraints

- USSD requires cellular signal and an operator/provider route. It does not work when a phone is switched off or outside all coverage.
- No short code, provider, tariff, network coverage, support number or launch date is assumed in this blueprint.
- Do not send raw database credentials, service-role keys, OTPs or payment credentials to a USSD provider.
- Provider callbacks must be authenticated and replay-resistant.
- A USSD booking must use the same service-zone checks, driver eligibility, driver-proposed fare and passenger fare acceptance rules as app bookings.
- Do not create fake driver availability or quote invented ETAs/prices.
- No new public promise until end-to-end testing passes in a real pilot zone.

## 3. Proposed interaction

Keep the menu short because USSD sessions are time-limited. Exact screen length and timeout behaviour must be verified with the selected aggregator and each participating network.

### Screen 1 — language
- English
- Yoruba (only after reviewed translation and user testing)
- Other supported languages only after translation review

### Screen 2 — service
- Ride
- Bike / Express (only if active in the selected zone)
- Parcel (only if active and its sender/recipient workflow is ready)
- Exit

Never list a service that is not operational in the caller's current service zone.

### Screen 3 — pickup
Ask for a pickup area, recognised landmark or approved pickup-point code. Do not require GPS or map access. Validate the entry against the zone catalogue and offer a concise correction path.

### Screen 4 — destination
Ask for destination area, landmark or approved pickup-point code. Validate that the route is within an allowed service area. If the location is ambiguous, do not guess; ask the passenger to choose a more precise landmark or end the session with a safe retry instruction.

### Screen 5 — passenger and trip details
Collect only service-essential details. Use the network-provided caller number only where the provider contract and local legal review permit it. Ask for a callback number if needed. Do not request passwords, card details, identity-document numbers or sensitive health information in USSD.

### Screen 6 — review and consent
Read back service, pickup, destination and callback number in a compact summary. Require an explicit confirmation key before submitting. Provide a cancel/exit option.

### Screen 7 — outcome
Return one truthful result:
- Request received: reference number issued; awaiting dispatch.
- Driver offer/fare available: explain how the passenger can review and accept using an authenticated supported channel.
- Ride confirmed: only if the backend has confirmed the driver and passenger has been notified.
- No driver available: state that no driver could be confirmed; do not imply a booking exists.
- Unable to submit: ask the passenger to retry or use an available support route.

If fare acceptance cannot be safely completed within USSD, do not silently accept a driver's fare. Send the passenger to a verified callback/SMS/voice/app channel and keep the request pending or expire it according to policy.

## 4. Provider boundary

The USSD provider is an untrusted transport boundary, not the booking authority.

Expected inbound callback envelope (illustrative only; map to the provider's actual schema):
- provider identifier;
- provider session identifier;
- short-code/service identifier;
- caller MSISDN, if contractually supplied;
- user input;
- session status (new, continue, end);
- provider timestamp;
- provider request/message identifier;
- authentication/signature metadata.

Expected outbound response:
- next menu text;
- continue/end instruction;
- correlation identifier where supported.

Before integration, document the provider's actual signature mechanism, callback IP/network controls, timestamp tolerance, retry policy, maximum response time, character encoding, session limits, delivery receipts, data location, subprocessors and incident process.

## 5. Server-side processing contract

1. Receive callback at a dedicated server-side endpoint.
2. Enforce HTTPS and provider authentication/signature verification.
3. Validate timestamp, request identifier and replay window.
4. Apply rate limits and abuse controls.
5. Resolve or create a short-lived USSD session record.
6. Validate menu input against an allow-list; never trust client-supplied service, city, fare or status.
7. Load active service zones from trusted server-side configuration.
8. Validate pickup and destination; reject ambiguous or unsupported locations.
9. On final explicit consent, submit one canonical booking command to the shared booking service.
10. Use a server-generated idempotency key scoped to provider + session + final confirmation event.
11. Return the provider response promptly; perform slower dispatch work asynchronously if the provider contract requires a fast response.
12. Persist an auditable event trail without storing secrets or unnecessary raw session content.

The USSD adapter must not write directly to privileged tables using a browser key. It must call a narrowly scoped server-side service that applies the same booking validation and authorization rules as the app.

## 6. Canonical booking and idempotency

The shared booking command should include:
- canonical booking/request ID;
- source channel = `ussd`;
- provider and provider-session correlation IDs;
- verified callback contact reference;
- selected service;
- active service-zone ID;
- pickup and destination descriptions and resolved location IDs where available;
- required service-specific fields;
- explicit consent timestamp and menu version;
- server-created idempotency key;
- submitted timestamp and expiry policy.

Do not store a raw OTP or authentication secret in the booking row. Store only a reference to the verification outcome where required.

Repeated callbacks for the same final confirmation must return the original request reference and current status, not create another booking. A new trip requires a new explicit confirmation and a new idempotency scope.

## 7. Session and booking state separation

USSD session state and ride booking state are different concepts.

**USSD session:** started → collecting_input → awaiting_confirmation → submitted → ended / timed_out / rejected.

**Booking:** draft → submitted → validating → pending_dispatch → offer_sent → driver_proposed_fare → passenger_accepted_fare → confirmed → in_progress → completed / cancelled / expired / no_driver_available / failed.

A provider session ending is not a booking completion. A USSD timeout after submission must not cancel a valid booking or create a duplicate on retry. The passenger must be able to check status using a secure reference and verification process.

## 8. Passenger status and fare acceptance

USSD may be suitable for initiating a request, but it may not be suitable for every later interaction. Before launch, choose and test a reliable return path for:
- request reference and received status;
- driver offer and proposed fare;
- passenger acceptance or rejection;
- driver and vehicle identity;
- cancellation and support.

Possible return paths include authenticated SMS, callback/IVR, a staffed agent or the app. Do not assume SMS delivery is guaranteed. Do not expose a driver's personal phone number or sensitive passenger information in a plain-text message. Vehicle identity must be booking-bound and passenger-approved before pickup.

## 9. Proposed additive data model (design only)

Subject to schema review and migration design; this section does not authorize or apply DDL.

- `booking_channel_sessions`: opaque session ID, provider, channel, session status, started/updated/expiry timestamps, minimal state, correlation metadata.
- `booking_channel_events`: append-only event ID, provider event ID, channel, session reference, event type, received timestamp, processing result, redacted metadata.
- `booking_idempotency_keys`: unique scoped key, canonical booking reference, created/expiry timestamps.
- `booking_contact_verifications`: contact reference, verification method/provider, outcome, verified timestamp, expiry; never store plaintext OTP.
- Extend canonical booking channel metadata only after checking existing schema and compatibility.

Security expectations:
- deny public/anonymous direct writes to provider event/session tables;
- server-side service role only for the adapter, with narrowly scoped operations;
- restrict staff reads by role and purpose;
- avoid storing full phone numbers in logs;
- define retention and deletion rules before collecting real traffic;
- index provider event IDs and idempotency keys with appropriate uniqueness constraints;
- protect append-only audit history from ordinary user edits/deletes.

## 10. Failure handling

Test and explicitly handle:
- callback duplicated by provider retry;
- callback delivered late or out of order;
- user presses a menu key after session expiry;
- provider callback signature invalid;
- unknown short code or provider account;
- malformed or oversized input;
- unsupported service/city;
- ambiguous landmark;
- no eligible driver;
- booking service unavailable;
- database timeout after booking insert but before provider response;
- provider response timeout after booking insert;
- caller hangs up after final confirmation;
- caller retries after losing the final response;
- phone number is shared or recycled;
- rate-limit false positive and safe human escalation.

The key recovery rule: if the backend created the request but the provider did not receive the response, a retry with the same idempotency scope must retrieve the original request reference.

## 11. Privacy, security and compliance checklist

Before pilot:
- legal review of Nigerian telecom/USSD, privacy and consumer obligations;
- provider data-processing agreement and subprocessors review;
- clear notice explaining what data is collected and why;
- documented retention and deletion schedule;
- least-privilege endpoint credentials and rotation plan;
- callback authentication, replay protection, rate limits and monitoring;
- abuse, harassment and shared-phone scenarios tested;
- staff access controls and audit logs;
- local-language translations reviewed by fluent speakers;
- accessibility tests with basic-phone users;
- customer support and incident escalation staffed for published hours.

## 12. Pilot acceptance tests

A pilot is not ready until all pass in a real test environment:
1. Basic phone with no data bundle can reach the approved code on each target network.
2. A complete request reaches the canonical backend exactly once.
3. Invalid/unsupported locations are rejected clearly.
4. Unsupported services are not offered.
5. Duplicate callback and user retry return the same request reference.
6. No-driver outcome is honest and understandable.
7. Driver-proposed fare is not accepted without passenger consent.
8. Confirmed driver and booking-bound vehicle details reach the passenger before pickup.
9. Cancellation and support paths work end to end.
10. Session timeout, gateway outage and delayed callback recover safely.
11. Provider charges and customer-facing costs are understood and disclosed.
12. Logs contain no OTPs, passwords, payment secrets or unnecessary sensitive data.

## 13. Procurement and rollout gates

Do not select a provider solely on advertised low price. Obtain written answers for:
- Nigerian mobile-network reach and shortcode availability;
- dedicated/shared code options and provisioning lead time;
- per-session, rental, setup and aggregator charges;
- who pays USSD session fees;
- callback uptime, latency and support commitments;
- callback authentication and retry semantics;
- data residency, retention, deletion and subprocessors;
- SMS/voice fallback pricing and sender-ID requirements;
- sandbox access, test SIMs and test-network coverage;
- contract exit, number portability and service continuity.

Run a limited pilot in one city only after real driver coverage, operating hours, dispatch ownership and customer support are verified. Expand city by city based on evidence, not the list of cities configured in the app.

## 14. Current status

This blueprint is documentation only. It does not:
- purchase or provision a shortcode;
- connect a USSD/SMS/voice provider;
- create or modify database tables;
- deploy an Edge Function;
- change existing accounts or bookings;
- activate service in any city;
- claim that no-data booking is currently available.

The next engineering step is a read-only review of the existing booking schema and dispatch functions, followed by an additive migration/API design on an isolated development environment. Provider selection and any paid commitment require a separate budget and approval decision.
