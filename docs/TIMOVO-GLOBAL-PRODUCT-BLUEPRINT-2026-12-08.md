# TIMOVO Global Product Blueprint
**Date:** 8 December 2026  
**Status:** Product strategy and proposed specification — not implemented  
**Branch:** `feature/timovo-live-trip-map`  
**Production branch:** `main`

## 1. Product vision

TIMOVO is intended to become a trusted mobility and local logistics platform: one account, one coherent service experience, with rides and deliveries that can be configured for each country and city.

**Brand promise:** Every Move, Elevated.

**Customer promise:** know who is coming, what vehicle is coming, what the agreed price is, and what to do if the journey goes wrong.

**Driver promise:** clear earnings, fair rules, control over availability, safe working conditions and a meaningful way to challenge decisions.

**Operating promise:** do not open a service or city until the people, processes, insurance, legal permissions and technology exist to support it.

This is an ambition, not a claim that the current TIMOVO application already meets these standards.

## 2. Product principles

1. **Trust before growth.** Identity, vehicle, price, trip state and incident handling must be dependable.
2. **Two-sided dignity.** Passenger and driver protections are equally important.
3. **Transparent economics.** Show the full passenger price and the driver's net earnings after platform fees.
4. **Choice without chaos.** Keep driver-proposed fares where legal, but add guidance, expiry, clear acceptance and reliable fulfilment.
5. **Local by design, global by architecture.** Configure country and city rules rather than hard-coding Nigeria-specific assumptions.
6. **Low-bandwidth first.** Essential booking, trip status and support flows must work on affordable phones and unstable networks.
7. **Privacy by default.** Share only the information needed for the current service and only for as long as necessary.
8. **Human review for high-impact decisions.** Serious restrictions, safety findings and appeals need accountable human processes.
9. **No fake capabilities.** A button, database row or planned integration must never be marketed as a completed operational service.
10. **Preserve existing users and records.** Upgrade the current product without destroying accounts, bookings or other valid data.

## 3. Users and roles

### Passenger / customer
- Register and manage a basic account.
- Request a ride or eligible delivery.
- Confirm pickup, destination, service class and passenger/parcel details.
- Compare driver offers and accept one clear final price.
- See the assigned driver's identity and exact approved vehicle before pickup.
- Track trip progress when location sharing is available and fresh.
- Contact the other party through privacy-protecting channels.
- Share trip status with a trusted contact by choice.
- Report a problem, access support, review the outcome and appeal a decision affecting their account.

### Driver
- Apply with identity, licence and required documents.
- Register each vehicle separately, including its identifying details and evidence.
- Complete vehicle inspection/approval before that vehicle can receive trips.
- Declare availability and fitness for work; choose when to go online.
- See trip details and propose a fare with transparent platform deductions.
- Accept, decline or ignore requests without punishment merely for declining.
- See the passenger's relevant pickup details after a valid assignment.
- Access navigation, trip status, safety support, earnings statements and dispute/appeal routes.

### Vehicle owner / fleet partner (later phase)
- Authorize a driver to use a specific vehicle.
- Submit ownership, registration, insurance and authorization evidence.
- See only the vehicles and operational information they are entitled to see.
- Manage vehicle availability, maintenance and document renewals.
- Never gain access to passenger identity or trip history beyond legitimate operational need.

### Delivery sender and recipient
- Provide pickup and drop-off details, parcel category and permitted size/weight.
- See delivery price and expected service level before confirmation.
- Verify handover using a one-time code or other proportionate proof.
- Track status and access a clear lost, damaged, delayed or failed-delivery process.
- High-value, restricted, dangerous or regulated goods remain unavailable until lawful controls and insurance exist.

### Business customer
- Create an organization with authorized bookers and cost centres.
- Book eligible staff transport or business deliveries.
- Receive itemized receipts and monthly statements.
- Apply role limits and approved service areas.
- Keep employee personal data private from other organization members.

### TIMOVO operations and safety staff
- Work only from role-scoped queues.
- Verify drivers and vehicles independently.
- Monitor trip exceptions, support requests and safety incidents.
- Record case ownership, acknowledgement, actions, outcome and appeal.
- Use audited access to sensitive records.
- Never claim round-the-clock coverage unless a staffed rota genuinely provides it.

### Administrator
- Use strong authentication and least-privilege access.
- Perform high-impact actions with mandatory reasons and auditable records.
- Separate routine support, document review, safety investigation and platform administration where staffing permits.
- Use dual approval for especially sensitive actions once operationally feasible.

## 4. Core service architecture

The app should present a simple home screen with services enabled in the user's current city. Do not show unavailable services as if they can be booked.

### Service family A — Rides
- Bike / motorcycle where locally lawful.
- Standard car.
- Larger or multi-seat vehicle where available.
- Executive / premium ride only when a real supply pool exists.
- Scheduled and airport rides after booking reliability and support are proven.
- Intercity trips only after route, insurance, driver-rest and regulatory controls exist.

### Service family B — Delivery
- Small parcel / bike courier.
- Documents and business errands.
- Larger-item delivery only with suitable vehicles and handling rules.
- Business delivery accounts and proof-of-handover.
- No high-value or restricted-goods promise until chain-of-custody, claims and insurance are operational.

### Service family C — Business mobility
- Authorized employee rides.
- Business delivery accounts.
- Receipts, spend controls and reporting.
- Later: recurring routes and fleet management.

### Service family D — Partner ecosystem (later)
- Vehicle owners and fleet operators.
- Vehicle inspection and maintenance partners.
- Licensed insurance partners.
- Roadside assistance and other verified driver benefits.

Each service must have its own eligibility, price rules, vehicle classes, evidence, cancellation rules and support procedures. A generic booking form should not be stretched to cover every service.

## 5. Passenger experience: ideal ride journey

1. **Open TIMOVO.** The home screen shows only live services in the selected city.
2. **Set pickup and destination.** Use map selection, address search and typed landmark fallback. The passenger confirms the pin and pickup instructions.
3. **Choose service.** Show vehicle class, capacity and any accessibility limitations honestly.
4. **Review fare guidance.** Display an estimated range and explain that drivers may propose fares where negotiation is enabled. Never imply a guaranteed price before an offer is accepted.
5. **Request once.** A stable request key and server-side idempotency prevent accidental duplicate bookings.
6. **Compare offers.** Show driver rating context, verified status, vehicle class, estimated pickup time and proposed total. Do not expose unnecessary personal information.
7. **Accept one offer.** Show the exact agreed amount, payment method, platform rules and cancellation terms. The accepted offer becomes the authoritative trip agreement.
8. **Verify arrival.** Show driver photo/name and the booking-bound vehicle make, model, colour, plate and vehicle photo. Provide a clear mismatch action. No silent vehicle substitution.
9. **Travel.** Show trip state, fresh location when available, contact options and truthful safety/support status. If GPS or network is stale, say so.
10. **Complete.** Provide a receipt, route/fare summary and a way to report an issue or lost item.
11. **Feedback.** Collect separate, structured feedback on punctuality, conduct, vehicle condition and overall service. One low rating must not automatically cause severe punishment.

## 6. Driver experience: ideal work journey

1. **Apply.** Explain eligibility, document requirements, review times and privacy.
2. **Verify person and vehicle separately.** Driver approval does not automatically approve every vehicle.
3. **Register vehicle.** Capture vehicle type, make, model, colour, plate and locally required identifiers; collect current evidence and expiry dates.
4. **Confirm work arrangement.** Where a vehicle is rented or borrowed, collect valid owner authorization or agreement evidence.
5. **Accept standards.** Show plain-language conduct, road safety, fatigue, privacy, cancellation and trip-status rules. Record version and acceptance.
6. **Go online voluntarily.** Availability must be honest. The app explains active-city and vehicle eligibility.
7. **Review request.** Show destination/distance information permitted by policy, passenger pickup, expected time and any relevant service needs.
8. **Propose fare.** Show the passenger-facing amount, commission/platform fee and estimated net earnings before submission.
9. **Complete trip.** Enforce valid state transitions and exact vehicle identity.
10. **Receive earnings statement.** Show gross fare, each deduction, cash/card status, platform balance and payout status separately.
11. **Get support.** Driver can report passenger abuse, unsafe conduct, false reports, vehicle issues or payment disputes and can appeal restrictions.

## 7. Fair fare and affordability system

### Passenger price transparency
Every fare screen should distinguish:
- Driver-proposed fare or fixed fare.
- Platform fee, if charged to passenger.
- Toll, parking or other permitted pass-through costs.
- Discount or promotion and who funds it.
- Total payable and payment timing.
- Cancellation fee conditions and exceptions.

No post-acceptance increase without passenger agreement and a recorded reason. Any extra charge must be lawful, explained and auditable.

### Driver earnings transparency
Before accepting a trip, drivers should be able to see:
- Gross fare.
- Platform commission or fixed fee.
- Estimated net earnings.
- Any payment processing deduction, if applicable.
- Whether the trip is cash, wallet or electronic payment.
- Rules for tolls, waiting and cancellation compensation.

Drivers should not be penalized simply for declining work, going offline or setting a reasonable minimum. Repeated accepted-trip no-shows, fraud and substantiated misconduct can be reviewed separately under published rules.

### Pricing model to test
Do not decide a universal commission before measuring city economics. Model at least:
- Low, medium and high demand periods.
- Short and long trips.
- Fuel and maintenance cost.
- Vehicle rental/owner share.
- Driver unpaid waiting time.
- Payment processing and support costs.
- Insurance and tax obligations.
- Platform contribution margin.

Test a low transparent commission, a capped fee and a fixed booking fee in simulations and controlled research before choosing. Any subscription option is a later experiment, never a prerequisite for drivers to earn.

**Affordability means a sustainable total cost, not the lowest advertised fare.** Do not subsidize trips indefinitely from money the business does not have.

## 8. Trust, safety and conduct

### Mutual conduct code
Applies equally to drivers, passengers, staff and partners:
- No threats, harassment, intimidation, discrimination, violence or unwanted contact.
- No physical aggression, property damage, retaliation or coercion.
- Respect personal boundaries, privacy and lawful instructions.
- No discrimination based on protected characteristics.
- No unsafe driving, intoxication, fatigue-related unsafe work or deliberate route/fare deception.
- No false identity, unauthorized vehicle substitution or misuse of trip information.
- No retaliation against someone for making a good-faith report.

### Incident categories
Support should cover accidents, medical emergencies, threats, physical assault, harassment, robbery, unsafe driving, identity mismatch, vehicle mismatch/condition, payment dispute, property damage, lost property, delivery loss/damage and other concerns.

### Real response process
Each report should have:
1. Received timestamp and truthful receipt status.
2. Severity and urgency classification.
3. Named case owner or monitored queue.
4. Acknowledgement target based on actual staffing.
5. Evidence preservation and access log.
6. Escalation route and emergency guidance.
7. Decision with reason and reviewer.
8. Follow-up and appeal/review path.
9. Closure reason and retention schedule.

An in-app notification is not proof a human has seen a report. Public emergency services and TIMOVO support must be clearly distinguished. Do not advertise 24/7 response until tested staffing exists.

### Fair enforcement
Use proportionate steps: education, warning, temporary limitation, suspension or permanent removal depending on evidence and severity. Serious immediate risks may justify temporary protective action, followed by prompt human review. Give the affected person a reason and an appeal route where doing so does not compromise safety or an investigation. Do not automatically suspend someone solely because an allegation was submitted.

## 9. Exact vehicle identity standard

Before a driver can receive trips, each vehicle must have a separate lifecycle:
- Draft / submitted.
- Under review.
- Approved.
- Rejected with reason.
- Suspended or expired.
- Reinstated after review.

Vehicle record should include required identity fields, registration and insurance evidence, relevant inspection/roadworthiness proof, document expiry, reviewer and review timestamp. Additional fields such as VIN/chassis should be required only where legally appropriate and operationally justified.

At offer acceptance, bind the approved vehicle ID and an immutable snapshot of the passenger-visible identity to the booking. Prevent edits or deletion during an active trip. Any substitution requires a new approved vehicle and passenger consent before the trip begins. Preserve historical trip identity.

## 10. Reliability and network behaviour

- Stable idempotency key for booking creation, offer submission, acceptance, cancellation and payment intent.
- Clear expiry for pending bookings and driver offers.
- Race-safe one-active-trip-per-driver rule.
- Server-authoritative trip state machine.
- Reconnect and resume recovery after app backgrounding, phone lock or network loss.
- Reconcile uncertain actions before retrying.
- Show last location update time and accuracy; hide stale markers after a defined threshold.
- Server-side expiry for location records and privacy-safe cleanup.
- Explicit states for queued, sent, delivered and acknowledged communications.
- Offline-friendly drafts and clear retry behaviour where safe.
- No duplicate charges or duplicate bookings from rapid taps, multiple tabs or lost responses.

## 11. Communication and privacy

### Core launch
- In-app trip messages with booking-scoped access.
- Privacy-protecting call relay only if a reliable provider and lawful process are available.
- Trusted-contact trip sharing by explicit consent.
- Safety/support contact with clear service hours and response expectations.

### Later capabilities
- Voice notes after moderation, storage and retention design.
- Voice/video calling only after abuse controls, consent, signaling security and bandwidth tests.
- Live location sharing only during a valid trip, with visible controls, freshness indicators and server-side expiry.

Do not expose personal phone numbers by default. Do not keep location, voice or video longer than justified by service, safety and law.

## 12. Delivery-specific controls

Delivery must not be a renamed ride booking. It needs:
- Sender and recipient names/contact methods with privacy protection.
- Parcel description, category, dimensions/weight and restricted-item declaration.
- Price, pickup and delivery window.
- Pickup confirmation and recipient one-time handover code.
- Proof of handover that minimizes collection of unnecessary personal data.
- Failed-delivery, recipient-unavailable, return-to-sender and damage workflows.
- Clear liability limits and claims process backed by actual insurance.
- Chain-of-custody and stronger controls before high-value goods are permitted.

Start with a narrow set of ordinary, low-risk parcels in a limited service area.

## 13. Global configuration and expansion

Build a country/city configuration layer for:
- Currency, rounding, taxes and payment rails.
- Legal fare model: negotiated, fixed, regulated or hybrid.
- Local vehicle categories and licensing.
- Driver/vehicle document requirements and verification providers.
- Insurance, claims and roadside assistance.
- Emergency numbers and escalation partners.
- Privacy, data residency, retention and user rights.
- Language, accessibility and local support.
- Service boundaries, operating hours and city launch status.
- Cash availability and local payment rules.

Use a common core data model with localized policy/configuration. Avoid country-specific assumptions in shared business logic.

### City activation checklist
A city can be enabled only when:
- Local legal and regulatory review is complete.
- Required insurance is contracted and claims steps are tested.
- Driver and vehicle supply meets defined coverage thresholds.
- A trained support/safety rota is staffed for published hours.
- Emergency escalation and incident exercises have passed.
- Pickup/destination coverage and pricing are calibrated.
- Payments, refunds and accounting are reconciled.
- Accessibility and language requirements are assessed.
- A limited pilot and rollback plan are approved.

The intended Nigerian cities remain Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City, but the initial pilot should be a smaller subset selected by real driver supply and operational coverage—not by ambition alone.

## 14. Technology and operating architecture

Proposed logical components (not a directive to add vendors or paid services):
- Identity and account service.
- Country/city configuration.
- Driver and vehicle verification.
- Booking and offer marketplace.
- Dispatch and trip lifecycle.
- Location and communication.
- Safety case management.
- Pricing and driver earnings.
- Payments, refunds and ledger.
- Delivery order and proof-of-handover.
- Business/fleet accounts.
- Notifications and support.
- Analytics, audit and compliance.

Keep authorization and important business rules server-side. The mobile/web client must not be trusted to enforce driver eligibility, fare integrity, booking uniqueness, payment state or admin permissions.

For the current project, retain the existing GitHub/Cloudflare Pages/Supabase foundation while it is assessed and repaired. Do not migrate platforms merely to make the architecture diagram look sophisticated. Any future vendor must be justified by security, reliability, legal fit and total cost.

## 15. Accessibility and inclusion

- Clear language and readable typography.
- Large touch targets and visible keyboard focus.
- Screen-reader labels and logical focus order.
- Support for low-bandwidth and interrupted connections.
- Clear errors with recovery steps, not unexplained codes.
- Landmark-based pickup and drop-off instructions.
- Do not promise wheelchair-accessible vehicles unless an actual verified supply pool exists.
- Provide language localization without changing legal meaning.
- Avoid making a smartphone-only workflow the only path for users who need assisted support.

## 16. Metrics and public accountability

Measure per city, service and time period:
- Request-to-completion rate.
- Driver offer response and passenger wait time.
- Pickup ETA accuracy.
- Cancellation and no-show rate by party and reason.
- Vehicle identity mismatch and substitution rate.
- Driver and vehicle verification coverage.
- Document expiry and renewal rates.
- Safety reports per 100,000 completed trips.
- Human acknowledgement and resolution time by severity.
- Appeal volume, turnaround and reversal rate.
- Driver net earnings per online hour after estimated operating costs.
- Passenger total cost per kilometre/minute.
- Payment success, refund time and reconciliation exceptions.
- Delivery on-time and proof-of-handover rate.
- Repeat usage, support satisfaction and accessibility issues.
- City-level contribution margin.

Set numerical targets after baseline data from a controlled pilot. Publish methodology and meaningful adverse indicators, not only positive averages. Protect user privacy in all reporting.

## 17. What not to build yet

To avoid expensive distraction, do not prioritize:
- Global expansion before one city works reliably.
- A large super-app home screen with services unavailable locally.
- Voice/video calling before abuse, consent and retention controls.
- High-value delivery before claims and chain-of-custody.
- Wallet, lending or driver credit before financial controls and consumer safeguards.
- Paid subscriptions before user research and unit economics.
- Expensive AI features that do not solve a measured problem.
- Dynamic pricing that passengers and drivers cannot understand.
- Automated severe account penalties without evidence, review and appeal.
- Marketing claims such as “safest”, “cheapest” or “number one” without independently supportable evidence.

## 18. Delivery roadmap and release gates

### Gate 0 — Preserve and make repair safe
- Recover exact migration provenance.
- Complete verified database and Storage backup/restore rehearsal.
- Establish isolated staging and synthetic accounts.
- Establish automated test framework and reviewed deployment path.

**No live schema changes until Gate 0 evidence exists.**

### Gate 1 — Dependable core trip
- Idempotent booking and offers.
- Offer and booking expiry.
- One active trip per driver.
- Independent vehicle approval and immutable booking identity.
- Cancellation, safe exit and reassignment integrity.
- Location freshness and reconnect recovery.

### Gate 2 — Accountable operations
- Staffed support and safety coverage.
- Incident case ownership, acknowledgement and history.
- Mutual conduct policy and fair appeals.
- Insurance and claims process.
- Privacy, retention and admin access controls.

### Gate 3 — Financial integrity and affordability
- Atomic payment intents and webhook finalization.
- Booking/payment state coordination.
- Ledger, receipts, refunds, payouts and reconciliation.
- Driver net earnings statements and passenger price clarity.
- City-level unit economics.

### Gate 4 — Controlled pilot
- Select one or two operationally ready cities.
- Recruit and verify a limited driver cohort.
- Run staff simulations and closed pilot.
- Monitor safety, fulfilment, price, earnings and support daily.
- Pause or roll back if thresholds or safety controls fail.

### Gate 5 — Expand services and cities
- Add delivery after delivery-specific controls.
- Add business accounts after authorization and invoicing.
- Add scheduled/intercity services only after route-specific compliance.
- Expand city by city using the same readiness checklist.

### Gate 6 — International expansion
- Choose one target country at a time.
- Complete local legal, payment, insurance, language and support readiness.
- Operate a local pilot before broad marketing.
- Reassess unit economics and trust metrics before each next market.

## 19. Decisions that should remain open until evidence exists

- Exact commission percentage and whether it varies by city/service.
- Fixed fare versus negotiated fare availability by market.
- Cash, card, bank transfer and wallet support.
- Driver payout schedule and payout partner.
- Identity verification provider and required assurance level.
- Insurance provider, limits, exclusions and premium allocation.
- Support hours and staffing cost.
- First pilot city/cities and minimum driver supply.
- Delivery parcel categories and liability limits.
- Whether fleet owners receive a separate product interface.

These decisions require local research, user interviews, legal review, supplier quotations and pilot data. Do not hard-code guesses.

## 20. Relationship to existing TIMOVO work

This blueprint consolidates and extends the existing:
- Global competitive strategy and Bolt/inDrive research.
- Prioritized repair roadmap and release gates.
- Driver onboarding and operational readiness audit.
- Passenger/driver conduct and appeals audit.
- Emergency response, location privacy and trip reliability audits.
- Payment integrity and backup/migration readiness audits.

It does not override the existing NO-GO decision for public dispatch or live payments. It is a target product specification, not evidence of implementation.

## 21. Reference material

- TIMOVO global competitive strategy: `docs/TIMOVO-GLOBAL-COMPETITIVE-STRATEGY-BOLT-INDRIVE-2026-12-08.md`
- TIMOVO prioritized repair roadmap: `docs/TIMOVO-PRIORITISED-REPAIR-ROADMAP-AND-RELEASE-GATES-2026-12-07.md`
- Exact vehicle approval and booking identity design: `docs/EXACT-VEHICLE-APPROVAL-AND-BOOKING-IDENTITY-REPAIR-DESIGN-2026-12-08.md`
- One active trip per driver design: `docs/ONE-ACTIVE-TRIP-PER-DRIVER-INTEGRITY-DESIGN-2026-12-08.md`
- Emergency assistance and incident response audit: `docs/EMERGENCY-ASSISTANCE-AND-INCIDENT-RESPONSE-AUDIT-2026-12-08.md`
- Payment integrity audit: `docs/PAYMENT-DATABASE-WEBHOOK-AND-CANCELLATION-INTEGRITY-AUDIT-2026-12-08.md`
- Backup execution feasibility checkpoint: `docs/BACKUP-EXECUTION-FEASIBILITY-CHECKPOINT-2026-12-08.md`

**Final principle:** TIMOVO becomes globally competitive by proving trust, fairness, reliability and sustainable economics in one market at a time—not by shipping the most features or making the loudest claims.
