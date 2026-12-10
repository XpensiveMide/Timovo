# TIMOVO ANY-NETWORK BOOKING SYSTEM — PRODUCT AND TECHNICAL SPECIFICATION
**Date:** 9 December 2026  
**Status:** Product specification; no USSD/SMS/voice provider connected and no live booking-channel implementation  
**Repository branch:** `feature/timovo-live-trip-map`

## 1. Product promise

TIMOVO should make ride requests accessible to people who:
- have a smartphone and mobile data;
- have a smartphone but no active data bundle;
- have a basic/feature phone without an app;
- have intermittent or weak data connectivity;
- need assistance from a human booking agent.

The product goal is broad access, not a misleading promise that a ride can be dispatched with absolutely no communications signal.

**Core truth:** No mobile data is required for USSD, SMS, or a phone call, but those channels still require cellular network coverage. A phone that is completely offline, switched off, or outside all cellular coverage cannot send a request to TIMOVO. The app can save a draft locally and submit it when connectivity returns, but that is not a live booking.

## 2. Booking channels

### A. TIMOVO smartphone app — online
- Full booking flow, map/location assistance, service selection and status.
- Use GPS only with permission; always allow manual pickup and destination entry.
- Do not require a map to complete a booking.
- Keep the existing driver-proposed-fare / passenger-acceptance model.
- Show clear request and confirmation states.

### B. TIMOVO app — no data / temporarily offline
- Let a passenger prepare a booking draft locally.
- Save only the minimum necessary data, securely and with a short expiry.
- Show a clear “Saved on this phone — not yet sent” state.
- When data returns, ask the passenger to review and explicitly submit; do not silently dispatch a stale request.
- Recheck service-area availability, pickup, destination, fare rules, consent and idempotency on the server.
- Do not promise an assigned driver, price, ETA, payment or confirmation while offline.
- Provide a “Call TIMOVO” route only after an actual support number is provisioned and staffed.

### C. USSD — feature phones and smartphones without data
- A short code should open a menu over the mobile operator's signalling channel, not require an app or data bundle.
- Example journey:
  1. Choose language.
  2. Choose Ride / Bike / Parcel, only where each service is genuinely active.
  3. Select city or active service zone.
  4. Enter pickup using area, landmark or approved location code.
  5. Enter destination using area, landmark or approved location code.
  6. Confirm passenger phone number and any essential trip details.
  7. Review the request summary and consent to submit.
  8. Receive a reference number and a truthful pending/accepted outcome.
- Keep menus short, timeouts recoverable and wording clear. Support English first and add validated local-language versions.
- USSD sessions can expire and may incur operator/session charges. Fees, shortcode access, network reach and service terms must be verified with the chosen licensed provider and mobile networks.
- Never use an unapproved code or advertise USSD before it has been provisioned and tested.

### D. SMS
- Provide a documented SMS booking format or guided SMS interaction only after a compliant sender ID/number and messaging provider are configured.
- SMS must support a confirmation summary, booking reference, driver/vehicle details after assignment, status changes, cancellation and support instructions.
- SMS is not guaranteed instant or delivered. Track provider message IDs, delivery receipts where available, retries, expiry and failure states.
- Avoid putting sensitive identity, payment or precise live-location data in ordinary SMS.

### E. Voice / assisted booking
- Offer a human-assisted booking path through a published TIMOVO number only when a trained agent rota, call handling, privacy notice and escalation process exist.
- Later, an IVR can collect basic information and transfer to a human. AI voice assistance may help with intake but must read back the trip and obtain explicit confirmation.
- A missed call alone must never be interpreted as a confirmed booking.
- Do not claim 24/7 support unless it is staffed and measured.

## 3. One booking engine for every channel

All channels must create the same canonical booking request through a server-side booking service. Do not build separate dispatch rules for app, USSD, SMS and agents.

Canonical request fields:
- request_id / idempotency_key;
- channel (app, ussd, sms, agent, future ivr);
- passenger_id where an account exists; otherwise a verified phone identity reference;
- passenger callback number and consent status;
- service type;
- city and active service-zone identifier;
- pickup description, optional coordinates and location accuracy/source;
- destination description and optional coordinates;
- passenger count and service-specific required details;
- created_at, submitted_at, expiry_at;
- booking status and status history;
- accessibility or assistance request only when voluntarily supplied.

Do not put OTPs, passwords, raw identity documents, or payment secrets in the booking record.

### Required state model

- `draft_local`: saved only on the device; server has not received it.
- `submitted`: server accepted the request payload and issued a reference.
- `validating`: service area, required fields, account/phone verification and policy checks.
- `pending_dispatch`: valid request waiting for an eligible driver or an authorised dispatcher.
- `offer_sent`: one or more eligible drivers have received an offer.
- `driver_proposed_fare`: a driver has proposed a fare; passenger has not accepted yet.
- `passenger_accepted_fare`: passenger accepted the shown fare.
- `confirmed`: a driver has accepted the trip and the passenger has received confirmation.
- `in_progress`, `completed`, `cancelled`, `expired`, `no_driver_available`, `failed`.

A channel response must reflect the canonical server state. “Request received” is not the same as “ride confirmed.” A USSD session ending successfully is not proof of driver acceptance.

## 4. Identity, inclusion and account access

- Do not make app installation the only path to request a ride.
- For guest/USSD bookings, verify control of the callback number using a secure, provider-supported process appropriate to the channel. Do not expose account details merely because a caller knows a phone number.
- Allow a passenger to use a simple booking reference plus verified callback number to check status or cancel, subject to rate limits and identity checks.
- Avoid forcing every basic-phone passenger through email registration.
- Provide an accessible path for people who cannot read a USSD menu easily: trained human assistance when available, clear audio/IVR later, and local-language support after validation.
- Do not require precise GPS. Landmarks and approved pickup points must be supported.
- Minimise data collected and state retention periods clearly.

## 5. Driver and dispatcher delivery

- A request only becomes dispatchable after it reaches the server and passes validation.
- The driver must be eligible, verified, online, within the active service zone and have sufficiently fresh location data where proximity dispatch is used.
- If a driver has no data connection, do not show them as reliably available for app dispatch. A separately staffed dispatcher may contact an enrolled driver by voice/SMS if that operating procedure is actually staffed and auditable.
- The existing audit finding is that no available driver records currently match the six configured pilot cities. Do not market a city as operational until real driver coverage and dispatch tests pass.
- Every offer, response, fare proposal, passenger acceptance, assignment and cancellation must be timestamped and traceable.
- Before pickup, show the passenger the actual assigned vehicle details and obtain approval; a replacement vehicle requires renewed passenger confirmation.

## 6. Reliability, duplicate prevention and security

- Use server-generated booking references and idempotency keys across channel retries.
- A repeated USSD submission, duplicate SMS, gateway retry or app reconnect must not create multiple trips.
- Authenticate provider callbacks; validate signatures, timestamps and replay protection where supported.
- Rate-limit phone numbers, devices, IPs and provider sources; apply anti-spam and abuse controls without unfairly blocking shared phones.
- Encrypt traffic and protect personal data at rest; restrict staff access and log sensitive access.
- Never store USSD session secrets, OTPs or payment credentials in logs.
- Record message send attempts, provider responses, delivery receipts, call outcomes and dispatch transitions.
- Expire incomplete drafts and pending requests predictably. Do not automatically dispatch an old offline draft without passenger review and fresh confirmation.

## 7. Cost and commercial design

- “No data required” does not mean “free.” USSD sessions, SMS, voice calls, short-code rental, aggregator fees and operator charges may apply.
- Compare provider coverage, Nigerian network reach, service reliability, sender identity, pricing, data protection, callback security, support and contractual terms before selection.
- Keep channel cost visible internally. Avoid promising free USSD/SMS until the company has a funded and tested arrangement.
- Start with a low-cost pilot: one verified service area, limited channel scope, clear daily operating hours and a human escalation path.
- Do not commit to a short code or paid gateway before budget, regulatory/telecom requirements and service capacity are confirmed.

## 8. Phased delivery plan

### Phase 0 — safe foundation
- Keep existing app booking working.
- Define shared booking API, status machine, channel metadata, idempotency and audit events.
- Create channel-independent tests using simulated gateway events.
- Define city/zone service availability from verified operational data.

### Phase 1 — low-data app experience
- Add save-draft / resume flow.
- Manual pickup and destination entry without map tiles.
- Explicit “not sent” and “submitted” states.
- Retry only after user review; never auto-confirm.

### Phase 2 — assisted phone booking
- Establish a real support number, staffed hours, agent training, scripts, consent and case records.
- Agent submits into the same booking engine and reads back the reference/status.
- Do not advertise until the phone number and coverage are verified.

### Phase 3 — USSD pilot
- Select a licensed/contracted provider after price and coverage assessment.
- Obtain and provision an approved code.
- Build short menu flow and authenticated gateway callbacks.
- Pilot in one operational city/service zone with actual eligible drivers and staffed escalation.
- Test session expiry, duplicate submission, network interruption, no-driver outcome, cancellation and passenger confirmation.

### Phase 4 — SMS and IVR expansion
- Add SMS status updates and guided SMS only where delivery and cost justify it.
- Add IVR/local-language voice assistance with explicit read-back and confirmation.
- Measure successful bookings and failed contacts by channel.

## 9. Success metrics

Measure by channel and service zone:
- booking initiation and server-received rate;
- completion rate and abandonment point;
- median time from submission to first driver response;
- confirmed ride rate and no-driver rate;
- duplicate request rate;
- SMS/USSD/call delivery failure rate;
- cancellation and expiry rate;
- complaint and safety incident rate;
- cost per successfully confirmed trip;
- accessibility and language support outcomes.

Do not optimise for number of requests if the system cannot fulfil them safely.

## 10. Current readiness and explicit non-claims

Current repository/audit evidence:
- Existing app booking requires a signed-in customer account.
- Booking requests can be saved as Pending, but automatic driver dispatch has not been demonstrated.
- No SMS fallback or confirmed push delivery was demonstrated in the audit.
- No USSD provider, shortcode, IVR or staffed booking hotline is connected.
- Six pilot cities are configured, but available driver coverage was not established in the audit.

Therefore:
- No-data booking is a product direction, not a currently available feature.
- A fully offline phone cannot transmit a live booking.
- No USSD/SMS/voice booking should be advertised until provider, backend, staffing and live-driver tests pass.
- This document does not implement a gateway, alter existing accounts, or change database records.

## 11. Launch gate

A channel may be announced only when a real passenger can initiate a request through that channel, the backend receives exactly one request, a real eligible driver or staffed dispatcher receives it, the passenger gets truthful status updates, and cancellation/support work end-to-end in the target service zone.
