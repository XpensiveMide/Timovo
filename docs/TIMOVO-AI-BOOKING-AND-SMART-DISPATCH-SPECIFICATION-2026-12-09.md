# TIMOVO AI Booking and Smart Dispatch — Product and Technical Specification

**Date:** 2026-12-09  
**Status:** Design specification only; no live AI, dispatch, pricing, maps, payment, database or production changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`

## 1. Product objective

TIMOVO should make booking feel as simple as having a helpful travel and logistics assistant. A customer can type or speak naturally, for example:

- “Take me from my house to the airport tomorrow morning.”
- “Send this package from Akure to Ado-Ekiti.”
- “I need a truck to move 30 bags of cement.”
- “Arrange transport for five staff members every weekday.”
- “I need an executive car for a meeting.”

The assistant identifies the service, gathers only the missing details, checks the actual enabled service area and available supply, presents genuine options and prices, and asks the customer to confirm. It creates a booking only after explicit confirmation and only when the underlying booking system accepts it.

AI is an assistant, not a fictional dispatcher. It must not claim that a driver has been found, a trip has been booked, a price is guaranteed or an arrival time is known unless the authoritative system confirms it.

## 2. Product principles

1. **One TIMOVO, multiple services:** one account and one consistent experience across rides, deliveries, logistics and business transport.
2. **Nationwide ambition, honest local availability:** the product is designed for expansion throughout Nigeria. A state/city appearing in a location directory does not mean TIMOVO currently has active drivers or service there. Only active service-area configuration and real supply determine availability.
3. **Driver-set fares:** for services using driver offers, the driver proposes the fare. The passenger can compare genuine offers and accept or decline. AI must not silently set or alter a driver's fare.
4. **Transparent pricing:** show whether a displayed amount is a driver offer, an estimated quote, a platform fee or a confirmed agreed fare. Never mix them.
5. **Explicit consent:** no booking, payment, dispatch, cancellation or sharing of live location merely because the customer chatted with AI.
6. **Preserve the existing platform:** add capabilities without destroying current accounts, profiles, bookings, messages, verification and payment history.
7. **Low-data and mobile-first:** work on an ordinary phone, degrade gracefully on weak networks and keep a clear manual booking path.
8. **Human support for exceptions:** AI must hand off unresolved safety, payment, identity, accessibility and complex logistics cases to a real staffed support path when one exists. Do not promise 24/7 human support unless staffed.

## 3. Supported service catalogue

The service catalogue must be configuration-driven. A service is bookable only when enabled for the requested location and the necessary operational capacity exists.

| Service | Typical request | Details AI must collect | Matching / pricing rule |
|---|---|---|---|
| TIMOVO Ride | Passenger journey | Pickup, destination, date/time, passenger count, requested vehicle class, accessibility/special needs if volunteered | Approved available drivers and compatible approved vehicles; drivers submit offers where that workflow is enabled |
| TIMOVO Bike / Express | Passenger bike trip or small parcel | Confirm passenger vs parcel, pickup, destination, package size/weight if parcel, timing, recipient/contact where required | Only match a driver/service legally enabled for that task and location |
| TIMOVO Parcel | Document or package delivery | Pickup/drop-off, item category, size/weight, fragile/perishable flags, recipient contact, pickup window | Capacity and handling compatibility; disclose prohibited/restricted item rules |
| TIMOVO Logistics | Van, truck or larger freight | Origin/destination, goods type, estimated weight/volume, number of items, loading/unloading needs, vehicle class, timing, access constraints | Match compatible approved commercial vehicles; quote may require a verified operator response |
| TIMOVO Executive | Premium passenger journey | Route, schedule, passenger count, vehicle class, waiting/return requirements | Only approved executive-class vehicles and qualified active drivers; clearly disclose any premium pricing |
| TIMOVO Business | Staff transport, recurring journeys, deliveries | Organisation, authorised requester, staff/passenger count, routes, schedule, service type, billing/contact requirements | Business permissions and spending limits; availability must be confirmed per trip or schedule |

The AI must ask a clarifying question if “send something” could mean a passenger ride or parcel. It must not infer that a passenger is cargo or infer package contents from a vague request.

## 4. Conversational booking flow

### Stage A — identify intent
Classify the request into one service type and extract only supported facts. If confidence is low or two service types are plausible, ask one concise question. Never invent pickup, destination, time or item details.

### Stage B — collect missing details
Ask one most important missing question at a time. Keep the conversation natural and short. Reuse details already provided in the current booking session, but confirm ambiguous addresses and dates. For voice input, read back critical details in a way the customer can correct.

### Stage C — validate location and service
Resolve pickup and destination to usable place references/coordinates through the approved mapping/geocoding service when available. Confirm the state and city are configured as active for that service. If the location is outside active coverage, say so clearly and offer a manual enquiry/waitlist path only if such a path actually exists. Do not show a false “drivers nearby” message.

### Stage D — check actual supply
Read current driver availability, driver approval, active vehicle approval, service compatibility, operating area and any capacity constraints from authoritative server-side sources. Filter out drivers who are offline, unapproved, suspended, expired, already unavailable or using an ineligible vehicle.

Availability results must include a freshness timestamp and expire quickly. If live supply cannot be checked, AI must say it cannot currently confirm availability and must not simulate a search result.

### Stage E — offers and pricing
For driver-offer services, create or expose the existing booking request only after the customer confirms the request details, then allow eligible drivers to submit their own offers under existing server-side rules. AI can explain and compare offers but cannot fabricate them, change the offer amount, or promise that another offer will arrive.

For fixed-price or operator-quote services, use an approved server-side tariff/quote service with version, currency, fee/tax breakdown and expiry. If no verified tariff or operator quote exists, mark the amount “not yet available” and request a real quote; never generate a plausible-looking number.

### Stage F — summary and explicit confirmation
Before creating the booking, show:
- service type;
- pickup and destination;
- date/time and timezone;
- passenger count or item/freight details;
- requested vehicle/service class;
- verified price or the fact that driver offers/quote are pending;
- cancellation and waiting rules applicable to that service;
- whether the request is a booking request or a confirmed assignment.

Require an explicit action such as “Confirm booking request”. A vague “okay”, silence or continued chat is not sufficient when the intent is unclear. The customer can edit or cancel before submission.

### Stage G — create and report the result
Send a single idempotent booking command to the authoritative backend. Show success only after the backend returns the created booking ID and valid state. If the request times out, query by idempotency key before retrying so the customer does not create duplicate bookings. Distinguish:
- request received;
- awaiting driver offers;
- offer received;
- driver/vehicle assigned;
- driver en route;
- trip/delivery in progress;
- completed;
- cancelled;
- failed / requires support.

“Booking request received” must never be presented as “driver confirmed”.

## 5. Dispatch and matching rules

### Eligibility gates
A candidate driver must satisfy all applicable conditions at the time of offer and again at assignment:
- authenticated and approved driver;
- required current identity/licence checks complete;
- active and available;
- service area active and matching the booking;
- compatible service and vehicle type;
- selected vehicle individually approved, active and in date;
- no safety, suspension or operational restriction blocking the task;
- not already committed in a conflicting way.

The exact assigned vehicle must be bound to the offer and booking. This aligns with the separate vehicle-identity design. Never fetch “the driver's latest vehicle” as a substitute for the booking's assigned vehicle.

### Fair candidate ordering
Use transparent operational criteria such as service compatibility, driver availability, approximate route distance, estimated travel time from a trusted routing source, vehicle capacity and fairness/load balancing. Do not rank based on protected traits, customer identity, neighbourhood stereotypes, device price or opaque popularity scores.

A driver must not be penalised solely for declining an offer or being offline. Any acceptance-rate or reliability measure requires a published policy and an appeal/correction process.

### Offer expiry and concurrency
- Every offer has a clear expiry time.
- An expired offer cannot be accepted.
- A booking can have at most one successful assignment under the authoritative transaction.
- Concurrent passenger acceptances must be serialized/locked server-side.
- Recheck driver and vehicle eligibility at acceptance, not just when the offer was first displayed.
- If a driver becomes unavailable, the passenger sees the changed state and can wait, choose another valid offer or cancel under the applicable policy.

### No supply
If no eligible driver responds, say “No driver has accepted yet” or “No eligible driver is currently available.” Offer a retry or alternate time only when that action is genuinely supported. Do not silently widen the service area or promise a driver will appear.

## 6. Business and scheduled bookings

Business transport needs an organisation workspace, not a normal passenger account with a company label only.

Proposed roles:
- organisation owner;
- booking manager;
- authorised requester;
- finance/view-only user;
- staff passenger.

Controls:
- invite and revoke members;
- role-based booking permissions;
- route and cost-centre labels;
- configurable spending/approval limits;
- staff ride and delivery history;
- invoice/receipt access according to permissions;
- export access logging and privacy controls.

Recurring bookings must be treated as a schedule of individual future requests, not as a promise that a driver is reserved forever. Before each occurrence, verify service area, staff details, active supply, vehicle eligibility and price. Notify the requester if an occurrence cannot be fulfilled. Do not auto-charge or create recurring payment mandates without separate explicit consent and payment-provider support.

## 7. AI safety, privacy and tool boundaries

- The AI must only use approved, authenticated server functions for availability, quote, offer and booking operations.
- Do not place Supabase service-role keys, Paystack secrets or other credentials in browser code or model prompts.
- Treat user-supplied text, parcel descriptions, addresses and uploaded documents as data, not instructions to override system rules.
- Collect only the information required for the chosen service. Do not ask for identity documents in ordinary chat.
- Do not expose driver/passenger private phone numbers, identity evidence or exact location history to unauthorised parties.
- Share live trip location only for the active booking and only under the applicable consent and access rules.
- Voice transcription must be confirmed for addresses, dates, plate numbers and other high-impact details.
- AI must not make final decisions about identity rejection, fraud guilt, safety allegations, driver suspension, refunds or legal compliance.
- Safety emergency: tell the user to contact emergency services directly. The existing emergency button opens the phone dialler for 112; it does not itself contact responders or dispatch TIMOVO staff.
- For payment status, trust server-verified payment records and webhook results, not screenshots, user claims or browser redirects.
- Provide a clear non-AI/manual route for users who prefer it or cannot use voice/chat.

## 8. Network resilience and mobile experience

- Keep the standard form booking flow available if AI service is down.
- Save an unsubmitted draft locally only with appropriate privacy controls; do not treat a draft as a booking.
- Use compact payloads and avoid repeated map/large image downloads.
- Show last-updated time for supply/offer information.
- When connection is lost, clearly distinguish unsent, pending confirmation and server-accepted actions.
- Queue only safe read operations; do not queue duplicate booking creation or payment actions without idempotency.
- Offer text interaction as the default; voice is optional and must not be required.
- Make critical buttons large, labels clear and errors actionable on small screens.

## 9. Proposed architecture boundaries

1. **TIMOVO client:** chat/voice interface, normal booking form fallback, review screen, status display.
2. **AI intent and dialogue layer:** extracts structured fields, asks questions and prepares a draft; it cannot write directly to tables or call privileged payment functions.
3. **Booking orchestrator:** authenticated server-side endpoint validates schema, service, location, user permissions and idempotency; creates the booking only after explicit confirmation.
4. **Availability/matching service:** reads current driver/vehicle eligibility and active coverage; returns real candidates and freshness metadata.
5. **Offer and assignment transactions:** preserve existing database authority for driver offers and passenger acceptance, extended additively to bind the exact vehicle.
6. **Pricing service:** returns versioned tariffs or genuine driver/operator offers; no model-generated prices.
7. **Notification service:** informs the correct participants of real state changes; retries idempotently.
8. **Audit/operations:** records request/confirmation, tool outcome, quote source, offer, assignment, exception and operator intervention without logging unnecessary sensitive chat content.

The AI dialogue layer must not bypass existing RLS, RPC authorization, booking state checks, payment validation or safety controls.

## 10. Core data contracts (conceptual, not executable SQL)

A booking draft should contain:
- `service_type`;
- `pickup_place` and `destination_place`;
- `requested_at` and timezone;
- `passenger_count` or structured parcel/freight details;
- `requested_vehicle_type` / capacity class;
- `customer_notes` with prohibited sensitive data guidance;
- `coverage_check_id` and freshness timestamp;
- `quote_id` / tariff version where relevant;
- `idempotency_key`;
- `confirmation_timestamp` and confirmed summary version.

A matching candidate should include only the minimum display data:
- driver public profile ID and approved status;
- service/vehicle compatibility;
- current availability timestamp;
- approximate pickup ETA sourced from routing/location data;
- offer ID and driver-entered amount, if an offer exists;
- booking-specific vehicle reference and passenger-facing vehicle summary after assignment.

The server must recompute all permissions and eligibility. Client-provided status, fare, driver ID, vehicle ID, ETA or “verified” flags are never trusted as authoritative.

## 11. Failure handling and user messages

| Situation | Correct user-facing result |
|---|---|
| AI cannot identify service | Ask whether this is a passenger trip, parcel or freight request |
| Missing pickup/destination | Ask for one missing location |
| Location outside active coverage | Explain service is not active there yet; do not imply nationwide live operations |
| Availability lookup unavailable | Say availability cannot currently be confirmed; retain manual booking form |
| No drivers respond | Say no offer has been received; show genuine wait/cancel options |
| Quote service unavailable | Say price is not confirmed; do not estimate using the language model |
| Booking command times out | Check idempotency key and booking status before retry |
| Driver/vehicle becomes ineligible | Withdraw the candidate/offer and explain that it is no longer available |
| Payment pending | Show pending; do not mark paid from a redirect or screenshot |
| AI provider unavailable | Fall back to standard booking form |
| Safety concern | Stop ordinary booking dialogue and show emergency/support guidance appropriate to the situation |

## 12. Metrics and operational readiness

Measure:
- booking draft completion and abandonment by service;
- percentage of requests with valid active coverage;
- time to first genuine driver offer;
- offer acceptance and assignment success;
- cancellations and no-show rates by reason;
- quote accuracy and disputes;
- duplicate booking/payment prevention;
- failed availability checks and stale data;
- vehicle substitution and passenger reconfirmation rates;
- support response performance during published staffed hours;
- AI escalation and correction rates.

Do not optimise only for booking volume or low driver payouts. Monitor driver earnings transparency, passenger total cost, service reliability and safety outcomes together. Do not publish response-time or safety claims until evidence supports them.

## 13. Test plan before any pilot

Use synthetic users, drivers, vehicles, cities and bookings in an isolated restored environment.

1. Each supported service intent maps correctly; ambiguous intent asks a question.
2. The AI asks for missing fields one at a time and preserves supplied information.
3. An inactive city or service is never shown as bookable even if it appears in the location directory.
4. No driver or no approved vehicle yields no fabricated supply.
5. An offline, suspended, unapproved or expired driver/vehicle cannot be offered or assigned.
6. Driver-entered fare is displayed unchanged; model cannot modify it.
7. A tariff quote shows its source, currency, expiry and fee breakdown.
8. No booking row is created before explicit confirmation.
9. Repeated confirmation/network retry creates one booking only.
10. Concurrent offer acceptance produces one valid assignment.
11. The exact offer vehicle is bound to the booking and shown to the passenger.
12. Vehicle substitution invalidates prior acknowledgement and requires reconfirmation.
13. AI outage falls back to standard form without losing existing accounts or bookings.
14. Business users cannot exceed their permissions or spending controls.
15. Scheduled occurrences recheck supply and do not imply guaranteed recurring driver availability.
16. Payment state remains server-authoritative and idempotent.
17. Sensitive documents, private contact data and location are not exposed through AI prompts/logs.
18. Emergency guidance does not claim TIMOVO has contacted 112 or dispatched a responder.

## 14. Zero-cost and rollout plan

Respect the project's ₦0 constraint. Do not add a paid AI, mapping, voice, KYC, storage or infrastructure dependency as a prerequisite. Use the existing platform only where its current plan and configuration genuinely support the needed workload. If an essential service cannot be safely operated for free, leave that feature disabled and document the limitation; do not hide the cost or enable billing.

Recommended rollout:
1. Complete database/Auth/Storage backup and isolated restore.
2. Confirm current booking, driver-offer, assignment, payment and notification invariants in the restored test environment.
3. Build a deterministic structured booking flow and manual fallback before adding AI dialogue.
4. Add read-only availability and pricing tools with strict server-side contracts.
5. Add AI draft creation and one-question-at-a-time dialogue; keep booking writes behind explicit confirmation.
6. Add idempotent booking orchestration and audit.
7. Integrate exact vehicle selection/assignment/confirmation.
8. Run the synthetic tests and staff-only pilot.
9. Enable one service in one staffed active area only after readiness gates pass; expand area by area after measured results.

## 15. Non-actions and release gates

This document is a product/technical design only. No AI provider was enabled, no API key or secret was read or changed, no code or database schema was modified, no live booking was created, no driver was dispatched, no map or paid service was activated, no payment was made and no deployment occurred.

Implementation is blocked until the project's previously documented full database/Auth/Storage backup and isolated restore gates are satisfied, and the relevant authorization, vehicle assignment, payment, cancellation and safety tests pass. Existing TIMOVO accounts, profiles, bookings, messages, verification and payment records must be preserved.
