# TIMOVO Business, Parcel and Logistics Operations System — Product and Technical Specification

**Date:** 2026-12-09  
**Status:** Design specification only; no production application, database, account, payment, storage, infrastructure or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Budget:** ₦0-first approach; no paid-only dependency or billing upgrade

## 1. Purpose and scope

TIMOVO is intended to serve more than individual passenger trips. This specification defines how companies, shops, individuals and logistics customers can arrange staff transport, parcel delivery, goods movement, equipment transport, scheduled work and repeat business journeys.

The system must support a broad Nigerian market and a future global platform, while activating service only where real vehicles, qualified drivers, operating staff and support exist. A national-ready product design must never be presented as nationwide live coverage.

The goal is to create one coherent platform and account experience with distinct workflows for:
- Business passenger transport.
- Staff and team journeys.
- Parcel pickup and delivery.
- Express courier work.
- General goods movement.
- Trucks and heavy-load logistics.
- Construction, agricultural and industrial equipment transport.
- Scheduled, recurring and multi-stop jobs.

TIMOVO should not pretend to be a freight marketplace with verified capacity until vehicle specifications, load limits, insurance, driver eligibility, route constraints and operational handling are captured and reviewed.

## 2. Customer types and workspaces

### 2.1 Individual customer
An individual can book a ride, send a parcel or request a goods movement using the standard account and booking journey. They should not need a company account for a one-off request.

### 2.2 Business customer
A business workspace may support:
- Company name and verified contact details.
- Billing/contact address and operating locations.
- Authorised bookers and role permissions.
- Staff/passenger profiles or trip invite links.
- Cost centres, departments or job references.
- Approved payment methods, only when actually supported.
- Booking history, receipts and exportable statements.
- Repeat journeys and scheduled requests.
- Named operations contact and dispute route.

Do not require business registration documents for a casual individual. Business verification should be proportionate to the features and payment exposure. Do not mark a company verified merely because it entered a business name.

### 2.3 Roles and permissions
Suggested workspace roles:
- **Owner:** manages company profile, members and settings.
- **Booking manager:** creates and manages bookings for authorised travellers.
- **Dispatcher:** monitors assigned journeys and deliveries.
- **Finance viewer:** sees receipts and financial statements but cannot change trips.
- **Traveller/requester:** views only journeys they are authorised to use.

Enforce permissions server-side. A finance viewer must not see live driver location unless separately authorised and operationally justified. A dispatcher must not access bank details or identity documents. Removing a member should revoke future access without deleting historical financial records.

## 3. Service catalogue and eligibility

The booking catalogue should make the difference between services clear:

| Service | Typical use | Required operational facts |
|---|---|---|
| Business ride | Individual or staff passenger journeys | Passenger count, pickup/drop-off, schedule, vehicle class |
| Staff transport | Multiple employees, repeated routes or shifts | Passenger manifest or invite flow, seats, stops, timetable, authorised coordinator |
| Parcel | Small item delivery | Item category, size/weight estimate, sender/recipient contacts, handling restrictions |
| Express | Time-sensitive small delivery or eligible bike service | Service type, route, urgency, parcel fit and legal eligibility |
| Goods logistics | General goods and commercial loads | Cargo description, quantity, dimensions/weight, loading access and vehicle capacity |
| Truck / equipment | Machinery, construction/agricultural/industrial equipment | Exact dimensions, weight, loading method, special permits, suitable truck/trailer and route constraints |
| Multi-stop | Multiple pickups or drop-offs | Stop order, time windows, per-stop instructions and revised quote |
| Scheduled / recurring | Repeated trips or deliveries | Recurrence, service hours, exceptions, confirmation and cancellation policy |

Each service must be independently enabled by location and time. A city may support rides but not heavy logistics. Do not let one active service flag imply that all categories are available.

## 4. Business onboarding and authorisation

Business registration should be lightweight at first:
1. Create or use an existing personal account.
2. Create a business workspace.
3. Enter business identity and primary contact.
4. Verify email/phone using existing supported methods.
5. Add authorised workspace members and assign roles.
6. Add business locations and booking preferences.
7. Complete additional verification only when required for invoicing, credit or higher-risk services.
8. Accept business terms and data-sharing rules.

If business credit, invoicing on account or monthly billing is not implemented, do not show it as an available payment method. The default should be pay-per-booking using an actually supported payment channel.

## 5. Business booking workflow

A business booking should capture:
- Requester and authorised workspace.
- Service category and business/job reference.
- Pickup, destination and any intermediate stops.
- Required date, pickup window and delivery deadline.
- Number of passengers or cargo details.
- Vehicle class, seats, capacity or equipment handling requirements.
- Contact person at each pickup/drop-off.
- Access instructions, loading equipment and site restrictions.
- Special handling and proof-of-delivery requirements.
- Quote and payment status.
- Cancellation/change policy.

The workflow:
1. Requester selects a service or describes the task to AI booking.
2. Assistant gathers only missing essential facts.
3. System validates active service area and job eligibility.
4. System obtains a real driver-set offer or approved operator quote.
5. Requester reviews the scope, quote, assumptions and exclusions.
6. Authorised booker confirms.
7. Server creates the booking and returns a real reference.
8. Dispatcher and traveller/recipient receive only the information needed for their roles.
9. Changes are versioned and re-quoted when scope changes.

A change in cargo weight, dimensions, number of passengers, stops, time window or loading requirements may change the price or vehicle required. Never silently preserve an old quote when the job scope has changed.

## 6. Staff transport and passenger management

For group journeys:
- Record passenger count and required seat capacity.
- Support named travellers or secure invite links where practical.
- Do not expose all employee personal details to every other passenger.
- Give the booking manager a trip overview and status.
- Give each traveller their own pickup details and assigned vehicle information when appropriate.
- Capture passenger changes and additional stops with a clear re-confirmation.
- Avoid promising multi-vehicle coordination until dispatch can manage it.

For recurring staff transport, show the schedule, active dates, exceptions, pickup windows, route and cancellation rules. A recurring template is not itself a set of confirmed trips. Each occurrence must be created and confirmed according to the actual scheduling and supply rules. If a driver or vehicle is not available for a future occurrence, tell the business rather than fabricating a recurring assignment.

## 7. Parcel and courier workflow

### 7.1 Parcel intake
Capture only what is needed:
- Sender name and reachable contact.
- Recipient name and reachable contact.
- Pickup and drop-off addresses/landmarks.
- Parcel category and approximate dimensions/weight.
- Fragile, perishable or special handling flag where supported.
- Collection/delivery time window.
- Delivery instructions and optional declared value if a policy exists.

### 7.2 Prohibited and restricted items
Display a plain-language prohibited-items notice before confirmation. Do not accept dangerous, illegal, controlled or otherwise prohibited goods. Escalate unclear or high-risk descriptions for human review. Drivers must be able to refuse a parcel that materially differs from the declared description or presents a safety concern.

### 7.3 Chain of custody
Where operationally appropriate, record:
- Pickup confirmation by sender or authorised handoff.
- Assigned driver and approved vehicle.
- Collection timestamp.
- In-transit milestones.
- Delivery confirmation by recipient or authorised delegate.
- Exception reason, damage/loss report and evidence reference.

Proof of delivery may use a recipient PIN or signature acknowledgement. Photo proof should be optional, privacy-conscious and restricted to the parcel/handoff—not a casual capture of people or private premises. Never treat a GPS coordinate alone as proof that a parcel was handed to the correct person.

### 7.4 Failed delivery
Define statuses such as recipient unavailable, wrong address, refused, unsafe access, parcel mismatch, damaged parcel and contact failure. Record the attempt and agree on return, re-delivery or safe holding only where an actual operating procedure exists. Do not promise storage or redelivery facilities that are not staffed.

## 8. Goods, truck and equipment logistics

Heavy logistics needs a structured load description, not a generic “send truck” form.

Capture:
- Cargo/equipment name and category.
- Quantity.
- Length, width, height and total weight (with units).
- Centre of gravity or special lifting requirements where relevant.
- Loading and unloading method: manual, forklift, crane, ramp or other.
- Site access: gate width, height clearance, turning space, road condition and restrictions.
- Pickup/delivery time windows.
- Required trailer/body type and load securing.
- Fragile, hazardous, oversized or high-value declarations.
- Permits, escort or route restrictions where required.

The system must match only to an approved vehicle whose documented capacity and configuration satisfy the job. A driver-entered free-text description is not proof of legal payload capacity. Require human review for oversized, hazardous, unusually heavy or regulated cargo.

Do not calculate a truck quote from distance alone when vehicle class, loading time, tolls, waiting time, permits, handling and route constraints materially affect cost. If no approved pricing schedule exists, request a human/operator quote and label it as pending—not a final price.

## 9. Driver and vehicle matching for business/logistics

Eligibility must combine:
- Driver approval and valid required documents.
- Vehicle-level approval and current active status.
- Correct vehicle class, body type and capacity.
- Service-area and route eligibility.
- Required insurance and permits, where applicable.
- Driver availability and working status.
- Cargo/passenger restrictions.
- Business-specific handling requirements.

The selected vehicle must be bound to the offer and booking. The business requester and relevant traveller/recipient should see the exact assigned vehicle identity before handoff or trip start, subject to role and privacy controls.

A vehicle substitution requires revalidation, a revised quote if material, updated customer notice and explicit confirmation. Preserve the original and replacement references in an audit trail.

This depends on the separate vehicle identity design: the current schema lacks booking-bound vehicle references and vehicle-level approval metadata. Do not release logistics workflows that claim verified capacity or exact vehicle assignment before this is fixed and tested.

## 10. Quotes, pricing and commercial transparency

The existing ride marketplace rule remains: the driver proposes a fare and the passenger accepts or declines. For other service categories, the price model must be explicitly selected:
- Driver-set offer.
- Approved fixed tariff.
- Human/operator quotation.
- Contracted business rate, only when a real agreement and billing process exist.

Every quote should state:
- Currency and total.
- What is included.
- What is excluded.
- Waiting/loading time assumptions.
- Number of stops and included distance/time, if relevant.
- Tolls, permits, handling or additional fees where known.
- Quote expiry.
- Conditions that trigger re-quotation.

Do not invent a platform commission, logistics surcharge, minimum fare, discount or guaranteed cheapest-price claim. If fees are not configured, say so. A quote must not be treated as accepted until an authorised user confirms it.

## 11. Delivery and job tracking

A business timeline should show factual milestones, for example:
- Request received.
- Quote pending / quote ready.
- Confirmed.
- Driver/vehicle assigned.
- Collection scheduled.
- Driver en route to pickup.
- Arrived at pickup.
- Goods/passengers handed over.
- In transit.
- Arrived at destination.
- Delivered / trip completed.
- Exception or dispute.

Each event should be server-authoritative, timestamped and attributable. Do not display an ETA unless it comes from a real routing source and is labelled as an estimate. If location becomes stale, show the last update time and status rather than a moving marker.

For multi-stop work, display the planned stop sequence and mark each completed stop. Reordering a stop must be recorded and may require re-quote and customer approval.

## 12. Notifications and communications

Notify only relevant roles:
- Requester: quote, confirmation, changes, exceptions and completion.
- Traveller: pickup and assigned vehicle details for their journey.
- Recipient: delivery progress and handoff instructions, where consented.
- Dispatcher: job exceptions and status changes.
- Finance viewer: receipts, reconciled payment and refunds, not private trip location.
- Driver: complete job instructions and authorised contact details.

Keep communications linked to the job. Do not expose all company members' personal phone numbers or unrelated trip history. Do not promise video calls, voice notes, masked calling or automated SMS until those channels are implemented and tested.

## 13. Billing, receipts and account statements

A business financial view may show:
- Booking/job reference.
- Requesting department or cost centre.
- Agreed quote and currency.
- Payment channel and provider status.
- Receipt and transaction reference.
- Refund/dispute state.
- Final reconciled amount.

Do not offer credit terms, monthly invoicing, stored wallet balances, automatic deductions or split billing until the ledger, reconciliation, authorisation and legal terms exist. A company statement must be derived from verified financial records, not client-side totals. A completed delivery is not proof of successful payment, and a payment redirect is not proof of provider confirmation.

The existing Paystack checkout/webhook has useful verification controls, but cancellation after successful payment is not yet connected to a complete refund workflow. Business/logistics bookings must remain subject to the same payment-aware cancellation and refund release gates.

## 14. Exceptions, claims and disputes

Support clear exception categories:
- No suitable vehicle or driver.
- Driver/vehicle substitution.
- Cargo does not match declaration.
- Site inaccessible or unsafe.
- Sender/recipient unavailable.
- Loading/unloading delay.
- Damage, loss or incomplete delivery.
- Wrong quantity or wrong destination.
- Route restriction or breakdown.
- Payment, quote or cancellation dispute.

Capture the job reference, reporting party, time, category, concise account and evidence references. Assign a named case owner once staffed. Separate allegation, evidence and verified finding. Provide a fair response route for both customer and driver, and preserve the relevant booking/payment events.

Do not promise cargo insurance or compensation unless a real insurance policy, claims process and legal terms exist. Clearly disclose any declared-value limits and exclusions only after they are approved.

## 15. Operations console and staffing

The operations team needs a role-restricted queue for:
- Business workspace verification.
- Scheduled and recurring jobs.
- Quote requests and re-quotes.
- Vehicle/capacity review.
- Parcel exceptions and delivery proof.
- Heavy-load/manual assessment.
- Driver and vehicle assignment exceptions.
- Payment reconciliation and refund cases.
- Damage/loss/claims and complaints.
- Customer and driver appeals.

A city operations lead should own local supply and service activation. A logistics reviewer should assess unusual loads and vehicle suitability. Finance support should handle reconciled payment disputes. Trust/safety staff should own safety incidents. Do not assume one admin account can safely perform every task without role separation and audit.

Do not advertise 24/7 support unless trained staff actually cover it. Publish actual operating hours and escalation channels.

## 16. Privacy, data protection and retention

- Share sender/recipient contact details only with the assigned driver and authorised roles for the relevant job.
- Reveal precise location only when needed for collection/delivery or an active trip.
- Restrict employee travel visibility to authorised business roles.
- Keep business financial records separate from driver identity documents.
- Store delivery proof and photos in private storage with narrow access.
- Do not collect unnecessary identity, contact-list or location data.
- Define retention and deletion periods for job messages, precise location, proof-of-delivery and claims evidence.
- Audit staff access to sensitive business and delivery records.
- Provide a route for correcting inaccurate business/member information.

## 17. Low-data and mobile-first experience

Business dispatchers, drivers, senders and recipients may all use phones:
- Keep the core workflow usable on iPhone and Android without a laptop.
- Use compact job cards and clear status timelines.
- Compress images and allow retry/resume for uploads.
- Keep forms short and reveal advanced logistics fields only when the service requires them.
- Preserve drafts safely when network connectivity fails.
- Show the last successful sync and avoid false real-time claims.
- Provide phone-friendly receipts and shareable job summaries.
- Keep accessibility, large touch targets and readable typography.

## 18. ₦0 implementation and release sequence

Do not enable paid infrastructure, paid maps, paid AI, paid SMS, paid KYC, paid storage or a plan upgrade for this roadmap. Reuse existing services within free quotas; if a required capability is unavailable, keep the workflow manual or mark it unavailable.

**Phase A — Backup and restore**
- Complete full database backup, authentication export and Storage file archive.
- Restore into an isolated environment and verify schema, policies, functions, users and files.
- No production schema or application change before this gate.

**Phase B — Business workspace foundation**
- Add workspace/member/role design in isolation.
- Test invitation, removal, least privilege and historical record access with synthetic companies.
- Keep individual bookings unchanged.

**Phase C — Parcel workflow**
- Implement parcel-specific intake, restrictions, sender/recipient contact and handoff milestones.
- Test failed delivery, wrong recipient, duplicate PIN, damage report and return process.

**Phase D — Goods and equipment logistics**
- Define vehicle capacity catalogue and required load fields.
- Establish human review for unusual/oversized/regulated cargo.
- Test load-to-vehicle compatibility and quote revision.

**Phase E — Business scheduling and statements**
- Implement authorised booking, recurring templates and occurrence confirmation.
- Build financial statements only from a verified ledger and payment reconciliation.
- Do not launch credit or monthly billing until fully supported.

**Phase F — Controlled service pilot**
- Start with a narrow, staffed city and service category.
- Prove real supply, delivery handoff, exception management, vehicle identity, payment/refund and support.
- Expand to additional cities and categories only after evidence supports it.

## 19. Acceptance tests

At minimum:
1. Individual user can still make existing ride bookings.
2. Business owner can create a workspace without creating a duplicate personal account.
3. Workspace roles enforce server-side access boundaries.
4. Removed member loses future access but historical records remain intact.
5. A business booking requires an authorised requester.
6. Staff trip passenger count cannot exceed confirmed vehicle seats.
7. Recurring templates do not create false confirmed trips.
8. Inactive city/service is rejected with a clear reason.
9. Parcel restrictions are shown before confirmation.
10. Driver sees only the contact details needed for the assigned delivery.
11. Pickup and delivery handoffs are recorded once and are idempotent.
12. Wrong recipient or repeated delivery PIN cannot falsely complete a delivery.
13. Cargo dimensions/weight and loading constraints are captured when required.
14. Vehicle capacity mismatch blocks assignment.
15. Oversized or regulated cargo is routed to human review.
16. Vehicle is bound to offer and booking; substitution requires re-confirmation.
17. Material job changes trigger re-quote and customer approval.
18. Quote includes currency, scope, exclusions and expiry.
19. Payment success is verified by provider event, not redirect.
20. Cancellation after payment invokes verified refund workflow.
21. Business statements reconcile to ledger entries.
22. Sensitive business, employee, recipient and location data are role-restricted.
23. Low-data retries do not duplicate jobs, charges or delivery events.
24. Existing profiles, bookings, messages, driver verification and admin workflows remain intact.

## 20. Known gaps and implementation status

This is a design specification, not evidence that business or logistics workflows are already fully operational.

Known constraints:
- Existing frontend includes Business and Logistics service options, but their complete commercial, cargo-capacity and operational workflows are not established by the read-only review.
- The AI booking assistant is a design specification, not a live AI dispatcher.
- Current vehicle records lack complete vehicle-level approval, capacity verification and booking-bound vehicle assignment.
- Passenger vehicle confirmation and vehicle substitution reconfirmation are not implemented.
- The payment system does not yet provide a complete refund workflow, business ledger or driver payout process.
- No cargo insurance/claims promise should be made without an actual policy and claims operation.
- Full database/Auth/Storage backup and isolated restore remain incomplete; synthetic end-to-end tests have not been run.

No production application code, database schema, user data, business account, booking, payment, storage object, secret, infrastructure or deployment was changed while preparing this document.

## 21. Decisions before implementation

1. Which business and logistics service is the first pilot: staff rides, parcel delivery, general goods or equipment transport?
2. What vehicle classes and load-capacity data can be verified reliably?
3. Which cargo categories are prohibited, restricted or require manual approval?
4. What proof-of-pickup and proof-of-delivery method is practical and affordable?
5. What pricing model applies to each non-ride service?
6. Which support and claims processes can be staffed in the pilot city?
7. What data retention rules apply to employee travel, recipient details and delivery evidence?
8. Which city and service category have enough real supply to operate safely?

Until backup/restore, vehicle eligibility, payment/refund integrity and staffed exception handling are proven, keep this as a blueprint and do not market unimplemented logistics, insurance, credit or nationwide availability as live.
