# TIMOVO Passenger Booking, Price Transparency and Service-Specific Requirements
Date: 2026-12-09
Status: Product and operating specification — proposed, not yet implemented
Project: TIMOVO — Every Move, Elevated
Branch: `feature/timovo-live-trip-map`

## 1. Purpose

This specification defines what a passenger must tell TIMOVO, what TIMOVO must verify, what the driver must see before quoting, and what the passenger must review before accepting an offer.

The experience should feel simple on a phone while collecting enough accurate information to fulfil the requested service safely. One TIMOVO account can access multiple services, but one generic booking form must not pretend that a passenger ride, motorcycle courier job, parcel delivery, freight movement and scheduled business transport are the same operation.

The core fare rule remains unchanged: **the driver proposes the fare; the passenger accepts or declines.** The passenger does not bid against the driver, and AI does not invent, negotiate or accept a fare.

This document is a design specification. It does not activate services, add coverage, create a quote, change a fare, or make any live booking.

## 2. Passenger-facing principles

1. **One clear starting point:** the passenger chooses what they need to move or arrange.
2. **Ask only relevant questions:** fields change with the selected service. Do not overwhelm a passenger with freight questions when they only need a ride.
3. **No false availability:** show a service as available only when the selected city, zone, time and service have verified operational coverage.
4. **No invented price or ETA:** before a driver offers, say that a quote is being requested. Do not display a made-up estimate as a guaranteed price.
5. **Full quote before acceptance:** show the driver, exact vehicle or delivery method where applicable, scope, total, inclusions, exclusions and offer expiry.
6. **Explicit confirmation:** accepting an offer and paying are separate deliberate actions. A chat reply, silence or accidental tap is not acceptance.
7. **No hidden extras:** a fare cannot be changed after acceptance without a supported reason, a clear explanation and passenger approval.
8. **Respect privacy:** collect only what is necessary, explain location sharing and contact visibility, and do not expose private passenger details to unrelated drivers.
9. **Accessible mobile design:** short steps, readable text, clear errors, keyboard/screen-reader labels, low-bandwidth behaviour and a way to review details before submitting.
10. **Honest service boundaries:** do not imply TIMOVO operates nationwide merely because a city appears in a directory.

## 3. Service catalogue and scope

The catalogue should distinguish service types by what is being transported and the capability needed. Final names and exact service boundaries require founder approval and operational validation.

### 3.1 Ride

For transporting people in an approved passenger vehicle.

Passenger intake should include:
- Pickup point, with a clear map pin and editable address/landmark.
- Destination point, with a clear map pin and editable address/landmark.
- Pickup timing: now or a future date/time, only if scheduling is actually supported.
- Number of passengers.
- Accessibility or assistance request, optional and handled respectfully.
- Luggage amount/size if it affects vehicle suitability.
- Optional pickup note that does not contain unnecessary sensitive information.

Before acceptance, show:
- Driver identity/profile details permitted by policy.
- Exact approved vehicle make/model, type, colour, plate and current vehicle photo where available.
- Passenger capacity and relevant accessibility capability.
- Driver's offered fare and currency.
- Whether tolls, waiting or other items are included or excluded under the published rules.
- Offer expiry and pickup/arrival information only if based on a live trusted source.

Do not assign a vehicle based on the driver's most recently registered vehicle. The specific vehicle must be bound to the booking and confirmed by the passenger before pickup. A substitution requires a new identity display and reconfirmation.

### 3.2 Bike / Express courier

Use this category only for the exact service TIMOVO has approved in the selected city. A motorcycle passenger ride and a motorcycle parcel courier are different regulated and operational services; do not combine them under an ambiguous “bike” label.

For a parcel courier request, intake should include:
- Pickup and delivery addresses/pins.
- Sender name and contact method.
- Recipient name and delivery contact, disclosed to the assigned courier only as operationally necessary.
- Item description and category.
- Approximate dimensions and weight or clear size class.
- Fragile/perishable/temperature-sensitive flag where relevant.
- Declared value only if the service's insurance/claims rules require it.
- Pickup time window and delivery deadline, only where supported.
- Special handling instructions.
- Confirmation that the item is permitted under TIMOVO's published prohibited/restricted-items policy.

Before submission, explain any item restrictions and that the courier may reject a package that is unsafe, unlawful, incorrectly described or outside vehicle capacity.

Before acceptance, show:
- Courier/driver identity and approved vehicle identity.
- Delivery scope: pickup, destination, item count and size/weight class.
- Driver's offered total.
- Included/excluded services (for example, waiting, extra stops or special handling) according to approved rules.
- Expected delivery window only when supported by live operational data.
- Delivery proof method and recipient privacy rules.

Do not promise a delivery deadline based solely on an AI prediction.

### 3.3 Logistics / freight

For goods, equipment or larger cargo requiring a truck or specialist vehicle.

Intake should include:
- Pickup and destination, including access instructions where needed.
- Cargo category and plain-language description.
- Number of items/pallets/units.
- Approximate weight and dimensions or volume.
- Required vehicle/body type and capacity, if known.
- Loading and unloading arrangements; whether labour or equipment is needed.
- Loading dock/access restrictions, height/width limits and road access constraints.
- Fragile, hazardous, temperature-controlled or special-handling flags.
- Required collection/delivery window.
- Additional stops, return journey or waiting requirements.
- Contact person at pickup and delivery.
- Documents or permits only where the particular cargo and law require them.

The intake must clearly flag items TIMOVO does not accept or cannot safely carry. Hazardous, restricted, illegal or regulated cargo requires a separately reviewed policy and appropriate licensed capability; the app must not accept it by default.

Before acceptance, show:
- Exact vehicle class and approved vehicle identity.
- Confirmed cargo capacity against the submitted dimensions/weight.
- Driver/transport provider identity.
- Loading/unloading responsibilities.
- Agreed route/stops and time window.
- Driver's offered fare and clearly listed included/excluded charges.
- Any operator-quote process if the service cannot be quoted by an individual driver.

Do not claim that a vehicle can carry a load until its verified capacity and condition match the job.

### 3.4 Executive

For a higher-comfort passenger journey using a specifically approved vehicle and service standard.

Intake should include:
- Pickup and destination.
- Date/time and requested duration, if supported.
- Passenger count and luggage.
- Vehicle class preference.
- Optional meet-and-greet or special request, only if operationally supported.
- Any itinerary stops and waiting requirements.
- Contact person for corporate or third-party bookings, if applicable.

Before acceptance, disclose:
- Exact vehicle identity, make/model, colour, plate and photo.
- What the executive service standard actually includes.
- Driver identity and relevant service qualification.
- Journey duration/availability only from a reliable source.
- Driver's offered fare, included hours/distance/stops and exclusions.
- Overtime or waiting terms before the passenger accepts.

Do not use “executive” as a decorative label for an ordinary ride. The vehicle and service standards must be defined and verified.

### 3.5 Business / corporate transport

For organizations arranging employee, customer, visitor, recurring or multi-stop transport.

Intake should include:
- Organization name and authorized booking contact.
- Passenger contact, where different and necessary.
- Pickup/destination and any itinerary stops.
- Date/time, passenger count and luggage.
- One-time or recurring schedule, only if recurring bookings are implemented.
- Cost centre or purchase reference, optional.
- Billing/receipt requirements.
- Approval contact and who is authorized to confirm changes.
- Accessibility or special service requirements.

Before acceptance, disclose:
- Who is the contracting/booking party.
- Whether the passenger or organization is responsible for the fare.
- Exact vehicle and driver details.
- Fare per journey or the explicitly agreed service period.
- Cancellation, waiting, extra-stop and invoice rules.
- Whether the booking is confirmed or only a request pending operator approval.

Do not imply invoicing, monthly billing, credit terms or recurring dispatch are available until built, legally reviewed and tested.

## 4. Shared booking journey

### Step 1 — Choose the service

Show a concise service tile with:
- Plain-language purpose.
- What can be transported.
- Vehicle/capability class.
- Whether the service is operational in the selected city.
- A short restriction note or “learn more” link.

Only show an actionable booking path when the service is actually enabled for the requested city and time. A planned service may appear as “Coming later” only if the founder deliberately wants a waitlist; it must not look bookable.

### Step 2 — Confirm city and coverage

The user selects or confirms pickup city/state and map location. The server checks the exact city, zone, service category and operating status.

A city directory flag is not proof of supply. A service can be active in a city directory while no approved, available driver exists. The app must distinguish:
- Service planned.
- Service configured but not operationally verified.
- Service accepting requests with verified supply.
- Temporarily unavailable.
- Outside supported zone.

If no supply or availability source is fresh, tell the passenger plainly that TIMOVO cannot confirm a driver yet. Do not fabricate an ETA or pretend the request is dispatched.

### Step 3 — Collect service-specific details

Use a short step-by-step form. Show only the fields needed for that service and explain why a required detail is needed. Save a draft locally only with appropriate privacy controls; do not create a booking merely because a draft exists.

Allow the passenger to review and correct all information before submitting. Validate the data on the server, not only in browser form fields.

### Step 4 — Review the request

Show a summary:
- Service type and service version.
- Pickup and destination.
- Date/time or “now”.
- Passenger/cargo/parcel details relevant to the service.
- Stops and handling requirements.
- Contact details and who can see them.
- Current service availability statement.
- Clear statement: “Submitting this request asks eligible drivers/providers to send an offer. It does not confirm a driver or final price.”

The passenger explicitly submits the request. Use an idempotency key so a double tap or retry cannot create duplicate requests.

### Step 5 — Receive and compare driver offers

Each offer card should show:
- Driver/provider identity and trust/verification status, where verified.
- Rating/review information only where authentic and fairly presented.
- Exact vehicle assigned to that offer, including type, make/model, colour, plate and photo where applicable.
- Service-specific capability confirmation.
- Offered fare in NGN.
- Any approved itemized fee or optional charge.
- Total payable and who receives each component.
- Included and excluded services.
- Offer creation time and expiry.
- Relevant pickup/delivery estimate only when backed by fresh trusted data.

Comparison must not rank drivers using hidden paid placement or sensitive personal data. If the app sorts offers, explain the sorting basis (for example, price, pickup estimate, rating or verified capability) and allow the passenger to inspect all eligible offers.

Do not compare unlike offers as if they cover the same scope. A freight quote that excludes loading is not directly comparable to one that includes loading.

### Step 6 — Passenger acceptance

The acceptance screen must state:
- “You are accepting this driver's offer.”
- Exact driver/provider and vehicle identity.
- Full service scope.
- Accepted fare and currency.
- Every included/excluded fee and adjustment rule.
- Cancellation terms.
- Offer expiry.

The passenger must tap a clear accept/confirm control. The server must verify that the offer is still pending, unexpired, belongs to the booking and driver, and has not been changed. The server copies the persisted offer amount into the agreed fare. Never trust an amount sent back by the browser.

If an offer expires or changes, return the passenger to review and require a fresh acceptance. If the vehicle identity changes, require a separate vehicle reconfirmation before pickup.

### Step 7 — Payment and receipt

Payment is a separate step after the booking/offer acceptance, following the supported payment method.

For the current reviewed product:
- NGN is the supported payment currency.
- Paystack checkout and webhook verification exist.
- The browser redirect is not proof of payment.
- Only the verified server-side provider result can mark the payment successful.

Until duplicate checkout, stale attempt, webhook race, cancellation/payment reconciliation and refund gaps are fixed, do not use real customer funds in public operations.

The passenger must see:
- Amount and currency.
- Booking reference.
- Payment provider/reference where safe.
- Status: pending, succeeded, failed, reconciliation required, refund pending, partially refunded or refunded — only when the corresponding state is truly supported.
- Receipt only after authoritative confirmation.

Never tell a passenger to pay again while an earlier payment reference has an unknown outcome.

### Step 8 — Trip/delivery progress and completion

Show truthful states such as request received, awaiting offers, offer received, accepted, driver en route (only with fresh location), arrived, in progress, completed, cancelled or needs assistance.

For a passenger ride:
- Passenger checks the vehicle plate and details against the app before entering.
- Driver confirms the passenger/booking using a safe verification method.
- A vehicle substitution triggers passenger reconfirmation.
- Trip start is blocked until required checks are complete.

For a parcel:
- Record pickup confirmation and delivery confirmation.
- Reveal recipient contact only to the assigned courier when needed.
- Use a delivery proof method that avoids unnecessary exposure of recipient identity or home details.

For freight:
- Record handover, loading/unloading and delivery acceptance where required.
- Preserve the job scope and evidence for any damage or shortage dispute.

Completion must be a server-confirmed transition, not merely a client-side button animation.

## 5. Pricing and extra-charge rules

### 5.1 Before a driver offers

The passenger is requesting a quote. Do not show a fake “estimated fare” unless it comes from an approved, versioned tariff or reliable calculation source and is clearly labelled as an estimate rather than a driver offer.

For the current driver-offer model, the driver's persisted offer is the price presented for acceptance.

### 5.2 Before acceptance

Show one prominent total in NGN. If the price has components, itemize them. The customer must understand:
- The driver's trip/service amount.
- Any platform fee charged to the passenger, if approved and implemented.
- Any tax/statutory charge, only where applicable and legally reviewed.
- Any optional add-on and its price.
- What is included and excluded.
- Whether tolls, waiting, loading, extra stops or return travel are included.
- Whether payment is due now or after the service under the actual payment design.

Never add a fee that is not in the accepted offer or a separately approved, consented adjustment.

### 5.3 After acceptance

The accepted total is locked. A change is allowed only when:
1. A real change in scope or circumstance occurs.
2. The policy permits that kind of adjustment.
3. The system explains the reason and amount.
4. The passenger explicitly approves the revised amount before it applies.
5. The driver and passenger receive a durable record of the change.

If the passenger declines, do not silently charge the higher amount. Follow the published safe-completion/cancellation process.

### 5.4 No unapproved dynamic pricing

AI must not decide fares. Any future tariff/demand rule must be server-side, approved, versioned, tested for fairness and shown before confirmation. Do not use a passenger's sensitive personal characteristics, phone model, contacts or unrelated personal data to set a fare.

## 6. AI booking assistant contract

AI is an optional conversational layer over a deterministic booking system, not a separate source of authority.

The assistant may:
- Understand a request expressed in everyday language.
- Identify the likely service category and ask a clarifying question.
- Extract proposed pickup, destination, time and service-specific details into a draft.
- Explain service requirements, item restrictions and the meaning of booking states.
- Summarize a draft and identify missing information.
- Read verified driver offers and explain their differences.
- Help the passenger navigate the booking process.

The assistant must not:
- Invent driver availability, service coverage, price, ETA or vehicle identity.
- Make a booking from an ambiguous “okay” or ordinary chat reply.
- Accept a driver offer or initiate payment without explicit user confirmation.
- Change the accepted fare or add charges.
- Override driver eligibility, vehicle approval, service restrictions or server authorization.
- Treat a model-generated JSON object as trusted database state.
- expose one passenger's details or booking to another user.

### Required technical operations

1. **Intake:** receive text and return a structured draft or one concise clarification question. No booking write.
2. **Validate:** server validates fields, service activation, city/zone, restrictions and permitted capacity.
3. **Availability:** trusted service checks eligible drivers, approved vehicle, active-trip conflict, operating area and fresh availability/location.
4. **Preview:** return a human-readable summary and authoritative source status. If a source is unavailable, say so.
5. **Confirm:** require explicit confirmation of the exact draft version; revalidate and create one booking atomically with server-side idempotency.
6. **Status:** return authoritative booking, offer and payment state.
7. **Audit:** record the confirmed draft version, user, timestamp and relevant policy/catalogue versions without storing unnecessary conversation content.

The assistant should ask one question at a time when information is missing. It should allow a passenger to edit the draft and exit without creating a booking.

## 7. Data contract and versioning

The current inspected booking table does not capture all service-specific details. Do not put every possible field into one large collection of nullable columns or trust arbitrary model-generated JSON.

Recommended additive design:
- A server-managed service catalogue with service ID, version, city/zone, enabled state, operating hours, vehicle requirements, prohibited categories, intake schema version and accountable operations owner.
- A booking core record for customer, service, city/zone, pickup/destination, requested time, lifecycle state, currency and idempotency reference.
- Typed service-specific detail records (for example ride passenger details, parcel consignment details, freight cargo details, executive itinerary details and corporate booking authority).
- A versioned booking snapshot so later catalogue edits do not rewrite the original accepted job.
- A quote/offer record with driver/provider, exact vehicle ID, offer amount, currency, scope snapshot, included/excluded items, expiry and status.
- An acceptance event recording the exact offer version accepted.
- A separate adjustment event requiring reason and passenger consent.
- A secure contact/access mechanism that reveals phone or recipient details only to the assigned participant when necessary.
- A minimal AI draft record with expiry, schema version, validation status and confirmation idempotency key; avoid retaining full chat history by default.

All writes must be validated by trusted server-side code. Use row-level security and narrow RPC permissions. Do not allow a client to set an arbitrary booking status, driver, agreed fare, payment state or vehicle identity.

## 8. Error and recovery behaviour

Every step must have a human-readable recovery path.

- **No drivers:** explain that no eligible driver is currently available; allow the passenger to cancel the request or try later. Do not invent an ETA.
- **Service not active:** say that this service is not currently accepting requests in the selected zone. Do not create a live booking.
- **Location unavailable:** allow manual address/landmark entry and explain any reduced accuracy.
- **Network lost:** preserve an unsent draft safely; show whether submission succeeded before retrying.
- **Duplicate tap:** return the existing request through idempotency rather than creating another.
- **Offer expired:** explain expiry and request a fresh offer.
- **Driver cancels:** restore the request to an honest state and seek another eligible offer only if supported; never imply a replacement is guaranteed.
- **Vehicle changed:** block pickup until the passenger sees and confirms the new vehicle.
- **Payment unknown:** show reconciliation pending and prevent a duplicate charge attempt.
- **Payment failed:** show the authoritative reason where safe and a retry only after the prior reference is resolved.
- **Refund requested:** show pending until provider confirmation; do not claim refunded prematurely.
- **AI unavailable:** allow a conventional form/manual path where service operations support it. The business must not depend on AI to access a core service.

## 9. Privacy, consent and accessibility

- Explain when pickup/live location is collected, who can see it and when sharing stops.
- Do not share a passenger's live location with all drivers; disclose it only to the assigned driver at the appropriate trip stage.
- Reveal parcel recipient contact only to the assigned courier for the delivery purpose.
- Minimize identity, health/accessibility and corporate contact data; make optional fields genuinely optional.
- Do not expose driver phone numbers or passenger contact details publicly.
- Publish privacy notice, terms, cancellation and prohibited-item rules before live bookings.
- Provide a way to correct a location or booking detail before acceptance.
- Use clear field labels, visible focus, screen-reader status announcements, sufficient contrast, large touch targets and understandable validation errors.
- Support low bandwidth and avoid forcing a map pin if a passenger can provide a usable address/landmark.
- Set retention periods and deletion exceptions only after legal/privacy review.

## 10. Product analytics and quality measures

Measure service quality without collecting unnecessary personal data:
- Booking form completion and abandonment by service step.
- Percentage of requests with all required service details.
- Invalid/ineligible requests rejected before dispatch.
- Time from request to first genuine offer, based on recorded timestamps.
- Offer acceptance/decline and expiry rates.
- Passenger-reported mismatch between described and delivered service.
- Vehicle substitution and passenger reconfirmation rates.
- Cancellation reason and stage.
- Payment reconciliation, duplicate-attempt and refund outcomes.
- Parcel/freight completion and proof exceptions.
- Support contacts, response times and appeal outcomes.
- Accessibility and low-bandwidth task success.

Do not optimize only for booking conversion. Safety, accurate scope, price transparency, driver fairness and successful fulfilment matter equally.

## 11. Release gates

Do not connect an AI provider to live booking creation or launch a service category until the relevant gates pass:

- Service-specific intake fields and server validation are implemented.
- Service is operationally verified in the exact city/zone.
- Driver and vehicle capability is verified for that service.
- Fare/offer expiry, passenger acceptance and immutable event history are enforced.
- Booking idempotency and dispatch concurrency are tested.
- Vehicle assignment is bound to the booking and passenger reconfirmation works.
- Payment duplicate, cancellation, webhook and refund blockers are fixed before real-money use.
- Privacy notice, consent, prohibited items, cancellation and service terms are published and reviewed.
- Support and incident response ownership is staffed for the service hours advertised.
- Preview tests cover success, no supply, stale data, expired offers, substitutions, network retry, payment unknown, cancellation and dispute.
- Backup and restore rehearsal is completed before database migrations.
- The founder explicitly approves production migration, activation and launch.

## 12. Current status and non-promises

The existing front end uses one generic booking form for Ride, Express, Logistics, Executive and Business. The inspected booking schema does not yet capture all service-specific details. There is no verified AI booking endpoint, live routing/geocoding/ETA service, service-specific availability contract or booking-bound vehicle assignment in the reviewed implementation.

The current service-city directory is not proof of live coverage. A previous operational review found no approved, available, locally assigned driver cohort in the six proposed pilot cities at the time of that review. That snapshot must be refreshed before making coverage claims.

This specification does not promise:
- Nationwide live coverage.
- Instant driver dispatch or a guaranteed pickup/delivery ETA.
- AI voice booking or video calling.
- Fixed fares or AI-generated prices.
- Scheduled/recurring booking, corporate invoicing or freight capacity.
- Parcel insurance, guaranteed delivery deadlines or unrestricted cargo acceptance.
- Live driver availability where no trusted fresh source exists.

TIMOVO should make every step feel effortless, but never at the cost of telling a passenger something the system cannot verify.
