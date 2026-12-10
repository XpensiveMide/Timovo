# TIMOVO Passenger Experience and End-to-End Booking Journey — Product Specification

**Date:** 2026-12-09  
**Status:** Design specification only; no production code, database, account, payment, storage, infrastructure or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Budget:** ₦0 implementation path; avoid paid-only dependencies

## 1. Purpose

This document defines the passenger-facing TIMOVO experience from first visit through booking, driver selection, exact vehicle confirmation, live trip, payment, completion, review and support.

TIMOVO should feel straightforward, trustworthy, affordable and polished. It should combine the useful clarity of established ride-hailing apps with a broader transport and logistics service catalogue, while preserving the existing working platform.

The passenger must always understand:
- What service they are requesting.
- Whether that service is actually available in their selected location.
- What they will pay, or why the price is not yet known.
- Whether a driver has genuinely accepted.
- Which exact vehicle is coming.
- What stage the booking is in.
- Whether payment is pending, confirmed, failed or refunded.
- How to get help or report a safety concern.

TIMOVO's ambition is to expand throughout Nigeria and later internationally. Do not tell a passenger that service is live nationwide unless each location and service is actually enabled and supported. A national platform architecture is not the same as nationwide operational coverage.

## 2. Passenger product principles

1. **Clarity before speed:** never hide important fare, vehicle, cancellation or payment information to reduce taps.
2. **Affordable without false discounts:** show real prices and any applicable fees; do not invent discounts, surge savings or guaranteed lowest-price claims.
3. **Driver dignity:** drivers propose fares under the existing product rule; passengers can review and accept or decline. Do not pressure either side.
4. **Safety at the point of need:** make vehicle identity, trip sharing, reporting and emergency guidance easy to reach.
5. **One task per screen:** keep the primary action clear and reduce long scrolling.
6. **Honest system status:** distinguish requested, searching, offer received, accepted, driver arriving, arrived, in progress, completed and cancelled.
7. **Low-data resilience:** support small screens, slow networks and interrupted sessions.
8. **Privacy by default:** disclose only information needed for the booking and active trip.
9. **Accessible design:** readable text, clear contrast, large touch targets, keyboard/screen-reader labels and understandable error messages.
10. **Preserve what works:** redesign around existing authentication, profile, booking, offer, messaging, notification, safety and admin contracts. Do not delete or rename existing hooks casually.

## 3. Passenger navigation and information architecture

A focused mobile navigation model is recommended:

- **Home:** service discovery, AI booking entry and recent location shortcuts.
- **Activity:** active booking and trip history.
- **Services:** Ride, Bike/Express, Parcel, Logistics, Executive and Business.
- **Help & Safety:** support, trip reporting, safety information and emergency guidance.
- **Account:** profile, verification where applicable, saved places, preferences, privacy and sign-out.

A wallet/payment history item should appear only when the relevant payment functions are genuinely available. Do not display an empty wallet, fake balance, or “withdraw” action to passengers.

The desktop layout may use a wider navigation rail, but mobile should keep the primary actions reachable with one hand. The current single-page app uses dynamically inserted panels and existing element IDs/event handlers; implement the navigation gradually without breaking those contracts.

## 4. Home and service discovery

The home screen should immediately offer two routes into booking:
- A natural-language **Ask TIMOVO** assistant.
- A direct service selector for people who already know what they need.

Show a simple pickup/destination summary when location permission is granted. Permission must be optional until a feature truly requires it; allow manual address or landmark entry. Explain why location is requested and provide a way to edit the detected pickup.

Service catalogue:
- **Ride:** everyday passenger car travel.
- **Bike / Express:** motorcycle-based services only where lawful and enabled; clearly distinguish passenger transport from courier use.
- **Parcel:** send or receive an eligible package.
- **Logistics:** goods, equipment and business movement with capacity details.
- **Executive:** eligible higher-specification passenger transport.
- **Business:** staff journeys, repeat journeys and organisation bookings.

Each service card should state what it does and where it is available. Hide or disable unavailable services with an honest explanation; never let a user submit a request that the backend cannot fulfil.

Avoid relying on decorative photographs or heavy image backgrounds. Use a consistent, lightweight icon system and strong typography. Visual polish should come from spacing, hierarchy, clear maps and purposeful motion rather than large images or distracting effects.

## 5. AI booking assistant

AI booking must work across every enabled service category, not just passenger rides. It is a guided intake and booking assistant—not a fictional dispatcher.

Example requests:
- “Take me from my current location to the market.”
- “Send a parcel from Akure to Ado-Ekiti.”
- “I need a truck to move equipment.”
- “Book a car for four staff members tomorrow morning.”
- “I need an executive ride for a meeting.”

The assistant should:
1. Identify the intended service and language.
2. Ask only for missing essential details, preferably one question at a time.
3. Confirm pickup and destination, date/time, passengers or cargo, vehicle/capacity, contact and special instructions as appropriate.
4. Explain location access and let the user correct the address.
5. Check real service-area activation and genuine supply/availability.
6. Obtain actual driver-set offers or approved fixed/operator quotes, depending on service policy.
7. Show a concise booking summary and all known costs.
8. Ask for explicit confirmation before creating a booking.
9. Return the actual booking reference and current state only after the backend confirms creation.
10. Hand off to a human or explain the limitation when the system cannot fulfil the request.

Never fabricate a driver, available vehicle, fare, ETA, route, discount, booking reference or service coverage. If no real route or supply data is available, say so and request a manual alternative or explain that booking is unavailable.

Voice input/output is a future enhancement. Do not require paid AI or voice services for the initial implementation; a manual booking path must always remain available.

## 6. Booking form and location selection

The direct booking path should use a short, service-specific form.

Common fields:
- Pickup location and destination.
- State and city/service area where required.
- Requested service/vehicle category.
- Date and time for scheduled services.
- Passenger count or parcel/cargo details.
- Contact number and optional instructions.
- Accessibility or assistance requirements where the service can actually support them.

Service-specific additions:
- Parcel: package category, approximate size/weight, sender/recipient contact and prohibited-items notice.
- Logistics: cargo description, dimensions/weight or load estimate, loading/unloading access, handling needs and vehicle capacity.
- Business: organisation/contact, number of passengers, schedule, repeat frequency and authorised requester.
- Executive: requested vehicle/service class and any confirmed service conditions.

Location entry should support typed addresses and useful landmarks. Map pin adjustment may help when map support is configured, but do not block manual entry. Confirm pickup and destination in plain language before submission. Do not silently replace a user's chosen address with device GPS.

## 7. Booking request, driver offers and fare choice

The existing fare rule remains: **the driver proposes the fare; the passenger accepts or declines.**

After submission, show:
- Request received or a clear failure reason.
- Requested service, pickup and destination summary.
- A genuine waiting/search state, not an invented driver animation.
- Offers as they arrive, each clearly linked to the booking.

Each offer card should show:
- Driver's display name and verified status only when actually verified.
- Driver rating and review count only when sourced from real eligible reviews.
- Proposed fare and currency.
- Vehicle category and the exact vehicle details once the offer's vehicle binding is implemented.
- Pickup estimate only when backed by a real routing/dispatch source.
- Relevant service or capacity information.
- Any payment method restrictions or known charges.
- Accept and decline actions.

Offer comparison must not use a hidden ranking or imply that the cheapest driver is safest. Allow the passenger to compare fare, vehicle, verified identity and useful service facts. Explain when an offer expires. Do not auto-accept an offer without explicit passenger consent.

A driver offer is not a confirmed trip until the server accepts the passenger's selection and returns the accepted booking state.

## 8. Exact vehicle identity before pickup

Before the passenger confirms an offer, and again on the active trip screen, show the assigned vehicle's:
- Type and make/model.
- Colour.
- Registration/plate number.
- Approved vehicle photo when available.
- Driver name and appropriate contact route.

The vehicle must be the exact approved vehicle selected by the driver for that offer and atomically bound to the booking at acceptance. The passenger must acknowledge the vehicle before trip start.

If a vehicle is changed:
1. Stop the previous vehicle confirmation.
2. Validate that the replacement is approved, active, compatible and owned by the assigned driver.
3. Show the new vehicle identity clearly.
4. Require the passenger to confirm again.
5. Record the actor, timestamp, reason and old/new vehicle references.

If the passenger sees a different vehicle arrive, provide a prominent “This is not my confirmed vehicle” path that pauses trip start and offers contact/report options. Do not encourage the passenger to enter an unconfirmed vehicle.

This is a known implementation gap: the current offer and booking records do not contain a booking-bound vehicle reference, and the existing assigned-driver lookup can return the driver's newest vehicle. The passenger-facing design must not be released until the server-side vehicle-binding and confirmation workflow is implemented and tested.

## 9. Active trip screen

The active trip screen should be map-first when reliable route/location data exists, and status-first when it does not.

Display:
- Clear trip state and next expected action.
- Confirmed pickup/destination.
- Assigned driver and exact confirmed vehicle.
- Contact/message action supported by the actual app.
- Live location only when fresh and authorised.
- Last location update time if tracking becomes stale.
- Share-trip action where supported.
- Cancel/report/help actions with clear policy.
- Fare/payment state and receipt after completion.

Do not display a moving vehicle icon when no fresh driver location exists. Show “Location not updating” and the last successful update rather than pretending tracking is live.

Trip stages should be understandable:
- Request submitted.
- Waiting for driver offers.
- Offer accepted / driver assigned.
- Driver heading to pickup.
- Driver arrived.
- Vehicle and passenger handoff confirmed.
- Trip in progress.
- Completed.
- Cancelled or under review.

Only the server may authoritatively transition booking state. Repeated taps and network retries must not duplicate a trip, charge, cancellation or review.

## 10. Communication and passenger privacy

Offer a trip-bound message thread and contact option where implemented. Make it clear whether a call uses an in-app channel or reveals a personal phone number. Do not promise masked calls, voice notes or video calls until working and tested.

Collect only data needed for the requested service. Do not show a driver the passenger's future journeys or unrelated account data. Do not expose passenger or driver precise location outside the legitimate booking window. Restrict staff access by role and audit sensitive access.

Provide clear controls for notification permissions and explain which alerts are essential (booking and safety) versus optional marketing. Do not use contact lists or background location for unrelated purposes.

## 11. Cancellation, no-show and changes

Before cancellation, show:
- Current booking state.
- Who is cancelling.
- Any fee or refund consequence only if an approved, configured policy and payment state establish it.
- Whether a driver is already assigned or has arrived.
- A reason selector and optional explanation where appropriate.

Support distinct reasons such as wrong address, changed plans, driver/passenger no-show, unsafe situation, vehicle mismatch, parcel/cargo issue, emergency and technical problem.

Do not invent cancellation fees. Do not promise instant refunds. For a successful online payment, cancellation must enter a verified refund workflow and show the actual provider/refund status. A browser redirect or user screenshot is not proof that money was returned.

Known payment gap: the current cancellation RPCs can cancel a booking after a successful online payment without a complete refund execution/status workflow. The existing Paystack integration includes signature and provider verification controls, but this does not mean the full refund lifecycle or driver payout is operational. Keep real-money launch blocked until payment-aware cancellation, refunds and reconciliation pass tests.

## 12. Payments, receipts and history

The passenger must see the payment method before confirming payment. Show amount, currency, beneficiary/service description and any disclosed fee before redirecting to a provider.

Rules:
- Online payment succeeds only after verified provider confirmation.
- Do not treat return from a payment page as success.
- Prevent duplicate checkout/charge on rapid taps, retries or concurrent requests.
- Do not allow a cash trip to also trigger an online charge.
- Keep booking state separate from payment state.
- Show failed, pending, successful, refund pending, partially refunded and refunded states only when backed by authoritative records.
- Issue a receipt with booking reference, trip/service summary, fare, fees, payment channel, transaction reference and refund information where relevant.
- Keep a trip history with clear filters and a way to report a problem.

Do not show a passenger wallet or stored-value balance unless a compliant, auditable ledger and relevant controls actually exist. No payment card or bank credentials should be stored directly by the TIMOVO front end.

## 13. Safety, complaints and support

Help and Safety must be reachable from the home screen, booking detail and active trip.

Passenger options:
- Report incorrect vehicle or driver identity.
- Report harassment, threats, discrimination or unsafe conduct.
- Report accident, medical emergency or immediate danger.
- Report parcel loss, damage or prohibited-item concerns.
- Report payment, fare, cancellation or refund issue.
- Report a technical problem.

Every report should provide a reference and a truthful status. A report is an allegation, not automatic proof of misconduct. Protect the reporter from retaliation while ensuring fair review and appeal for the reported person.

The current emergency button opens the phone dialler to Nigeria's emergency number; it does not itself contact or dispatch emergency responders. The interface must say this clearly. Do not advertise 24/7 TIMOVO safety response until a trained team and genuine monitoring coverage are in place. Publish actual support hours and escalation route.

## 14. Ratings, reviews and feedback

Allow a passenger to rate only an eligible completed trip and the correct driver/service. Prevent duplicate reviews and abuse. Provide optional structured feedback and a free-text field with clear conduct rules.

Do not make public accusations or expose private reports in review content. Provide moderation and appeal controls. Ratings should not be used as the sole basis for automatic deactivation; account for sample size, retaliation, false reports and context.

## 15. Accessibility, localisation and inclusion

- Start with clear English and design the content system to support Nigerian English and additional languages later.
- Use plain language, not transport-industry jargon.
- Support common Nigerian address patterns and landmarks; let users correct geolocation.
- Show currency explicitly (NGN/₦) and never mix currencies silently.
- Make forms usable with screen readers, keyboard navigation and large text.
- Use sufficient contrast and never communicate status by colour alone.
- Support older phones and small screens with compressed assets and minimal animation.
- Do not assume every passenger has a bank card, constant data or a modern phone.
- Provide a clear manual route when AI, maps or location permissions are unavailable.

## 16. Visual system and interaction direction

The current frontend audit identified a long single-page layout, shared passenger/driver/admin visual structure, and the need for clearer role-based navigation. It also noted the current navy/gold/cream foundation and a separate proposed palette requiring owner approval.

Design requirements:
- Avoid an oversized photographic hero or large background pictures; the interface should remain fast and focused.
- Use a calm, premium, modern visual language with strong typography, clear service icons and a disciplined spacing system.
- Keep the palette decision separate from this functional specification; do not silently impose a new colour scheme.
- Use a light default only after contrast testing; dark mode may follow as a separately tested option.
- Use clear severity treatment for safety and payment errors without turning every panel into a bright warning.
- Use skeleton/loading states only when data is genuinely loading; provide empty states with a next action.
- Use consistent form validation, inline error recovery, confirmation dialogs for consequential actions and success states only after server confirmation.
- Avoid long scrolling; use short steps, clear sections and persistent navigation.

## 17. Reliability and network failure handling

For every important action, define:
- What the user sees while it is pending.
- What happens if the network drops.
- Whether retry is safe.
- Whether the server has already accepted the action.
- How the user can confirm the final state.

Use idempotency for booking creation, offer acceptance, cancellation, checkout and review submission. Preserve typed form content where safe. Never optimistically display a confirmed booking, paid status, refund or driver arrival before the server responds.

If the app cannot reach the backend, show a clear offline message and preserve a retry route. Do not create a local-only booking that looks confirmed.

## 18. ₦0 build and controlled release plan

No paid AI, maps, SMS, voice, KYC, analytics or storage service is required by this design. Reuse existing free-tier services carefully and do not enable billing or upgrade plans.

**Phase A — Backup and restore**
- Complete database backup, authentication export and Storage file archive.
- Restore into an isolated environment and verify schema, policies, functions, accounts and representative files.
- No production schema or front-end changes before this gate.

**Phase B — Passenger navigation and direct booking**
- Introduce role-aware navigation without breaking existing IDs, handlers or Supabase contracts.
- Improve service discovery and booking form accessibility.
- Test existing account creation/login, booking, offers and history with synthetic users.

**Phase C — AI assistant**
- Implement conversational intake for each enabled service.
- Connect it only to real service-area, availability, quote and booking endpoints.
- Test hallucination resistance, missing data, unavailable city, stale quote, duplicate confirmation and fallback.

**Phase D — Vehicle identity and trip**
- Bind exact approved vehicle to offer and booking.
- Add passenger vehicle confirmation and substitution reconfirmation.
- Test stale GPS, mismatch, driver cancellation, passenger cancellation and connectivity failures.

**Phase E — Payments, refunds and support**
- Complete idempotent checkout, payment reconciliation, cancellation/refund lifecycle and receipt.
- Prove staffed incident ownership and actual support hours.
- Do not release unfinished wallet or payout screens.

**Phase F — Small city pilot**
- Pilot only in one genuinely enabled city with real approved drivers and staffed support.
- Measure successful bookings, completion, cancellations, payment reconciliation, safety case handling, vehicle mismatch and support response.
- Expand city-by-city and service-by-service only after evidence supports it.

## 19. Acceptance tests

Before passenger release, test at minimum:
1. New and existing passenger account sign-in and recovery.
2. Manual pickup/destination entry without location permission.
3. Correct service eligibility for active and inactive cities.
4. Every service category's required fields and prohibited-item handling.
5. AI asks for missing details and never invents availability or prices.
6. Booking is not created until explicit passenger confirmation.
7. Booking retries do not create duplicate bookings.
8. Only genuine driver offers are shown.
9. Passenger can compare and decline offers without forced acceptance.
10. Driver fare and currency display correctly.
11. Exact approved vehicle is bound to accepted booking.
12. Passenger must confirm vehicle before trip start.
13. Vehicle substitution requires fresh confirmation.
14. Stale GPS is clearly labelled.
15. Only trip participants can access trip messages and location.
16. Cancellation consequences match actual policy and payment state.
17. Successful payment cannot be silently left without refund handling after cancellation.
18. Cash trips cannot be double charged online.
19. Payment success is based on verified provider events.
20. Report submission returns a reference and truthful status.
21. Emergency guidance accurately explains dialler behavior.
22. Review is limited to eligible completed trips.
23. App remains usable on a small phone and weak network.
24. Existing workflows and user data remain intact after redesign.

## 20. Known gaps and implementation status

This is a design document, not evidence that these experiences are already implemented.

Known constraints from read-only reviews:
- The current passenger booking form and offer selection exist, but the app remains a long single-page experience and needs more focused role-based navigation.
- AI booking is a specification, not a live AI assistant or dispatch service.
- Current offers and bookings do not bind an exact vehicle reference; the assigned-driver lookup may return the driver's newest vehicle.
- Passenger vehicle acknowledgement and substitution reconfirmation are not yet implemented.
- Payment checkout and verified Paystack webhook exist, but cancellation/refund handling is incomplete.
- A full wallet, driver payout system and complete refund process are not established.
- Emergency action opens the dialler; TIMOVO does not itself dispatch emergency responders.
- Full backup, authentication export, Storage archive and isolated restore remain incomplete; end-to-end synthetic tests have not been run.

No production code, database schema, user records, bookings, messages, verification documents, payments, secrets, infrastructure or deployments were changed to prepare this specification.

## 21. Decisions before implementation

1. Which services and cities are genuinely enabled for the first pilot?
2. Which map/routing capability is available within the free budget and existing platform quotas?
3. What fare and cancellation policy will be published?
4. Which payment methods are supported in the first pilot?
5. What support hours and escalation coverage can TIMOVO actually staff?
6. Which passenger details are required for each service and which can remain optional?
7. What data retention and deletion periods apply to location, messages, receipts and reports?
8. Which language/localisation requirements are needed for the first pilot?

Until backup/restore, exact vehicle binding, payment/refund tests and staffed support are proven, keep this as a blueprint and do not market unfinished capabilities as live.
