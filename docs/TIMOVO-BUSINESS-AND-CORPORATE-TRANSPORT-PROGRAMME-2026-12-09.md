# TIMOVO Business and Corporate Transport Programme

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Status: Proposed product, commercial and operations specification — not implemented or available for purchase  
Scope: Business accounts, employee and guest transport, scheduled rides, courier and logistics requests, approval workflows, spending controls, billing records, reporting, privacy and corporate support.

## 1. Purpose and positioning

TIMOVO Business is a proposed business-to-business service layer on the same TIMOVO platform. It should allow an organisation to arrange approved transport and movement services for employees, visitors, customers, contractors and business goods without requiring every journey to be paid for through an employee's personal account.

The programme should serve small businesses as well as larger organisations. A small company should be able to book a trip for a staff member; a larger organisation may need departments, cost centres, multiple approvers, recurring schedules, central billing and auditable reports.

The product should remain one TIMOVO platform and account ecosystem, with separate business roles and permissions. Corporate functionality must not expose one employee's personal trips to every colleague or allow a company administrator to access unrelated private activity.

**Core promise:** easier coordination and visibility for authorised business travel and logistics, with transparent driver-proposed fares, passenger/customer approval, real service availability and accountable records.

This document does not create a company account, establish credit, enable invoicing, promise service-level agreements, or make TIMOVO operational in any city.

## 2. Business service catalogue

Business accounts may request the following service types only where that specific service is operationally approved in the selected city and zone.

### 2.1 Employee and guest rides
- One-off rides for employees, contractors, interview candidates, visitors and customers.
- A booking coordinator may arrange a ride for another person, with the traveller notified of the trip details and privacy notice.
- Passenger count, accessibility needs, luggage and pickup instructions are captured only where relevant.
- The exact driver and vehicle identity, offered fare and trip details are shown to the authorised traveller before confirmation.
- A company payer does not remove the traveller's right to know who is collecting them or to report a safety issue.

### 2.2 Scheduled and recurring rides
- Future-dated rides, shift transport, airport or station transfers and repeated journeys.
- Recurrence patterns such as selected weekdays or a defined date range may be supported in a future release.
- A schedule is a request, not proof that a driver has been assigned.
- TIMOVO must distinguish requested, awaiting confirmation, driver accepted, driver assigned, passenger confirmed, cancelled and completed states.
- If no driver is available, the system must say so and provide a clear alternative rather than silently treating a schedule as fulfilled.
- Changes to time, pickup, destination, passenger or fare require renewed confirmation where they materially change the agreement.

### 2.3 Express, courier and parcel delivery
- Business document, small parcel and approved item delivery.
- Sender and recipient details, safe item description, size/weight where needed, collection and delivery instructions, and proof-of-handover requirements.
- Do not accept prohibited, dangerous, illegal or inadequately declared goods.
- Recipient phone numbers and addresses are disclosed only to the assigned delivery participants for the necessary period.
- Delivery proof must avoid exposing unrelated personal information.

### 2.4 Logistics and freight
- Business goods movement, with dimensions, weight, loading/unloading needs, vehicle class, access restrictions, handling requirements and time window.
- Oversized, hazardous, temperature-controlled, high-value or regulated goods require separate operational and legal approval before they can be offered.
- A generic ride driver must not be treated as a freight provider.
- Quotes must identify what is included, what is excluded and who is responsible for loading, packaging, permits and insurance.

### 2.5 Executive and specialist transport
- Higher-comfort or specialist transport may be offered only with a defined vehicle standard, driver eligibility and service capacity.
- Do not market an executive category merely because a vehicle selector exists.
- Any premium pricing, waiting time, meet-and-greet or special assistance must be disclosed before acceptance.

## 3. Business customer types and account structure

Support a progressive model:
- **Sole trader / small business:** one verified business owner or authorised representative, potentially one payer and a small number of bookers.
- **Small and medium organisation:** multiple staff, departments, cost centres and one or more approvers.
- **Enterprise:** multiple branches, subsidiaries or operating units, delegated administrators, approval policies and consolidated reporting.
- **Fleet or logistics customer:** recurring movement requirements, vehicle/provider arrangements and operational contacts.

A future organisation profile should hold only necessary business information, such as legal/trading name, business contact, billing address where needed, registration/tax details only where legally necessary, country, operating locations, account status and verified representatives.

Do not assume that a person who creates an organisation account is authorised to bind the company. Verify representative authority before enabling billing, credit, contract acceptance or sensitive exports.

One human identity may participate in more than one organisation. Membership and role are organisation-specific and revocable. Removing a person from one organisation must not delete their personal TIMOVO account or other organisation memberships.

## 4. Roles and least-privilege access

Proposed roles:

| Role | Permitted scope |
|---|---|
| Organisation owner | Manage organisation profile, appoint/remove administrators, approve contractual changes, view authorised organisation-wide records |
| Business administrator | Manage members, departments, policies and service settings within delegated authority |
| Travel coordinator / booker | Create bookings for permitted travellers and view bookings they are authorised to manage |
| Approver | Approve or reject requests within assigned cost centre, amount and service limits |
| Finance / billing | View authorised charges, receipts, invoices and reconciliation records; no access to unrelated safety or personal profile data |
| Department manager | View and approve activity for their own department within policy |
| Employee / traveller | View own assigned journey, confirm identity/vehicle, contact assigned provider through permitted relay and report issues |
| Auditor / read-only reviewer | View approved audit and financial records for a defined period; no ability to change bookings or users |

Access must be enforced server-side for every request, not merely hidden in the user interface. Default permissions should be narrow. A company-wide administrator must not automatically see precise live location, private messages, identity documents, personal payment details or confidential safety case notes.

A traveller should be able to see the journey arranged for them and the information necessary to travel safely. The person who booked the ride may see its operational status where authorised, but should not gain unrestricted access to the traveller's personal account.

## 5. Employee and guest booking journey

A recommended flow:

1. The booker selects an approved organisation and cost centre.
2. The booker chooses a service and an authorised traveller.
3. If booking for a guest, the booker enters the minimum contact information needed to send the trip invitation.
4. Pickup, destination, date/time and service-specific details are entered.
5. The system validates organisation policy, service coverage and required approval.
6. If approval is required, the request enters an approval queue and no driver request is sent until approved.
7. TIMOVO checks genuine availability. If availability cannot be confirmed, it says so.
8. The driver proposes a fare under the platform's driver-offer model.
9. The authorised payer/approver and traveller receive the relevant quote and details.
10. The traveller confirms the trip and exact vehicle/driver identity before pickup where applicable.
11. Payment or billing follows the organisation's enabled payment method and approved terms.
12. The trip is completed, and the authorised business record is updated from trusted platform events.
13. The traveller and booker can access support without exposing the entire organisation's private data.

The booker must not be able to mark a journey completed on behalf of the driver or traveller. Corporate payment is not a substitute for the traveller's consent to the actual pickup and vehicle.

## 6. Booking approvals and spending controls

Organisations may configure policy rules such as:
- Allowed service types.
- Permitted booking cities, zones and time windows.
- Eligible departments, cost centres and travellers.
- Advance booking requirements.
- Maximum request amount or approval thresholds.
- Required reason or project code.
- Whether guest rides are allowed.
- Whether an approver is required for executive, logistics or out-of-hours bookings.
- Whether recurring schedules require periodic review.

Use clear states: draft, submitted, awaiting approval, approved, rejected, expired, availability pending, quote received, awaiting traveller confirmation, confirmed, in progress, completed, cancelled and disputed.

Approval thresholds must apply to the best available authoritative amount. Because drivers propose fares, an initial booking request may not have a final fare. A quote above the organisation's approved limit must return for approval before acceptance. A changed fare or material scope change may require reapproval.

Avoid approval bypasses:
- A booker must not approve their own request when separation of duties is required.
- An approver cannot approve outside their assigned department or limit.
- An organisation owner cannot change audit history.
- Emergency exceptions, if any, must be narrowly defined, recorded and reviewed after the event.
- Do not permit a client-side amount or cost-centre ID to override server-side policy.

## 7. Fare, cost and payment transparency

The platform's core fare rule remains: **the driver proposes the fare and the passenger/customer accepts it.** A corporate account may pay, but must not secretly change or negotiate the driver's offer.

Before acceptance, show:
- Driver's proposed fare and currency.
- Service scope and vehicle/delivery class.
- Included and excluded items.
- Tolls, waiting, loading, parking or additional handling charges where applicable.
- Quote expiry and any conditions.
- Who is paying and which cost centre is charged.
- Any policy approval still required.

A company may set a maximum authorised budget, but this is a spending control, not a guaranteed fare or a command to the driver. If the driver offer exceeds the limit, request approval or decline; do not silently reduce the offer.

### Payment models to evaluate
- Pay per booking through an approved payment provider.
- Pre-funded business balance only if a regulated and technically sound wallet model is separately approved.
- Monthly invoicing / postpaid credit only after credit assessment, contract, reconciliation, collections and legal review.
- Fleet or logistics contract billing for defined services.

Do not claim that any of these models is currently enabled. The existing app's verified payment flow is Paystack checkout/webhook for trip payment; no corporate invoicing, credit facility, organisation wallet, consolidated billing or finance integration was verified. The payment review identified unresolved duplicate/concurrent checkout and cancellation/refund risks. Do not enable corporate real-money scale or postpaid credit until those payment controls are resolved and independently tested.

## 8. Receipts, invoices and tax records

A future finance module should distinguish:
- Booking confirmation.
- Driver fare offer and accepted quote.
- Payment authorisation/checkout attempt.
- Provider-confirmed payment.
- Receipt.
- Tax invoice, only where legally valid and supported.
- Refund requested, provider-confirmed, failed or pending.
- Credit note or adjustment, where applicable.

Never label a booking confirmation as a paid receipt. Never create a tax invoice with invented tax registration details or an unverified tax treatment.

Invoice requirements may differ by customer, jurisdiction and service. Obtain accounting and tax advice before deciding whether TIMOVO, the driver, a fleet provider or another party is the supplier of record. Clearly identify the legal entity supplying the service and the party receiving payment. Preserve a reconciliation trail between booking, fare, payment provider reference, refund and any corporate cost-centre allocation.

## 9. Scheduling, recurring journeys and reliability

A scheduled request should have:
- Requested local date/time and timezone.
- Pickup and destination with confirmed address/pin.
- Service type and vehicle/handling requirements.
- Traveller and payer.
- Approval and budget status.
- A defined confirmation deadline.
- Driver assignment and offer state, if/when supported.
- Cancellation and change history.
- Reminder/notification preferences.

Do not treat a recurring schedule as a series of guaranteed trips. Each occurrence must be validated against service coverage, real driver capacity and policy. Provide a way to pause or cancel future occurrences. If one occurrence fails, do not silently cancel the entire series unless the organisation selected that rule.

Timezone and daylight-saving rules must be explicit for cross-border or international corporate users. For Nigeria-only initial operation, use the applicable local timezone but store timestamps consistently in the backend.

The current booking schema and front end reviewed for TIMOVO do not demonstrate a complete scheduled/recurring booking engine. Do not display a calendar or “confirmed schedule” feature until its server-side lifecycle, dispatch, expiry, reminders and cancellation behaviour are implemented and tested.

## 10. Guest and employee privacy

Corporate bookings involve multiple people and must separate the roles of booker, payer and traveller.

Required safeguards:
- Tell a guest why their contact details are requested and who will receive them.
- Send only necessary trip information to the traveller.
- Show the traveller the applicable privacy notice before collecting optional data.
- Do not add a traveller to a company roster or marketing list without a lawful basis and appropriate notice.
- Do not expose employee home addresses, personal phone numbers or unrelated trip history to managers by default.
- Do not give finance staff access to live trip location or conduct investigation records.
- Keep exact live location visible only to the authorised trip participants for the necessary period.
- Apply retention limits to guest contacts, journey records and corporate exports.
- Provide a process for correcting inaccurate traveller details and handling data rights requests.

A corporate payer should not receive private driver/passenger chat content merely because it paid. For an incident, authorised safety staff should handle the restricted case; the organisation receives only the minimum information it is entitled to receive.

The existing privacy review found that the current public app did not demonstrate visible privacy/terms links or an auditable consent experience. These must be addressed before corporate onboarding because employers and business bookers need clear notices about employee/guest data handling.

## 11. Safety and duty of care

Business travel policies do not override passenger and driver safety. Corporate customers must not be able to:
- Hide driver or vehicle identity from a traveller.
- Force a traveller into an unconfirmed vehicle.
- Disable a driver's ability to report unsafe instructions.
- Require a driver to speed or violate road rules to meet a meeting time.
- Obtain continuous employee location tracking outside an active, justified journey.
- Suppress a safety report or influence an investigation through billing authority.

For scheduled employee transport, the organisation may nominate an authorised travel contact, but the traveller must retain access to emergency instructions and the support/report route. The current emergency button opens the 112 dialler and does not dispatch TIMOVO responders; do not market a corporate emergency-response or duty-of-care monitoring service until a real staffed capability exists.

Corporate customers should provide accurate pickup instructions, safe pickup points and reasonable schedules. TIMOVO should define cancellation and waiting policies transparently and account for unsafe pickup conditions, accessibility needs and genuine disruptions.

## 12. Business delivery and logistics controls

For parcel and freight bookings, capture only service-relevant fields:
- Sender and recipient details and contact method.
- Collection/delivery address and access instructions.
- Item description, quantity, dimensions and weight as needed.
- Declared value only where necessary and supported by an approved liability/insurance policy.
- Handling, loading/unloading and proof-of-delivery requirements.
- Vehicle class and permitted cargo capacity.
- Prohibited/restricted goods screening.
- Required permits, insurance and specialist provider qualification where applicable.

Proof of delivery may use a recipient code, signature or image only after privacy and security design. A photo should avoid capturing unrelated people, documents or sensitive premises. Do not treat a driver GPS ping as proof that the recipient accepted the goods.

The business catalogue must not accept hazardous, regulated, high-value or temperature-controlled goods until the relevant providers, packaging, permits, insurance, incident handling and legal responsibilities have been reviewed and are genuinely available.

## 13. Corporate support and dispute handling

Business accounts need help routes for:
- Booking and scheduling errors.
- Approval and user-access problems.
- Traveller safety and conduct reports.
- Payment, receipts, invoice and refund disputes.
- Lost property.
- Parcel delivery and freight claims.
- Driver or vehicle identity concerns.
- Data access, employee privacy and account closure.

Each case needs a durable reference, authorised owner, status, relevant evidence and a recorded outcome. Safety cases must remain separately restricted from ordinary finance or travel administration. A company administrator may submit a case but must not automatically see the other party's confidential evidence or internal investigation notes.

The support specification is not yet an implemented staffed centre. Do not publish corporate response SLAs, dedicated account-manager contacts or 24/7 support unless staff, rota, escalation and test evidence exist.

## 14. Corporate reporting and analytics

A future dashboard may provide:
- Trips requested, confirmed, completed and cancelled.
- Spend by approved department and cost centre.
- Service category and operating city.
- Fare offered versus accepted.
- Booking lead time and fulfilment.
- Cancellation reasons.
- Receipts, payment status and refunds.
- Delivery status and proof-of-handover where supported.
- Policy approval and exception counts.
- Aggregated service quality and support metrics.

Reporting rules:
- Show only data within the viewer's organisation and role.
- Default to aggregates and cost-centre totals.
- Restrict personal trip detail to authorised business purposes.
- Do not expose exact live location in historical spend reports.
- Do not expose private messages, identity documents, driver bank details or restricted safety-case notes.
- Log exports, filters and bulk downloads.
- Provide clear date range, timezone, currency and data definitions.
- Mark incomplete, pending or estimated values accurately.

Do not describe a dashboard total as an invoice or settled spend unless it reconciles with provider-confirmed transactions and any refunds.

## 15. Organisation onboarding and commercial contracting

Before enabling a company:
1. Verify its identity and the authority of the representative.
2. Define the legal entity and jurisdiction.
3. Confirm permitted service categories and operating locations.
4. Agree whether payment is per trip or under a separately approved contract.
5. Define user roles, approvers and cost centres.
6. Agree booking, cancellation, waiting and dispute rules.
7. Define data-controller/processor responsibilities and any data-sharing arrangement with legal review.
8. Explain that service is only available where verified supply and support exist.
9. Agree billing contact and invoice requirements only if supported.
10. Record accepted contract and policy versions.
11. Provide an organisation offboarding and data-retention process.

No credit line, deferred payment, minimum volume discount, guaranteed fleet capacity or exclusivity should be offered without authorised commercial approval, credit/risk review and a signed agreement.

## 16. Technical and data architecture requirements

A future implementation may require additive entities for:
- Organisation profile and verified representatives.
- Organisation membership and role history.
- Department and cost centre.
- Booking delegation and traveller invitation.
- Approval policy, threshold and immutable approval event.
- Corporate booking reference and project code.
- Invoice/receipt and payment reconciliation records.
- Recurring schedule and individual occurrence.
- Corporate support case linkage with restricted access.
- Organisation audit event and data export log.

These are design concepts, not instructions to create tables now. Before implementation:
1. Reinspect existing schema, auth, bookings, driver offers, payment attempts, profiles and policies.
2. Reuse existing identity and booking records where appropriate; do not create duplicate customer or trip records.
3. Separate organisation membership from personal profile roles.
4. Enforce all role, cost-centre, approval and traveller permissions server-side.
5. Use additive migrations and complete backup/restore verification first.
6. Keep corporate billing data separate from safety evidence and unrelated personal data.
7. Add idempotency and concurrency controls for approvals, booking creation and payment.
8. Test cross-organisation access denial and role removal.
9. Use fictional companies and travellers in isolated preview tests.
10. Preserve existing personal accounts, bookings, messages, verification and payment history.
11. Do not deploy to production or enable real corporate payments without explicit approval.

## 17. Suggested commercial rollout

### Phase 1 — Discovery only
- Interview a small number of local businesses about real transport and delivery needs.
- Identify common use cases, booking frequency, approval needs and payment expectations.
- Do not promise availability, pricing discounts or service levels.
- Do not collect employee rosters or identity documents.
- Validate which city/service could realistically support a pilot.

### Phase 2 — Manual, tightly controlled pilot design
- Select one city and one service category only after operational readiness is proven.
- Identify a real business contact and authorised travellers.
- Use a written pilot scope and clear payment/booking rules.
- Manually coordinate only where the underlying service is genuinely available and support is staffed.
- Do not claim that manual coordination is an automated corporate dashboard.

### Phase 3 — Product implementation
- Build organisation roles, approvals and audit trail in preview.
- Test booking for another traveller, quote acceptance and vehicle confirmation.
- Test cancellation, refund, failed payment, duplicate request and reconciliation.
- Test employee privacy, guest notification, role removal and cross-tenant isolation.
- Conduct legal, tax, accounting, insurance and security review.

### Phase 4 — Controlled corporate pilot
- Start with a limited number of organisations, approved users, one city and defined operating hours.
- Review every operational and financial exception.
- Provide support only during declared staffed hours.
- Expand only after measured fulfilment, safety, payment and customer satisfaction meet approved thresholds.

### Phase 5 — Multi-city and enterprise scale
- Repeat city/service readiness checks.
- Add departments, recurring journeys, logistics and reporting only as each capability is tested.
- Establish dedicated account operations only when funded and staffed.
- Review contracts, data protection, tax and transport requirements as the business expands.

## 18. Corporate success measures

Track:
- Request-to-approval time.
- Approval-to-confirmation time.
- Driver offer acceptance rate, with context.
- Confirmed booking fulfilment.
- On-time performance only where a reliable route and timestamp source exist.
- Cancellation and failure reasons.
- Spend reconciliation accuracy.
- Payment/refund resolution.
- Guest notification success.
- Traveller safety and complaint outcomes.
- Cost-centre policy exceptions.
- Organisation and traveller satisfaction.
- Repeat use and retention.

Do not optimise solely for lower fares or faster pickups if this creates unsafe pressure, unfair driver earnings or misleading service promises. Publish definitions and sample sizes; distinguish actual data from estimates.

## 19. Acceptance and launch gates

- [ ] Organisation identity and representative authority are verified.
- [ ] Business membership roles and revocation work server-side.
- [ ] Booker, approver, finance, manager, auditor and traveller permissions are tested separately.
- [ ] Cross-organisation and personal-account data isolation is tested.
- [ ] Employee/guest notice and privacy controls are published and accessible.
- [ ] Service coverage is checked by city, zone, time and category.
- [ ] Driver-proposed fare and explicit traveller/customer acceptance remain intact.
- [ ] Budget threshold and approval recheck work against authoritative fare values.
- [ ] A booker cannot bypass required approval or self-approve where separation is required.
- [ ] Scheduled and recurring requests have reliable lifecycle, reminders, cancellation and recovery.
- [ ] Corporate payment, receipts, invoices and refunds reconcile to provider-confirmed records.
- [ ] Duplicate/concurrent checkout and cancellation/refund issues are resolved and tested.
- [ ] Traveller sees and confirms the exact assigned vehicle before pickup.
- [ ] Delivery/freight handling, prohibited goods and proof-of-delivery rules are approved.
- [ ] Support, safety and escalation are staffed for the declared service hours.
- [ ] Reports and exports are role-limited, accurate and audited.
- [ ] Legal, tax, insurance, accounting and data-protection reviews are complete.
- [ ] Existing user, booking, message, verification and payment records are preserved.
- [ ] Public business availability claims match verified operational capacity.

## 20. Current-state statement

This document defines a proposed TIMOVO Business programme. It does not create business accounts, onboard companies, invite employees, accept corporate bookings, schedule rides, issue invoices, provide credit, enable a corporate wallet, connect accounting software, promise fleet capacity or create a support SLA.

The current app includes a Business service choice but the reviewed front end uses a generic booking form. The reviewed booking schema and active Edge Function inventory do not demonstrate the organisation roles, approval workflow, recurring schedule engine, corporate billing or reporting described here. The service-city directory and active flags do not prove operational capacity. TIMOVO must complete implementation, testing, staffing, legal review and city/service readiness before making corporate services available.
