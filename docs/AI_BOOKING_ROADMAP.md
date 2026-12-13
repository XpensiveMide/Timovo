# TIMOVO conversational AI booking

## Current implementation

The production website has a Cloudflare Pages Function at `/api/ai/chat` using the Cloudflare Workers AI binding and the `@cf/ibm-granite/granite-4.0-h-micro` model.

The booking mode currently:
- Accepts natural-language text and optional browser speech-to-text input.
- Extracts pickup, destination, service category, vehicle preference and a scheduling intent/date phrase.
- Carries a sanitized journey draft between clarification turns so a passenger can provide missing details without repeating the entire request.
- Validates model output against fixed service and vehicle allow-lists.
- Prefills the normal booking form and asks the passenger to review it.
- Does not create a booking, choose a driver, set a fare, accept an offer or dispatch a vehicle.
- Keeps a normal form fallback if AI is unavailable or unsupported by the browser.

The AI endpoint is currently restricted to the production TIMOVO Pages hostname. Its request limits are best-effort per Cloudflare isolate; they are not a global abuse-control system.

## Remaining work before calling this complete

1. Add authenticated server-side preflight checks for active service area and eligible driver/vehicle availability. Show aggregate counts only; never expose driver IDs or private driver details.
2. Return “no eligible driver currently available” honestly when the service area is active but no suitable driver is online.
3. Add deterministic fare guidance from completed comparable trips only when the minimum sample threshold is met. AI must never invent a fare.
4. Keep final booking creation behind the existing authenticated passenger form and explicit submit action.
5. Add end-to-end tests for multi-turn clarification, invalid/inactive towns, scheduling limits, vehicle matching, AI outage fallback and no-driver cases.
6. Test microphone permission and speech recognition on real iPhone Safari. Voice support remains optional; typed booking must always work.
7. Review rate limiting, privacy disclosures, AI cost limits and retention before public launch.

## Safety boundary

The model interprets language only. Server/database rules remain authoritative for service coverage, driver eligibility, vehicle verification, scheduling, fare calculations, offer acceptance and booking status. The AI endpoint must never be given model or payment secrets in browser code.
