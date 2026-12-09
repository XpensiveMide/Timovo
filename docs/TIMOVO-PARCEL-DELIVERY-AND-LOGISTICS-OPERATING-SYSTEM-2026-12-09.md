# TIMOVO Parcel Delivery and Logistics Operating System

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Status: Proposed product and operating specification — not implemented or operational  
Scope: Local parcel and document delivery, business courier requests, delivery tracking, recipient handover, failed-delivery handling, cargo restrictions, driver responsibilities, claims, privacy and logistics readiness.

## 1. Purpose and service boundaries

TIMOVO should provide a reliable way to move eligible parcels and business items from a sender to a named recipient. The service must be designed around custody, identity, accurate item information, safe vehicle capability and proof of handover—not merely a pickup pin and a destination pin.

The platform should separate three service classes:

1. **Express courier:** time-sensitive small items carried by an eligible motorcycle, bicycle or other locally lawful delivery method.
2. **Parcel delivery:** approved packages carried by a vehicle class suitable for the declared size, weight and handling requirements.
3. **Freight and logistics:** larger or more complex commercial loads requiring suitable vehicles, loading arrangements, permits, insurance and specialist operators.

These classes must not be interchangeable. A courier driver is not automatically a freight operator; a passenger vehicle is not automatically suitable for cargo; and a truck registered on a driver account is not automatically approved for a particular load.

**Non-negotiable rule:** TIMOVO must not accept a delivery request until it has enough accurate information to determine whether the item is permitted, whether a qualified provider and vehicle can carry it, and whether the requested service is actually available in that city and zone.

This specification does not activate delivery, certify a carrier, provide cargo insurance, guarantee delivery times or create a live logistics service.

## 2. Service principles

- **Truthful availability:** show only services supported by approved local drivers, vehicles, operating hours and support.
- **Accurate declaration:** sender describes the item honestly, including size, weight, quantity, packaging and handling needs.
- **Safe carriage:** never pressure a driver to carry an item that appears unsafe, prohibited, leaking, damaged or materially different from the declaration.
- **Clear price:** driver proposes the fare; sender or authorised payer accepts the complete quote before dispatch.
- **Custody transparency:** record collection and handover events with appropriate evidence and timestamps.
- **Privacy:** disclose sender and recipient contact/location details only to people who need them for the delivery.
- **Fair treatment:** sender, recipient and driver have a route to report problems and submit relevant evidence.
- **No false guarantees:** an ETA, insurance cover, proof of delivery, temperature control or secure handling promise must exist operationally before being advertised.
- **Preserve existing accounts:** implementation must be additive and backward-compatible with existing users, bookings, messages, verification and payment history.

## 3. Sender booking journey

The sender should complete a short, service-specific flow.

### Step 1 — Choose the service
Choose Express Courier, Parcel Delivery or Freight/Logistics. Explain the practical differences in plain language. Do not use one generic vehicle selector to imply all cargo types can be carried.

### Step 2 — Collection and destination
Collect:
- Pickup address, map pin and useful landmark.
- Delivery address, map pin and useful landmark.
- Collection and delivery access instructions.
- Preferred collection window, only if scheduling is supported.
- Whether pickup/delivery requires stairs, loading bay, gate access or special handling.

Validate the selected locations against the service's actual operating area. Ask the sender to review both pins before submitting.

### Step 3 — Sender and recipient
Collect the sender contact and recipient name/contact method needed for the handover. Explain who can see each contact detail and for how long. Where the sender books for another person, the recipient must receive a clear delivery notification and a safe way to verify the delivery.

Do not expose a recipient's phone number to every driver or to unrelated users. Use an in-app relay or masked contact method if and when a secure, tested relay exists. Do not pretend a relay exists before implementation.

### Step 4 — Item declaration
Capture only the fields relevant to the selected service:
- Item category and plain-language description.
- Number of packages.
- Approximate dimensions and actual/declared weight where required.
- Packaging type and condition.
- Fragile, upright, keep-dry or other handling instructions.
- Whether the item is unusually valuable, regulated, perishable or temperature-sensitive.
- Loading/unloading requirements and available assistance.
- Optional declared value only where an approved claims/insurance framework requires it.

Ask a clear confirmation that the declaration is accurate and that the sender is authorised to send the item.

### Step 5 — Review and quote
Show the complete request, restrictions, collection/delivery points, recipient, declared package details, service limitations and payment responsibility. A driver then proposes a fare. The sender reviews the total, inclusions, exclusions, possible tolls/waiting/loading charges, expiry and delivery scope before accepting.

Do not invent a fare, delivery time or driver availability. Do not treat AI-generated estimates as a driver's quote.

## 4. Cargo acceptance and prohibited items

TIMOVO needs a published, legally reviewed cargo acceptance policy before launch. At minimum, the platform should refuse unlawful goods and items that cannot be safely identified, packaged, transported or insured.

The initial policy should exclude:
- Illegal drugs and controlled substances.
- Firearms, ammunition, explosives, fireworks and other weapons or weapon components.
- Hazardous chemicals, poisons, radioactive materials, infectious substances and dangerous goods unless a separately authorised specialist operation is legally approved.
- Stolen goods, counterfeit goods and items the sender is not authorised to possess or transfer.
- Human remains, live animals, cash, negotiable instruments, high-value jewellery or other sensitive categories unless a specific lawful service and controls are approved.
- Perishable or temperature-controlled goods unless a verified cold-chain capability, packaging standard, monitoring and liability arrangement exist.
- Items that leak, emit fumes, are improperly packaged, or may injure a carrier or damage other cargo.
- Any item prohibited by applicable law, carrier rules or the platform's published policy.

This list is a conservative product policy proposal, not a complete statement of Nigerian law. Qualified legal and dangerous-goods specialists must review the final prohibited/restricted list and any exceptions. Do not let a sender bypass restrictions by selecting a vague category or typing a different description.

### Driver refusal rights
A driver may refuse or stop handling a parcel if:
- The actual item differs materially from the declaration.
- Packaging is unsafe, leaking, open or damaged.
- The item exceeds the vehicle's safe/legal capacity.
- The sender requests unlawful or unsafe conduct.
- Required documentation, permits or recipient details are missing.
- The pickup or delivery location is unsafe.

The driver must be able to record a reason without being automatically penalised for a good-faith safety refusal. Repeated fraudulent declarations may trigger a fair investigation and proportionate account action.

## 5. Driver and vehicle eligibility

Before a driver can receive a parcel or freight offer:
- Driver identity and applicable onboarding checks must be approved.
- The exact vehicle must be approved for the relevant delivery class.
- Vehicle ownership or lawful operating authority must be verified.
- Vehicle documents, roadworthiness and required insurance must be current.
- Payload, cargo dimensions, passenger/cargo separation and safe restraint capability must be suitable.
- The driver must complete delivery-specific training.
- The driver must accept the current cargo, privacy, conduct and handover policies.

Vehicle approval must be per vehicle and per service category. Approval for passenger rides does not automatically authorise courier work or freight. A vehicle's nominal size is not proof of legal payload or safe load restraint.

For a motorcycle courier, verify the applicable local rules, permitted cargo dimensions, safe mounting and visibility, protective equipment and weather exposure. Do not allow a parcel to obstruct controls, lights, mirrors, rider movement or safe handling.

For cars and vans, assess cargo separation, load restraint, payload, access and safe handling. For trucks and trailers, require specialist vehicle, load, route, permit and operator checks before accepting freight work.

## 6. Quote, acceptance and changes

The existing TIMOVO pricing principle remains: **the driver proposes the fare; the sender or authorised payer accepts or declines.**

A quote must identify:
- Driver/provider identity permitted for the service.
- Approved vehicle or delivery method.
- Pickup and destination.
- Declared item count, size/weight class and handling requirements.
- Proposed fare and currency.
- Included distance/handling scope where defined.
- Excluded tolls, waiting, loading, stairs, parking or other extras.
- Any conditions and offer expiry.
- Whether the quote is conditional on inspection of the package at pickup.

A material change to package count, dimensions, weight, route, handling or delivery scope requires a revised quote and explicit sender approval before proceeding. The driver must not unilaterally add charges after collection. If the sender refuses the revised scope, the item remains uncollected or follows the safe return/cancellation process.

Do not let AI set or accept the fare. AI may help the sender complete the item description or explain the quote, but the authoritative driver offer and sender acceptance must be recorded by the trusted backend.

## 7. Collection and custody workflow

Recommended states:

1. Draft.
2. Submitted.
3. Awaiting policy/availability validation.
4. Awaiting driver offer.
5. Offer received.
6. Awaiting sender acceptance/payment where applicable.
7. Confirmed; awaiting collection.
8. Driver en route to pickup, only when supported by reliable status/location.
9. Arrived at pickup.
10. Package inspection / declaration check.
11. Collected and custody accepted.
12. In transit.
13. Arrived at delivery location.
14. Recipient verification pending.
15. Delivered and handover confirmed.
16. Failed delivery / return required.
17. Returned to sender and confirmed.
18. Cancelled, disputed or under review.

The exact state machine must be implemented server-side. The client must not be able to mark an item collected or delivered merely by changing local display state.

### Collection proof
At pickup, record:
- Booking and package reference.
- Driver and exact approved vehicle/provider.
- Collection timestamp from a trusted server event.
- Confirmation that the package count and external condition match the declaration.
- Sender handover confirmation.
- Optional photo of the sealed package or label only when necessary, lawful and privacy-reviewed.

Avoid photographing identity documents, private correspondence, unrelated people, home interiors or sensitive labels. If package photos are supported, store them privately with strict access and retention rules—not in a public image bucket.

A collection PIN or one-time code may be considered, but it must be generated securely, expire, resist guessing and never be treated as proof of contents or legal ownership.

## 8. Tracking and communication

The sender and recipient should see a clear, limited status timeline:
- Request accepted.
- Driver/provider assigned.
- Collection completed.
- In transit.
- Delivery attempt.
- Delivered or return initiated.

Live map tracking should be optional and purpose-limited. Show precise driver location only to authorised delivery participants during the active delivery window and only if the location service is reliable and the privacy notice explains collection, display, external map providers and retention.

Do not expose:
- The driver's location after the delivery purpose ends.
- The recipient's home location to unrelated users.
- Other deliveries on a driver's route.
- Personal phone numbers to the public.
- Private sender-recipient conversations to the driver unless required for handover.

Notifications should avoid including sensitive package descriptions or full addresses on a locked screen. If SMS, push or masked calling is not implemented and tested, do not advertise it as an available channel. Provide clear refresh/retry behaviour when realtime status is unavailable.

## 9. Recipient verification and proof of delivery

A delivery is complete only when the parcel is handed to the intended recipient or a sender-authorised alternative and the handover is recorded.

Possible methods, to be selected after security and privacy testing:
- Recipient one-time PIN or QR code.
- Recipient confirmation in an authenticated app.
- Named authorised receiver recorded by the sender.
- Signature or proof photo only when necessary and lawfully handled.

A one-time PIN should be shared with the recipient through a trusted channel and not exposed to the driver before arrival. The driver enters it only at handover. A driver must not be able to generate or view the recipient's code. Rate-limit attempts, expire codes and provide a safe support fallback for recipients who cannot use a code.

Proof of delivery should record the method, timestamp, booking, driver and recipient confirmation result. A photo is not automatically stronger proof; it can expose private information and should not be mandatory without a clear reason.

Never treat a GPS coordinate, driver button tap or arrival at the destination as proof that the parcel was accepted by the recipient.

## 10. Failed delivery, recipient unavailable and return-to-sender

A failed delivery must have a defined reason, such as:
- Recipient unavailable.
- Recipient refused the item.
- Address or pin incorrect.
- Access blocked or unsafe.
- Recipient verification failed.
- Item condition or declaration dispute.
- Vehicle breakdown or incident.
- Weather, road closure or other disruption.

The driver should record the reason and a minimal factual note. The sender and recipient receive only the status information they are entitled to see. Do not reveal private driver notes or another person's sensitive data.

Before a delivery attempt, the sender should choose a clear fallback rule where possible:
- Contact the recipient again.
- Wait for an agreed period if safe and included in the quote.
- Deliver to a named alternative recipient, only with sender authorisation and appropriate recipient verification.
- Return to sender.
- Hold temporarily only through a verified, secure holding facility with documented custody; do not assume a driver can store parcels overnight.

If return-to-sender is required:
- Explain the reason and any applicable return fare before the return journey, where circumstances allow.
- Obtain the necessary sender approval unless an immediate safety/legal rule requires stopping or securing the item.
- Record each custody handover.
- Confirm the return recipient and delivery proof.
- Do not mark the original delivery successful.
- Escalate abandoned or unclaimed items through a documented legal process; drivers must not dispose of, open or keep packages.

No arbitrary storage fees, redelivery fees or waiting charges should be added without a disclosed policy and accepted quote.

## 11. Cancellation and disputes

Cancellation rules must distinguish:
- Before a driver accepts.
- After a driver accepts but before collection.
- After the driver arrives at pickup.
- After the parcel is collected.
- During transit.
- After a failed delivery attempt.
- During return-to-sender.

Once the driver has custody, the workflow must prioritise safe return or authorised secure handover; it is not an ordinary ride cancellation. The sender cannot instruct the driver to abandon a package in an unsafe public place.

Disputes may concern missing items, damaged packaging, wrong recipient, late delivery, false delivery confirmation, prohibited cargo, undeclared weight/size, extra charges or driver conduct. Preserve relevant records and give both sides a fair opportunity to submit evidence. Restrict sensitive evidence to authorised case handlers.

Do not promise compensation or insurance payouts until the responsible legal entity, policy, coverage, exclusions, evidence requirements and claims process are verified. A support case is not a confirmed refund or insurance claim.

## 12. Damage, loss and liability framework

Before launch, define in legally reviewed terms:
- Who contracts with the sender.
- Whether the driver is an independent provider, employee, fleet partner or subcontractor.
- When custody begins and ends.
- Responsibility for packaging and accurate declaration.
- Liability for loss, theft, damage, delay and failed handover.
- Excluded goods and declared-value limits.
- Claims notification period and evidence requirements.
- Insurance provider, policy wording, coverage territory and exclusions.
- Dispute, appeal and escalation route.

Do not state “fully insured,” “guaranteed safe,” “compensation guaranteed” or similar claims without a current policy that covers the actual service, carrier, vehicle, item class, route and operating territory. A sender's declared value is not proof of insurance cover.

For damage claims, preserve the package's condition where safe, record the external packaging and handover facts, and avoid asking a driver or recipient to open or alter an item solely to create evidence. Do not let an AI system make final liability or compensation decisions.

## 13. Business and bulk delivery

Business senders may need:
- Saved authorised pickup locations.
- Approved recipient lists or address books with appropriate privacy notice.
- Cost centres and project references.
- Batch requests with individual package references.
- Multiple pickup/drop-off stops where routing and custody are supported.
- Scheduled collection windows.
- Proof-of-delivery exports.
- Consolidated receipts or invoices only where the payment/accounting model supports them.

A batch is not one undifferentiated package. Every parcel needs its own declared details, recipient, custody events and final status. A partial delivery must identify exactly which packages were delivered, failed or returned.

Do not introduce bulk-upload features until validation can reject malformed rows, duplicate references, unauthorised recipients and unsafe cargo declarations without creating partial phantom bookings.

## 14. AI assistant boundaries

AI may:
- Ask the sender for missing dimensions, weight, package count or recipient details one question at a time.
- Explain which service class may fit a declared package.
- Summarise the request for the sender to review.
- Flag a declared item category for human or policy review.
- Translate clear delivery instructions where supported.
- Explain delivery status using authoritative backend state.

AI must not:
- Decide that a prohibited or dangerous item is permitted.
- Certify legal compliance, insurance or vehicle capacity.
- Invent a driver, price, ETA, route or service coverage.
- Change a driver quote or accept a quote.
- Mark a parcel collected or delivered.
- Reveal recipient details or live location to unauthorised users.
- Resolve a loss/damage claim, assign liability or promise compensation.
- Create a live booking without explicit sender confirmation and server-side validation.

The AI interface must make clear that the sender is responsible for an accurate declaration and that a human review may be required. If uncertainty remains about cargo safety, do not dispatch.

## 15. Data, privacy and security requirements

Potential additive data concepts include:
- Delivery-specific request details linked to an existing booking.
- Parcel/package records, each with its own reference and recipient.
- Restricted sender/recipient contact records.
- Immutable custody and handover events.
- Delivery attempt and return events.
- Proof-of-delivery metadata and private evidence references.
- Cargo policy version and sender acknowledgement.
- Claims/dispute case linkage.
- Organisation and cost-centre linkage for business senders.

These are conceptual entities, not instructions to create tables now. Before implementation:
1. Reinspect current schema and avoid duplicate booking or identity records.
2. Use additive migrations only after a full backup and restore test.
3. Enforce sender, recipient, assigned driver and authorised support access server-side.
4. Never store package evidence in a public bucket.
5. Validate MIME type, file size, ownership and upload paths on the server.
6. Avoid storing OTPs in plaintext; hash or otherwise protect verification secrets and rate-limit attempts.
7. Make custody events append-only for ordinary application roles; corrections should be new auditable events.
8. Define retention and deletion rules for addresses, phone numbers, PIN metadata and evidence.
9. Log administrative access to restricted evidence.
10. Test cross-user and cross-organisation access denial.
11. Ensure deletion workflows preserve legally required claims, payment and safety evidence without retaining data indefinitely.

Do not expose full package descriptions in broad driver discovery queries. Drivers should see only enough to decide whether the request is suitable and quote accurately.

## 16. Operations and partner readiness

Before accepting deliveries in a city:
- Name an accountable local operations owner.
- Verify enough approved courier and vehicle capacity for the declared operating hours.
- Validate the relevant vehicle and cargo class.
- Publish accepted/prohibited item rules.
- Train drivers on collection, custody, recipient verification, failed delivery and incident reporting.
- Establish a staffed support process for lost, damaged, disputed and unclaimed parcels.
- Establish lawful claims and insurance arrangements.
- Test network loss, stale location, delayed notifications and app closure.
- Test safe return-to-sender and custody transfer.
- Define operating zones, hours, weather restrictions and service pause conditions.

A service-city directory entry or active flag does not prove courier or logistics capacity. City readiness must be assessed separately for Express, Parcel and Freight. Do not launch all three just because one is ready.

## 17. Current implementation gap

The reviewed TIMOVO front end uses a generic booking form for Ride, Express, Logistics, Executive and Business. The reviewed booking schema does not demonstrate dedicated parcel package records, sender/recipient roles, declared dimensions/weight, custody events, collection proof, recipient verification, delivery attempts, return-to-sender state or proof-of-delivery evidence.

The active Edge Function inventory reviewed in the existing AI readiness audit contained payment checkout and Paystack webhook functions; it did not demonstrate a parcel workflow, recipient verification service, delivery-specific quote/availability service or AI booking endpoint.

Therefore, this document describes a target design only. It does not mean TIMOVO currently tracks parcels end-to-end, sends recipient OTPs, provides proof of delivery, screens cargo automatically or offers freight insurance.

## 18. Implementation sequence and release gates

### Phase 1 — Policy and service definition
- Obtain legal review of prohibited/restricted goods, carrier duties, consumer terms, privacy, insurance and liability.
- Define Express, Parcel and Freight eligibility separately.
- Define package size/weight bands only after confirming real vehicle/provider capability.
- Define sender, recipient and driver responsibilities.
- Approve cancellation, waiting, return and claims policies.

### Phase 2 — Technical design
- Map the existing booking, offer, payment, profile, vehicle, storage and support schema.
- Design additive parcel/package and custody-event structures.
- Design recipient verification, private evidence storage and access control.
- Define state transitions and idempotent server operations.
- Design service-specific availability and quote validation.

### Phase 3 — Isolated preview implementation
- Use fictional senders, recipients, drivers and parcels.
- Test each cargo class and rejection path.
- Test OTP expiry, retry limits, wrong recipient, unavailable recipient and return-to-sender.
- Test duplicate requests, concurrent acceptance, payment failure and cancellation races.
- Test private evidence access, retention and role revocation.
- Do not use real customer parcels or production payments.

### Phase 4 — Small controlled pilot
- Select one city, one service class and defined operating hours only after local readiness is proven.
- Start with a limited, trained courier cohort and low-risk permitted item categories.
- Have staffed support and a real escalation path.
- Review every failed delivery, complaint and custody discrepancy.
- Pause service if custody records, recipient verification, driver availability or support fail.

### Phase 5 — Expansion
- Add parcel sizes, business batches, multi-stop and freight only after separate approvals.
- Add new cities only after repeating vehicle, driver, support, insurance and legal readiness checks.
- Expand no faster than the ability to investigate and resolve incidents.

### Mandatory launch checklist
- [ ] Cargo acceptance policy is legally reviewed and published.
- [ ] Each service class has approved driver, vehicle and operating criteria.
- [ ] Sender declarations are validated and accepted by the sender.
- [ ] Driver can refuse unsafe, prohibited or materially misdeclared cargo.
- [ ] Driver fare and sender acceptance are recorded authoritatively.
- [ ] Collection and custody events are server-controlled and auditable.
- [ ] Recipient verification cannot be bypassed or guessed.
- [ ] Delivery is not complete based solely on GPS or a driver tap.
- [ ] Failed delivery and return-to-sender paths are safe and tested.
- [ ] Private contact and proof-of-delivery data are role-restricted.
- [ ] Insurance, liability, claims and refund responsibilities are documented.
- [ ] Support staff and escalation are available during published hours.
- [ ] Service coverage is proven for the selected city, zone and cargo class.
- [ ] Existing users, bookings, messages, verification and payment records remain intact.
- [ ] Backup, restore, security and payment tests pass before real transactions.

## 19. Founder decision points

Before implementation, TIMOVO should make explicit decisions on:
- Which low-risk item categories to allow in the first pilot.
- Whether the first pilot is motorcycle Express, car/van parcel delivery or another single service.
- Whether the recipient must use an app, a one-time code or an approved alternative.
- What waiting and redelivery rules are commercially fair.
- Whether TIMOVO or an external carrier is the contracting delivery provider.
- What insurance cover is actually available and for which goods.
- Which business bulk-delivery features are essential for the first release.

These choices should be based on verified provider capability, customer research, legal advice and operating cost—not assumptions about what competitors offer.

## 20. Current-state statement

TIMOVO's parcel delivery and logistics operating system is not yet implemented. The existing Express and Logistics choices must not be represented as a complete parcel tracking or freight platform. There is no verified recipient OTP workflow, custody ledger, proof-of-delivery system, return-to-sender engine, cargo screening service, claims insurance product or dedicated delivery operations team confirmed by the reviewed implementation.

This specification is documentation only. It does not change code, database schema, user records, driver/vehicle approvals, payment settings, service-city flags, production deployment or public availability.
