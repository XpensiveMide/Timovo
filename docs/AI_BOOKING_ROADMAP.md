# TIMOVO conversational AI booking — implementation plan

## Current behavior (do not overstate)

The current website includes an early on-device text parser that can prefill simple trip details. It does not call an AI model, check live driver availability, quote a confirmed fare, reserve a trip, or dispatch a driver. Keep that limitation visible until the real integration passes its tests.

## Target passenger experience

1. A passenger types or speaks naturally: “I need a car from Ado-Ekiti to Akure tomorrow morning.”
2. The assistant extracts service type, pickup, destination, date/time, passenger count and optional preferences.
3. It asks one clear follow-up for missing or ambiguous information. It must never invent a pickup location, driver, vehicle, fare or availability.
4. The backend validates the selected service area, booking window, vehicle category and required fields.
5. The backend checks current eligible drivers/vehicles and returns only verified live availability. If none are available, it says so and does not imply a driver is on the way.
6. The passenger sees the full request summary and confirms before any booking is created.
7. A confirmed request is created through the existing booking flow. Driver offers and passenger acceptance remain explicit; the assistant must not silently accept a fare or dispatch a driver.
8. The assistant can explain booking status and next steps using authenticated server data. It must not expose another passenger's trip or a driver's private details.

## Safe technical architecture

- Keep all model credentials in a server-side Supabase Edge Function or trusted backend. Never put an OpenAI or other model secret in index.html, local storage, or a public build variable.
- Send the model only the minimum trip details needed. Do not send identity documents, passwords, payment credentials or unrelated profile data.
- Treat model output as untrusted structured suggestions. Validate every field server-side against database constraints and the authenticated user's permissions.
- Keep booking creation behind an explicit passenger confirmation and the existing authenticated database/RPC path.
- Use deterministic backend rules for service coverage, scheduling limits, driver eligibility, approved vehicle matching, fares and dispatch. The model may interpret language; it must not make those decisions.
- Provide a normal form fallback if the AI service is unavailable, expensive or rate-limited.
- Add rate limits, abuse controls, request logging without unnecessary personal data, and clear error handling.

## Acceptance tests before launch

- Natural-language examples for rides, motorcycle delivery, vans/trucks and scheduled trips.
- Missing pickup/destination/time prompts for clarification rather than guessing.
- Invalid or inactive towns are rejected clearly.
- No available eligible driver returns “no driver currently available”; it never creates a false assignment.
- The assistant never books or dispatches before explicit passenger confirmation.
- Tampered model output cannot bypass server validation or database permissions.
- A passenger cannot read another user's bookings or driver details.
- AI outage and timeout fall back to the standard booking form.
- Test costs, rate limits, privacy disclosures and retention are approved before public release.

## Release status

**Planned, not integrated.** The current on-device parser is only a prototype. Implement this after the isolated hosted staging environment and authenticated passenger/driver journey are available. Do not deploy a model key to the public website.
