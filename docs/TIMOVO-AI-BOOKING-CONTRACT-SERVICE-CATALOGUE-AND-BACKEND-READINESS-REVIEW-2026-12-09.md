# TIMOVO AI Booking Contract, Service Catalogue and Backend Readiness Review

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Project: `XpensiveMide/Timovo`  
Method: Read-only comparison of the current front-end booking flow, public database catalog, active Supabase Edge Function inventory, and existing AI booking specifications. No AI provider was called, no secrets were read, no user rows were queried, and no code, database, function, account, payment or deployment was changed.

## Executive conclusion

TIMOVO's AI booking direction is already well specified in the existing product documents, but the current application is not yet ready to let an AI assistant create or confirm bookings.

The current front end still submits a generic booking form directly to `public.bookings`. The active Supabase Edge Function inventory contains only `trip-payment-checkout` and `paystack-webhook`; there is no AI intake, quote, availability or booking-confirmation endpoint. The database has the basic booking, driver, vehicle, service-city and driver-offer records, but the inspected booking shape does not yet represent the full service-specific data needed for parcel, freight, scheduled, executive and business bookings.

**Recommended next step:** build a text-only AI intake prototype that creates a draft only. Do not connect an AI provider or allow the assistant to write to the live booking table until the backup/restore gate, service-specific data contract, dispatch privacy boundary, vehicle binding, fare/payment integrity and explicit confirmation operation are ready.

## 1. Current implementation verified

### Front end
The current `index.html`:
- Presents five service choices: Ride, Express, Logistics, Executive and Business.
- Uses one shared form with pickup, destination, state, city, vehicle/delivery selector and phone.
- Updates the signed-in user's profile phone before submitting a booking.
- Directly inserts a booking row with customer ID, service type, pickup, destination, city, state, vehicle type, `customer_offer: null` and NGN currency.
- Shows a message after the insert, including a message that no driver has yet been dispatched.
- Does not contain an AI provider call, AI chat interface, AI endpoint call, speech recognition, speech synthesis or media-recording integration in the inspected source.

### Active Edge Functions
The current Supabase Edge Function inventory contains:
- `trip-payment-checkout` — active, JWT verification enabled.
- `paystack-webhook` — active, JWT verification disabled for the provider webhook.

No AI booking, geocoding, routing, live quote, service-catalogue or availability endpoint appeared in the active function inventory.

### Database shape
The inspected `public.bookings` columns include:
- Customer, service type, pickup, destination, city and state.
- Optional vehicle type and customer offer.
- Currency, status, assigned driver and agreed fare.
- Created, arrived, started, completed and cancellation timestamps.

The inspected booking row does not contain dedicated fields for scheduled pickup time, passenger count, parcel recipient and item dimensions, freight weight/volume, loading requirements, recurring business schedules, accessibility needs, quote source/expiry or an AI draft/confirmation reference.

The inspected `service_cities` table has city, state, country and one `is_active` flag. It does not show per-service activation or operational capacity settings. The `driver_offers` table records booking, driver, offered fare, status and creation time; it does not show an offer expiry or a vehicle ID in the inspected columns.

These are schema observations, not a claim that no related information exists in every other table or external system.

## 2. Critical readiness gaps

### AI-01 — No trusted AI endpoint or booking assistant exists yet
**Priority: High — not implemented.**

There is no AI Edge Function in the active inventory and no AI client integration in the page.

**Required design:** AI provider calls must be server-side only. The browser sends the user's message and a short-lived conversation/draft identifier to an authenticated endpoint. The endpoint returns a validated structured draft or one clarifying question. The model must not receive database credentials, provider secrets or unrestricted database tools.

### AI-02 — Direct booking insert is not a safe AI confirmation contract
**Priority: Critical.**

The current form inserts directly into `bookings`. A conversational assistant adds ambiguity, retries, accidental confirmations and duplicate-submit risks. The current direct form path is not an AI draft/confirm boundary.

**Required design:** Separate these operations:
1. `intake`: turn natural language into a schema-validated draft; no writes to bookings.
2. `validate`: server checks required fields, service activation, coverage, allowed items/capacity and any real availability source.
3. `preview`: return a human-readable summary with source-backed quote/offer state.
4. `confirm`: accept an explicit user confirmation of that exact draft version, revalidate everything, and create one booking atomically with a server-enforced idempotency key.
5. `status`: return the authoritative booking state after creation.

A model response, a vague “okay”, or a retry must never create a booking. The confirmation operation must reject stale draft versions and duplicate idempotency keys.

### AI-03 — Service activation is too coarse for the intended catalogue
**Priority: High.**

The inspected `service_cities` model exposes a city-level active flag. TIMOVO intends multiple service categories, each with different driver qualifications, vehicles, capacity and operating rules. A city can have ride drivers but no parcel courier or freight capacity.

**Required design:** A server-owned service catalogue should define, per city and service:
- Enabled/disabled status and public explanation.
- Required intake fields and validation rules.
- Permitted vehicle classes and driver qualifications.
- Whether the service uses driver offers, a fixed tariff or an operator quote.
- Operating hours, capacity and restrictions.
- A freshness timestamp and the source of availability.
- The authoritative booking handler.

Do not infer that every service is active because a city is active.

### AI-04 — No live supply/availability contract exists for the assistant
**Priority: Critical.**

The existing driver workflow has availability and offers, but the reviewed database shape does not establish a complete server-side availability response with freshness, eligible vehicle identity, service capability and a reliable expiry. Existing reviews also identify stale availability/location and dispatch recovery concerns.

**Required design:** A trusted availability operation must re-check driver approval, current availability, active service area, service-specific capability, exact approved vehicle, active-trip conflict and recent location freshness. Return only a minimal dispatch result with a server timestamp and short expiry. If this source is unavailable or stale, the assistant must say it cannot confirm supply.

### AI-05 — Service-specific intake is missing from the booking record
**Priority: High.**

One generic form cannot safely capture all service details. A parcel and a passenger ride are not interchangeable; a truck request needs capacity and loading data; recurring business journeys need schedule and authority.

**Required design:** Versioned, typed service-specific schemas with server-side validation. Prefer additive relational tables/columns for structured operational facts and references to uploaded evidence where needed. Do not treat arbitrary model-generated JSON as trusted booking state. Do not add all service fields as nullable columns without a clear data model.

### AI-06 — Fare authority must remain outside the model
**Priority: Critical invariant.**

The existing product rule is that drivers propose fares and passengers accept or decline for services using driver offers. The AI must not invent or negotiate a fare, silently accept an offer, or convert a rough estimate into a confirmed price.

**Required design:** For driver-offer services, the assistant can explain actual persisted offers only. For any future fixed-price service, a separate server-side tariff or authorised operator quote must return amount, currency, fee/tax breakdown, source/version and expiry. Payment must use the authoritative agreed fare and booking state, never model text.

### AI-07 — Exact vehicle confirmation is not yet linked to the booking/offer
**Priority: Critical safety dependency.**

The existing vehicle-identity reviews found that the booking does not yet carry an immutable selected vehicle binding and the current lookup can use the driver's latest vehicle. The AI must not present a vehicle as assigned merely because a driver profile has a vehicle.

**Required design:** Bind the exact approved vehicle to the driver offer/assignment and booking, snapshot the passenger-visible identity, and require passenger confirmation before trip start. If the vehicle changes, obtain reconfirmation. AI can summarize the confirmed vehicle record but cannot choose or invent it.

### AI-08 — Coverage messaging must be consistent and honest
**Priority: High.**

The location selector includes nationwide directory entries and distinguishes active from preparing locations. The current inactive-area note says a user can still submit a request, while the AI design requires an explicit no-service response unless an actual enquiry/waitlist path exists. This risks implying a request is operational when no local service is active.

**Required design:** For an inactive city/service pair, do not create a normal dispatch booking. Show “not available here yet” and offer a waitlist/enquiry only if that workflow is implemented and its status is clearly distinguished from a booking request.

### AI-09 — Cost, privacy and abuse controls are preconditions
**Priority: High.**

No AI request path exists, so no user-level quotas, request size limits, cost ceiling, prompt-injection isolation, redaction, retention, monitoring or provider failure behaviour can currently be verified.

**Required design:** Keep AI optional and preserve manual booking. Enforce server-side per-account rate limits, request-size/token limits and provider spend ceilings. Minimise personal data sent to the model; do not send identity documents, payment credentials, full trip chat history or precise GPS coordinates unless strictly necessary and separately disclosed. Treat user messages and database content as untrusted input. Store minimal event metadata, not full conversations by default. Given the project's zero-budget constraint, use deterministic local/mock fixtures for the first prototype and do not activate paid API usage.

## 3. Recommended safe architecture

### Browser
- Text-first “Ask TIMOVO” interface.
- Manual service forms remain available.
- Shows one clarifying question at a time.
- Displays editable draft details and a clear “Confirm booking request” action.
- Never contains an AI provider API key.

### Authenticated Edge Function
- Verifies the signed-in user.
- Applies per-user and per-IP abuse limits.
- Calls the AI provider only when an approved provider and budget are available.
- Supplies a narrow tool set: classify service, extract fields, ask clarification, request a server-validated coverage/availability check, and format a summary.
- Cannot call payment, cancel, assign driver, accept fare, change vehicle or create booking directly during intake.
- Validates all structured output against versioned schemas.
- Redacts sensitive content and handles provider failure without blocking manual booking.

### Trusted booking/dispatch service
- Owns service activation and supply checks.
- Returns real driver/vehicle/offer data with timestamps and expiry.
- Applies existing driver-set fare and passenger-acceptance rules.
- Creates the booking only after explicit confirmation through a separate atomic operation.
- Uses a server-generated or server-validated idempotency key and returns the same result for safe retries.
- Rechecks the state at confirmation time to avoid stale availability or changed fares.

### Human support
- AI must not adjudicate safety incidents, identity disputes, payment disputes, harassment reports or account restrictions.
- Hand off only to a real support channel with a defined response process. If no staffed channel is available, say so honestly and provide the safe existing reporting route.

## 4. Minimum test matrix before any real booking write

Test in an isolated restored project with synthetic accounts only:

1. Ambiguous “send something” request asks whether this is a passenger ride or parcel.
2. Missing pickup, destination or time produces one useful clarification at a time.
3. Inactive city/service pair cannot create a dispatch booking.
4. Active city but no eligible driver returns no confirmed availability.
5. Stale driver location is not treated as live.
6. Driver-set offer amount is displayed exactly as stored and is never rewritten by AI.
7. Passenger acceptance is required through the existing trusted operation.
8. AI cannot select an unapproved or unbound vehicle.
9. User edits the draft after preview; old confirmation token is rejected.
10. Two simultaneous confirm requests with the same idempotency key create one booking.
11. A timeout followed by retry returns the original booking rather than creating another.
12. Provider outage, rate limit or malformed model output falls back to manual booking.
13. Prompt injection in user text or retrieved records cannot override tool permissions.
14. Sensitive personal information is not included in model prompts or logs unnecessarily.
15. Every result clearly distinguishes draft, request received, offer pending, driver assigned and confirmed trip.

## 5. Recommended build sequence

1. Complete full database, Auth, Storage and configuration backups and prove an isolated restore.
2. Resolve the critical existing payment, booking, vehicle-binding, dispatch-privacy and support/safety gates.
3. Define the versioned service catalogue and service-specific schemas.
4. Build a deterministic mock AI intake interface on the development branch, with no provider key and no booking writes.
5. Add schema validation and draft/preview/confirmation contract tests.
6. Implement trusted availability and idempotent booking confirmation only after database migration review and isolated testing.
7. Add a provider integration only when an affordable approved provider, server-side secret handling, quotas and spend controls are available.
8. Pilot text intake in one genuinely operational city/service with manual booking fallback and human monitoring.
9. Add optional speech input/output only after text flow reliability and privacy notices are established.

## 6. Change boundary and limitations

This review is documentation-only. No provider request, AI prompt, booking insert, offer, payment, dispatch, location request, database write, Edge Function deployment, code change or production deployment was performed. No secret values or personal records were accessed. Catalog inspection cannot prove the absence of external services or hidden integrations outside the inspected repository and Supabase project.

## Related design documents

- `TIMOVO-AI-BOOKING-AND-SMART-DISPATCH-SPECIFICATION-2026-12-09.md`
- `TIMOVO-AI-READINESS-AND-INTEGRATION-GAP-ASSESSMENT-2026-12-09.md`
- `TIMOVO-FARE-INTEGRITY-AND-PRICE-LIFECYCLE-REVIEW-2026-12-09.md`
- `TIMOVO-BOOKING-BOUND-VEHICLE-IDENTITY-ADDITIVE-DESIGN-2026-12-09.md`
- `TIMOVO-DRIVER-DISPATCH-AND-BOOKING-RELIABILITY-REVIEW-2026-12-09.md`
