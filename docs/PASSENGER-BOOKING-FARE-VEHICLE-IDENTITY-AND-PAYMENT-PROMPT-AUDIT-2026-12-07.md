# Passenger Booking, Fare Negotiation, Vehicle Identity and Payment-Prompt Audit — 2026-12-07

## Scope and method
Read-only inspection of the feature branch `feature/timovo-live-trip-map`, live public schema, relevant RLS policies, triggers and function definitions. No booking was created, no passenger or driver account was accessed, no payment was initiated, and no production data or configuration was changed. This is a code/schema review, not an end-to-end real-device test or penetration test.

## Passenger journey currently implemented
1. Passenger selects a service (Ride, Express, Logistics, Executive or Business), enters free-text pickup/destination, chooses a state/city, selects a vehicle/delivery type, and supplies a phone number.
2. The browser saves the phone number to the passenger profile, then directly inserts a booking with `customer_offer: null` and NGN currency.
3. Server triggers validate the state/city and force `customer_offer` to NULL. A second trigger checks the authenticated user owns the booking, validates active service city and fare sanity, and forces pending/unassigned status.
4. Passenger sees the booking as pending and waits for driver offers.
5. Passenger can accept a driver's offered fare through `customer_accept_driver_offer`. The function locks booking, driver and offer, checks booking ownership/status, driver approval/availability and service-area match, sets agreed fare and assigns the driver.
6. Passenger sees the agreed fare and, while booking status is accepted and payment is not succeeded, sees a Paystack checkout button.
7. For accepted/arrived/in-progress trips, the app attempts to display driver details, vehicle information, location, chat and safety reporting.

## Positive protections verified
- Passenger cannot set their own fare: the browser sends NULL and the server-side location trigger also resets customer_offer to NULL.
- New bookings are forced to pending and unassigned by the server trigger.
- Server checks authenticated ownership, valid state/city and active service area.
- Offer acceptance is a database RPC with row locks, checks passenger ownership and driver eligibility, assigns the agreed fare, rejects competing offers for the booking and marks the selected driver unavailable.
- Passenger-facing UI says that submitting a booking does not automatically dispatch a driver.
- Inactive areas are labelled as coming soon and the message says no driver will be dispatched until local operations launch.
- Payment button is shown only after an agreed fare exists and booking is accepted; it is not shown for pending or cancelled/completed trips in the inspected rendering logic.
- The checkout Edge Function independently checks booking ownership/status/assignment/fare and derives the amount from the database, as recorded in the separate payment audit.

## Findings and release risks

### P0 — Duplicate booking on repeat tap or uncertain network response
The booking submit handler has no in-flight guard, disables no submit button, and supplies no stable idempotency key. It updates the profile phone first and then inserts a booking. If the passenger double-taps, retries after a slow response, or loses the response after the database accepted the insert, multiple bookings can be created. The earlier mobile reliability review independently identified the same pattern.
**Required:** server-issued or client-generated stable booking request key with a unique database constraint and atomic create/retrieve semantics; client in-flight protection; after uncertain network response, reconcile by request key before offering retry.

### P0 — Requested vehicle is not bound to the accepted offer or actual vehicle
The booking stores `vehicle_type`, but `driver_offers` has no vehicle ID. The acceptance function does not compare the requested vehicle with a specific approved vehicle. The passenger identity RPC selects the driver's latest vehicle by created_at, not a vehicle bound to this booking. It can therefore display a different vehicle if the driver adds or changes a vehicle after acceptance. Vehicles have no colour or approval lifecycle in the inspected schema.
**Required:** vehicle-specific verification; bind exact approved vehicle to offer and booking within the acceptance transaction; immutable booking vehicle snapshot (type, make, model, colour, plate, relevant permit/verification state); prohibit silent substitution and require passenger consent to a revalidated replacement.

### P1 — Driver identity card may be incomplete or misleading
The card displays driver name, verified label, make/model/type and plate, but not colour. Missing plate is rendered as “Not provided”, even though a vehicle with incomplete identity should not be dispatchable. The UI's “Verified TIMOVO driver” label reflects driver verification status, not necessarily approval of the exact vehicle being used.
**Required:** do not allow dispatch until the exact vehicle is approved and all mandatory identifiers are present; show driver and vehicle verification separately; show colour and a clear mismatch/report control.

### P1 — Fare and payment timing need clearer passenger consent
The passenger is told the driver will set the fare, but there is no visible explanation before submission that the passenger will be asked to accept or decline a driver's price. The agreed fare is displayed once assigned. The checkout button appears for an accepted booking, before the driver has arrived, with no explicit payment-timing explanation or cancellation/refund summary beside it. The button label says secure checkout, but that does not itself establish payment completion or refund eligibility.
**Required:** explain fare negotiation before submission; show driver offer amount, currency, and explicit accept/decline choice; show total payable and what it covers; state when payment is due; disclose cancellation/refund rules before payment; only show “paid” after verified server confirmation. Do not imply escrow or driver payout protection unless implemented and tested.

### P1 — Free-text pickup/destination can be ambiguous
Pickup and destination are plain text fields. No map pin/geocoding, address validation, pickup notes, route preview, distance estimate or clear distinction between pickup and destination confirmation was found in the passenger form.
**Required:** add map pin/place selection and a confirmation summary, while keeping typed landmark/address fallback; let passenger add safe pickup instructions; make city/state coverage match both endpoints where required.

### P1 — Service selection and vehicle/delivery controls are not context-specific
The same “VEHICLE / DELIVERY” select is shown for all services and includes motorcycle, cars, van and truck. The form uses a shared vehicle list for ride and logistics/delivery services. The UI changes heading but does not show tailored package details (dimensions/weight, recipient, parcel description, fragile/restricted goods declaration, delivery proof) or passenger-specific ride details.
**Required:** separate validated service schemas and screens; only show compatible vehicle choices; collect required delivery sender/recipient and parcel fields before accepting a logistics booking; enforce restrictions server-side.

### P1 — Service city validation has inconsistent predicates
The location validation trigger checks state/city/country; `validate_new_booking` checks whether any service_cities row has the same city and is_active, without matching the state/country in that check. The first trigger does validate the Nigerian state/city, but the active check should use the full normalized state + city + country tuple to avoid a duplicate city name in another state affecting the result.
**Required:** one authoritative server-side service-area predicate using normalized state, city and country and active status; use it consistently for booking insert, driver offer visibility, offer creation and offer acceptance.

### P1 — Driver contact exposure should be minimized
The assigned-driver details RPC returns the driver's phone number directly to the passenger for an active trip. The current UI exposes a direct telephone link. This is functional but reveals personal contact details and cannot be revoked once copied.
**Required:** use masked/relay calling where feasible; otherwise disclose the number-sharing policy, limit access to the assigned active trip, avoid retaining it in client logs, and review post-trip access and abuse reporting.

### P2 — Offer expiry and stale offer handling are not visible in the passenger experience
The offer list displays status and creation time, but no expiry or “valid until” value. The inspected offer schema has no expiry column. A stale offer can remain visible until another state transition or refresh, though the acceptance RPC rechecks pending status and current eligibility.
**Required:** define a server-side offer expiry time, automatically expire offers, display a countdown/deadline and reject expired offers atomically.

### P2 — Payment status display needs stronger reconciliation UX
The UI reads payment attempts and displays the latest attempt per booking. It only shows a pending status message while the trip is active and does not clearly distinguish a failed/expired attempt or a verified refund. Payment return messaging correctly says to refresh and wait for Paystack verification. The broader payment audit found no canonical booking payment state, ledger, refund workflow or payout reconciliation.
**Required:** use one canonical server-derived payment state, show pending/failed/succeeded/refunded distinctly, reconcile after return/webhook/network interruption, and block duplicate payment attempts atomically. Keep public payments disabled until the separate payment NO-GO findings are closed.

## Recommended acceptance tests before release
- Rapid double tap, slow connection, lost response after successful insert, and retry produce exactly one booking.
- Customer cannot set a fare by editing browser payload or calling the REST endpoint directly.
- Inactive or mismatched state/city is rejected by server, including duplicate city names across states.
- Only eligible drivers in the exact active service area can offer.
- Passenger sees offer amount and currency and must explicitly accept; accepted fare is immutable absent a documented mutual change flow.
- Driver cannot accept/assign a vehicle that does not match the requested service/vehicle class.
- Passenger always sees the exact booking-bound approved vehicle, including colour and plate; a vehicle change requires revalidation and passenger consent.
- Two simultaneous offer acceptances yield one assigned driver and one accepted offer.
- A cancelled, completed, expired or otherwise ineligible booking cannot accept a new offer or start checkout.
- Payment UI reflects verified server state and does not claim payment/refund/payout before confirmation.
- Ride and delivery forms enforce distinct required fields and compatible vehicle options.
- VoiceOver/TalkBack, small-screen layout, keyboard focus, network interruption and real-device iOS Safari/Android Chrome tests pass.

## Decision
**NO-GO for public ride operations and live payments.** Passenger fare ownership is correctly enforced server-side and offer acceptance has meaningful transactional checks, but duplicate booking submission, exact vehicle identity/binding, service-specific form validation, payment/cancellation clarity and payment ledger/refund gaps remain material launch blockers.

## Evidence boundary
This audit reviewed the feature branch frontend, live schema, selected function definitions, triggers and RLS policies. It did not execute malicious requests, create test bookings, test Paystack, or establish real-world driver coverage, support staffing or emergency response capability.
