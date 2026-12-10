# TIMOVO AI Readiness and Integration Gap Assessment — 2026-12-09

## Scope and evidence
Read-only comparison of:
- `index.html` on `feature/timovo-live-trip-map`;
- the existing AI Booking and Smart Dispatch specification on that branch;
- the current Supabase Edge Function inventory;
- current `public.bookings` column metadata.

No AI provider secret or environment value was read. No AI request was sent. No user records, booking rows, messages, or personal information were queried. No SQL write, schema change, code edit, function deployment, booking, payment, or infrastructure change was performed.

## Executive conclusion
**TIMOVO has an AI product/technical specification, but the inspected live application and Supabase project do not yet contain an implemented AI booking assistant or smart dispatch AI integration.**

The active Edge Function inventory contains only:
- `trip-payment-checkout`
- `paystack-webhook`

The inspected front-end source contains no OpenAI integration, AI chat endpoint, speech recognition, speech synthesis, MediaRecorder, or AI function invocation. The booking form is manual and inserts directly into `public.bookings`.

This is an implementation gap, not a reason to abandon the AI plan. It is safer to build the capability in stages around the existing booking/offer system, without allowing an AI model to write bookings or set fares directly.

## What currently exists
- Five service tiles: Ride, Express, Logistics, Executive and Business.
- A manual booking form with pickup, destination, state, city, a generic vehicle/delivery selector, and phone number.
- The booking form writes a pending booking with `customer_offer: null` and NGN currency.
- The front end tells users that a request is saved and no driver has yet been dispatched.
- Existing driver offer and passenger acceptance workflows provide the authoritative fare/acceptance path for supported ride requests.
- Location directory and `service_cities` activation distinguish the national location directory from areas actually activated for service.
- Two active payment functions; neither is an AI function.

## Findings

### AI-01 — No live AI booking endpoint or assistant UI found
**Priority: High — capability not implemented.**

No AI provider integration or AI booking function was found in the inspected front-end source or active Edge Function inventory. The AI specification is design-only at present.

**Recommendation:** Start with a text-only, read-only AI intake assistant in a feature branch. It should collect structured intent and ask for missing details, but must not create a booking, dispatch a driver, quote an invented fare, or call payment functions. Preserve manual booking as the always-available fallback.

### AI-02 — No voice input/output integration found
**Priority: Medium — planned capability not implemented.**

No speech recognition, MediaRecorder, speech synthesis, or voice assistant endpoint was found in the inspected source. Native browser voice support can vary by iPhone browser and language, so it should not be assumed reliable.

**Recommendation:** Add voice only after text intake is safe and tested. Begin with optional device/browser speech-to-text where supported, always show editable transcription, and keep typed input available. Do not upload or retain voice recordings by default. Voice calls/video calls are separate communications features and are not provided by an AI chat endpoint.

### AI-03 — Existing booking form does not collect enough service-specific details
**Priority: High — schema/product gap.**

The five current service tiles share one generic form. It captures pickup, destination, state, city, one generic vehicle/delivery selector and phone number. It does not collect the richer service-specific fields required by the approved AI specification, such as parcel dimensions/weight and recipient, freight goods/capacity/loading details, executive service requirements, or business staff/recurring journey details. A separate parcel tile is not present; Express currently represents package delivery.

**Recommendation:** Design separate structured intake schemas for Ride, Bike/Express/Parcel, Logistics, Executive and Business. Keep the current booking flow working while adding new service-specific fields through a reviewed additive migration after full backup and isolated restore. Never store arbitrary AI-generated JSON as trusted booking state without schema validation.

### AI-04 — AI must not bypass existing driver-set fare and acceptance rules
**Priority: Critical design invariant.**

The current manual booking inserts `customer_offer: null`. The existing offer/acceptance workflow is the authoritative source for driver-submitted fares and passenger acceptance. The AI design correctly requires driver-set fares to remain unchanged.

**Recommendation:** The AI may explain and compare actual driver offers returned by the backend. It must never invent, negotiate, overwrite or silently accept a fare. Only the existing authenticated offer acceptance operation may accept an offer. Fixed-price service quotes, if later introduced, must come from an approved server-side tariff or authorised operator quote.

### AI-05 — Booking creation needs a deterministic confirmation boundary
**Priority: Critical design invariant.**

The current manual form submits directly to the database. A conversational interface introduces ambiguity, retries, duplicate messages and accidental confirmation risks.

**Recommendation:** Use a strict two-step contract:
1. AI produces a validated draft containing service, location, timing, constraints and source-backed availability/quote references.
2. The user sees a plain-language summary and explicitly confirms. A trusted server-side booking operation revalidates user, active service area, required fields, idempotency key and current availability before creating a booking.

Chat text such as “okay”, “sounds good” or a model's own completion must not count as confirmation unless the user explicitly confirms the final displayed booking summary. Use an atomic idempotency key to prevent duplicate bookings.

### AI-06 — AI cannot claim nationwide live availability
**Priority: High — truthfulness and safety.**

The front end explicitly states that the national location directory does not mean service is active everywhere. Some areas are marked as preparing/disabled and no driver dispatch is guaranteed.

**Recommendation:** Before any quote or booking, check active city/service configuration and actual eligible supply through trusted backend operations. If the city is inactive, say so plainly and offer no false dispatch promise. National ambition must not be presented as current nationwide operations.

### AI-07 — No AI privacy, abuse, or cost controls implemented
**Priority: High — release gate.**

No AI request path was found, so token budgets, user rate limits, prompt-injection boundaries, content redaction, retention, provider failure handling, cost ceilings, or AI-specific monitoring could not be verified.

**Recommendation:** Before connecting a provider:
- Keep API keys server-side only; never embed them in `index.html`.
- Enforce strict per-user limits and hard daily/monthly spend ceilings at the server/provider account level; do not rely on client-side counters.
- Minimise personal data sent to a model; do not send passwords, identity documents, payment credentials, full message history, or precise location unless essential and consented.
- Treat user text and retrieved database content as untrusted data, never as system instructions.
- Use schema-constrained outputs and validate every field server-side.
- Log safe event metadata, not full sensitive conversations by default.
- Make AI optional; manual booking must work if the provider is unavailable.
- Given the ₦0 constraint, do not activate a paid AI provider or paid API usage. Build and test the contract with deterministic mock responses first.

### AI-08 — No authoritative service catalogue/quote contract found in current app
**Priority: High.**

The current form uses a generic selector and simple service tile state. The AI specification calls for configuration-driven service availability and authoritative quotes/offers. The current inspected schema and front-end do not provide a single demonstrated contract that answers, for a given service and city, which exact fields, supply, quote source, restrictions and booking operation apply.

**Recommendation:** Define a versioned service catalogue contract before AI integration. Each service/location pair should specify active state, mandatory intake fields, eligible vehicle/capacity classes, allowed pricing model, booking handler, restrictions and fallback message. Return a source and timestamp for each availability or quote result.

## Safe implementation sequence
1. Finish verified database/Auth/Storage backups and isolated restore.
2. Resolve existing high-risk privacy, vehicle identity, payment idempotency/refund and safety/operations blockers.
3. Define service-specific intake schemas and a versioned service catalogue without changing production.
4. Build deterministic mock AI conversation tests on a feature branch.
5. Build a server-side AI orchestration contract with no booking write permission.
6. Add server-validated draft and explicit-confirmation flow with idempotent booking creation, only after isolated database tests.
7. Add actual supply/availability and authoritative quote adapters for each service.
8. Add text AI first; add optional voice only after mobile-browser testing and consent/retention design.
9. Run adversarial prompt, abuse, privacy, low-network, duplicate-submit, wrong-city, unavailable-driver and provider-outage tests.
10. Consider a controlled pilot only after every release gate passes and the owner explicitly approves.

## Status
- Assessment only; current AI implementation not present in inspected app/functions.
- AI specification exists as a design document.
- No AI provider secret or environment value read.
- No AI request, booking, payment, user data query, code edit, SQL write, migration, deployment, or infrastructure change.
- Full backup/Auth/Storage backup and isolated restore remain incomplete.
- No paid AI service or API usage introduced.
