# TIMOVO Fleet and Vehicle Partner Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only product, commercial and operations specification — proposed, not implemented  
**Scope:** Nigeria-first pilot with a localization framework for future markets  
**Change boundary:** Documentation only. No partner, driver, vehicle, booking, payment, account, database, application or production setting was changed.

## 1. Purpose

TIMOVO should allow capable people to become drivers even when they do not own a vehicle. A driver may use a personally owned vehicle, a family/partner vehicle, a lawful rental vehicle or a fleet vehicle, provided the driver and the exact vehicle pass the required checks.

The programme connects four parties:
1. **Driver:** operates the vehicle and provides the trip service.
2. **Vehicle owner / fleet partner:** supplies or authorizes use of the vehicle.
3. **TIMOVO:** verifies eligibility, provides the marketplace and manages platform rules and support.
4. **Passenger:** chooses a driver offer and receives the exact approved vehicle disclosed for the booking.

**Core promise:** access to a vehicle must create opportunity, not a debt trap. TIMOVO must not allow hidden rent, surprise deductions, coercive contracts, unsafe vehicles or unapproved vehicle substitutions.

This programme does not promise vehicle financing, guaranteed trips, guaranteed income, insurance cover, employment status or rental availability. Any such benefit needs a separately funded, contracted and legally reviewed offer.

## 2. Existing system: verified baseline

A read-only review of the development branch and Supabase schema found:

### 2.1 Existing driver arrangement fields
The `drivers` table already includes:
- `vehicle_arrangement`.
- `partner_vehicle_owner_name`.
- `partner_vehicle_owner_phone`.
- `partner_vehicle_permission`.
- `rental_provider`.
- `rental_agreement_reference`.
- `operating_state` and `operating_city`.
- Driver verification and availability status.

This is a useful starting point: the product already recognizes that a driver may not personally own the vehicle.

### 2.2 Existing vehicle records
The `vehicles` table currently contains vehicle ID, driver ID, vehicle type, make, model, plate number and creation timestamp.

The reviewed table does not itself provide a full fleet-owner/partner account, vehicle-owner lifecycle, rental payment ledger, per-vehicle approval history, vehicle condition inspection, vehicle-linked insurance evidence, vehicle expiry/renewal or booking-bound vehicle snapshot.

### 2.3 Existing verification documents
The `driver_verification_documents` table records driver-level document type, private object path, review status/note and review metadata. This is not sufficient by itself to prove that each vehicle's registration and insurance correspond to that specific vehicle.

### 2.4 Current booking and financial boundary
Bookings record the customer, service type, pickup, destination, city, vehicle type, currency, status, assigned driver and agreed fare. The reviewed booking schema does not demonstrate a complete owner-rent settlement ledger, owner share, driver payable, platform fee allocation or immutable vehicle snapshot.

The existing payment-attempt records are not a complete multi-party settlement ledger. Do not route rental payments or split trip proceeds through production until the ledger, provider integration, reconciliation, refunds and support process have been designed and tested.

**Conclusion:** the current driver arrangement fields are a foundation, not a complete partner programme. Do not present partner onboarding, fleet settlement or vehicle-owner protection as already operational.

## 3. Programme principles

1. **Open access:** vehicle ownership is not a condition for applying as a driver.
2. **One vehicle, one approval:** each vehicle is individually verified for its permitted service.
3. **One booking, one exact vehicle:** the passenger sees the exact approved vehicle assigned.
4. **Written terms:** driver and owner understand costs, responsibilities, duration and exit rights before use.
5. **No hidden deductions:** all rent, deposits, fees and trip deductions are disclosed in writing.
6. **No compulsory debt:** no loan, deposit or paid membership is required merely to receive trip offers.
7. **Driver autonomy:** drivers choose when to work and may go offline; rental terms must not disguise a compulsory shift unless a lawful separate employment/lease arrangement is clearly established.
8. **Fair owner protection:** owners receive agreed payments and clear condition/incident records.
9. **Fair driver protection:** drivers cannot be charged arbitrary penalties or held responsible for pre-existing damage.
10. **Passenger protection:** vehicle identity, roadworthiness, insurance and substitution rules are enforced.
11. **Human review:** disputes and serious restrictions receive evidence-led human review and appeal.
12. **Local legality:** insurance, permits, taxes, consumer rules, commercial vehicle licensing and contract law must be reviewed in each jurisdiction.

## 4. Partner categories

### 4.1 Individual vehicle owner
An individual authorizes a named driver to use a specific vehicle. TIMOVO verifies the owner's authority, consent, vehicle documents and the driver's eligibility.

### 4.2 Family or personal partner
A family member or other private owner permits a driver to use the vehicle. The relationship itself is not proof of permission. Consent and commercial-use permission must be verified.

### 4.3 Independent rental provider
A rental company offers vehicles under a written agreement. The agreement must permit the intended ride-hailing/delivery use and identify insurance, maintenance and liability responsibilities.

### 4.4 Fleet operator
A business owns or lawfully controls multiple vehicles and assigns specific approved vehicles to eligible drivers. A fleet may have a manager account, but it must not share driver credentials or bypass individual driver checks.

### 4.5 Cooperative or community fleet
A legally constituted cooperative or shared-vehicle group may participate if ownership/authority, vehicle custody, insurance, financial records and driver assignment can be verified.

### 4.6 Future finance / lease-to-own partners
Vehicle financing or lease-to-own may be considered only after legal, affordability, consumer-credit, repossession and hardship protections are designed. It is not part of the initial pilot and must not be marketed as approved.

## 5. Partner eligibility and due diligence

Before accepting a partner:
- Verify legal identity and authority to own, lease or provide the vehicle.
- For a business, verify registration and authorized signatory as required by local law.
- Confirm a real contact and support channel.
- Confirm the partner may lawfully provide vehicles for commercial passenger or delivery use.
- Review insurance scope and exclusions.
- Confirm maintenance, breakdown, accident and replacement arrangements.
- Confirm no unresolved pattern of coercion, fraud or unsafe vehicle supply.
- Explain data use and obtain appropriate consent.
- Sign a clear agreement before any driver receives the vehicle.

Do not demand unnecessary personal information. Do not publish partner identity documents or private contact details to drivers/passengers. Background screening must be lawful, proportionate, relevant and disclosed.

### 5.1 Partner onboarding states
Proposed states:
- Application started.
- Identity/business review pending.
- Authority/ownership evidence pending.
- Agreement review pending.
- Vehicle inspection pending.
- Approved for defined vehicle/service scope.
- Restricted pending review.
- Suspended.
- Rejected with reason.
- Closed / voluntarily withdrawn.

A partner must not be shown as “verified” merely because an application was submitted.

## 6. Vehicle-specific verification remains mandatory

Every partner-supplied vehicle must pass the same vehicle-specific standard as a driver-owned vehicle:
- Exact vehicle type/class, make, model, colour and registration.
- VIN/chassis or other lawful unique identifier.
- Registration and proof of lawful authority to supply/use the vehicle.
- Insurance valid for the actual commercial activity and named/eligible driver.
- Roadworthiness and required inspection.
- Photos and condition record.
- Permitted TIMOVO service classes and passenger/cargo capacity.
- Inspection reviewer, date, decision, reason and renewal/expiry.
- Vehicle approval status and audit history.

The owner/partner's approval does not automatically approve every vehicle in its fleet. A vehicle cannot be swapped into a booking simply because the fleet partner is trusted.

### 6.1 Vehicle condition report
At handover, create a timestamped condition report with:
- Exterior and interior photographs.
- Existing scratches, dents, glass/wheel damage and missing accessories.
- Odometer reading where appropriate.
- Fuel/charge level.
- Safety equipment and supplied items.
- Keys, documents and accessories transferred.
- Driver and owner/agent acknowledgement.

At return or change of custody, repeat the report. A damage dispute should compare the handover and return records, not rely solely on one party's claim.

## 7. Driver-to-vehicle assignment

A partner relationship does not make every driver automatically eligible. Each driver must independently pass identity, licence, document and Academy requirements.

Proposed assignment lifecycle:
1. Partner lists a vehicle and proves authority to supply it.
2. TIMOVO verifies vehicle documents and completes the required inspection.
3. Vehicle is approved for a defined service, location and validity period.
4. Partner offers the vehicle to an eligible driver under written terms.
5. Driver reviews all costs, responsibilities, deposits, duration and exit terms.
6. Both parties accept the agreement.
7. TIMOVO records the assignment and effective dates.
8. Driver is permitted to use only the approved vehicle(s) assigned to them.
9. Vehicle and driver remain independently compliant.
10. Assignment ends through a recorded return/handover process.

A driver must be able to see which vehicles they are authorized to use. A fleet manager must not impersonate the driver or operate the driver's account.

### 7.1 Assignment restrictions
- One vehicle cannot be assigned to two drivers for overlapping periods unless the operating model explicitly supports shift handovers and custody is tracked.
- A driver may not lend the vehicle to an unapproved person.
- A partner may not silently change a vehicle after a booking is accepted.
- A vehicle with expired insurance, inspection or approval must not receive eligible trip requests.
- If an assigned vehicle becomes unsafe, it must be taken offline and replaced only through a new verified assignment.
- A vehicle's approval must be scoped to its actual category and permitted service, not generalized.

## 8. Driver-owner agreement: minimum fair terms

TIMOVO should provide a plain-language agreement template for independent legal review. It should clearly state:

### 8.1 Parties and vehicle
- Legal names and contact details of parties.
- Vehicle make/model/colour/plate and unique identifier.
- Evidence of ownership or lawful authority.
- Permitted driver(s), services, city and use period.
- Handover and return condition records.

### 8.2 Cost and payment
- Rent amount and currency.
- Whether rent is daily, weekly, monthly, per shift or another transparent basis.
- Due date and accepted payment method.
- Deposit amount, purpose, custody and refund deadline.
- Late-payment rule and grace period.
- Who pays fuel/energy, maintenance, tyres, cleaning, tolls, parking and data.
- Who pays insurance and required inspection.
- Any owner share of trip proceeds, with exact calculation and timing.
- Any deductions, with no open-ended authorization.
- Receipts and dispute route.

**No double charging:** if a rental price already includes maintenance or insurance, do not deduct those costs again from the driver unless the contract clearly identifies a separate legitimate charge.

### 8.3 Responsibilities
- Daily pre-trip checks and reporting.
- Scheduled servicing and who books/pays.
- Breakdown, towing and replacement vehicle process.
- Accident notification and insurer contact.
- Fines, tolls and parking responsibility based on evidence and legal liability.
- Vehicle use restrictions.
- Security, keys, custody and return condition.
- Prohibition on unlawful use, dangerous driving and unauthorized subletting.

### 8.4 Fair termination
- Notice period and permitted immediate termination grounds.
- Return location and handover process.
- Final rent reconciliation.
- Deposit reconciliation and itemized deductions.
- Access to copies of condition reports.
- Appeal or independent dispute process.
- Protection against seizure/retention of personal belongings.
- No threats, violence, unlawful confinement or intimidation.

A contract must not waive statutory rights or remove mandatory insurance and consumer protections.

## 9. Rental affordability and anti-exploitation policy

TIMOVO should make vehicle access commercially realistic without promising a driver's income.

Required safeguards:
- No undisclosed joining fee or mandatory TIMOVO subscription.
- No forced purchase of fuel, accessories or services from a partner.
- No automatic deduction from trip proceeds without a valid, clear mandate and auditable ledger.
- No changing rent retroactively during an agreed term.
- No arbitrary fines or confiscation of identity documents, phones or personal property.
- No interest or penalty that violates local law.
- No requirement to work unsafe hours to meet rent.
- No guaranteed-income claims to persuade a driver to rent.
- No punishment by TIMOVO merely because a driver declines an offer or goes offline.
- Provide an itemized statement of rent and deductions.
- Drivers may raise a confidential complaint without retaliation.

### 9.1 Driver affordability test
Before recommending a rental arrangement, show a driver a realistic, non-guaranteed break-even illustration:
- Rent due for the selected period.
- Estimated fuel/energy and maintenance contribution.
- Insurance or other costs actually payable by the driver.
- Platform fees and payment charges if approved.
- Expected operating hours and plausible demand range, clearly labelled as uncertain.
- Driver's estimated net after expenses.

Use city-specific observed data only after a sufficient sample exists. Until then, show the formula and a range rather than a fabricated daily earnings promise.

### 9.2 Break-even formula
`Required completed trips = (rental cost + driver operating costs + other fixed costs) / average driver net contribution per trip`

The model must account for unpaid pickup distance, waiting time, empty return travel and downtime. A driver should not be encouraged to rent a vehicle if the available evidence suggests the arrangement is likely to be uneconomic.

## 10. Trip revenue and owner settlement

The initial product is a driver-proposed-fare marketplace: eligible drivers submit fares and the passenger chooses an offer. The owner/partner relationship is separate from the passenger's fare negotiation.

Before any automated split or collection:
- Define whether the driver pays rent separately or the platform collects an agreed owner share.
- Avoid a confusing mixture of rent, commission and per-trip deductions.
- Show driver gross fare, platform fee, owner share, payment-provider charge and driver net separately.
- Define whether owner payment is due on completed trips, calendar periods or a fixed rental schedule.
- Define treatment of cancellations, refunds, chargebacks, cash trips and disputed trips.
- Do not pay a partner from a trip that is still under a legitimate dispute without a clear reserve/hold policy.
- Provide owner and driver statements with matching transaction references.
- Reconcile daily and resolve unmatched transactions.
- Record corrections as new entries; never silently edit a completed settlement.

**Important:** the current inspected schema does not establish this multi-party ledger. No split-payment or rent-deduction feature should be enabled until a complete ledger and provider reconciliation are tested.

## 11. Insurance, accidents and liability

Insurance must be confirmed for the real operating arrangement, not assumed from a personal-use policy or a partner's verbal assurance.

Before a vehicle is activated:
- Confirm the policy is valid and covers the vehicle's intended commercial use.
- Confirm the permitted driver and passenger/cargo activity.
- Check exclusions, excess/deductible, geographic scope and claim process.
- Confirm who pays the premium and excess.
- Confirm the policy remains valid for the entire assignment period.
- Obtain qualified local legal/insurance review.

After an incident:
1. Prioritize safety and local emergency services where needed.
2. Do not imply that an in-app button dispatches emergency responders unless it truly does.
3. Preserve relevant booking, vehicle and incident references.
4. Notify the insurer/owner through the agreed route.
5. Provide a human TIMOVO support route.
6. Record the incident without prejudging fault.
7. Prevent unsafe vehicle reuse until cleared.
8. Provide both driver and passenger a fair way to submit evidence.

TIMOVO must not claim to provide insurance unless a real, legally valid policy exists and the covered persons, events, limits and exclusions are accurately disclosed.

## 12. Maintenance, breakdown and replacement

The agreement must assign responsibility for:
- Routine servicing.
- Safety defects and immediate stop-use decisions.
- Tyres, brakes, lights, steering and other critical systems.
- Breakdown response and towing.
- Replacement vehicle availability, if offered.
- Cost approval before non-emergency repairs.
- Maintenance records and next service date.

Drivers should be able to report a defect and take a vehicle offline without a hidden availability penalty. A vehicle should not return to service until required repairs and re-inspection are complete.

Do not promise a replacement vehicle unless a real partner can supply it within a defined service area and time window.

## 13. Partner conduct and driver protection

Partners and fleet managers must:
- Treat drivers with dignity.
- Provide clear and accurate vehicle condition information.
- Honour agreed rental terms.
- Avoid threats, harassment, discrimination, retaliation or physical intimidation.
- Never retain a driver's identity documents, phone or personal property as leverage.
- Provide itemized charges and return deposits under the contract.
- Avoid pressuring drivers to speed, work while fatigued or accept uneconomic trips.
- Respect driver privacy and personal time.

Drivers must:
- Use the assigned vehicle lawfully and only within the agreement.
- Maintain cleanliness and carry out agreed checks.
- Report damage, defects and incidents promptly.
- Not lend, sublet or alter the vehicle without authorization.
- Respect owners' property and agreed return terms.
- Never falsify condition reports, trip activity or expenses.

Passengers retain the same right to respectful, safe service. Mutual conduct and anti-violence rules apply across all relationships.

## 14. Disputes and fair resolution

Dispute categories:
- Rental price or unexpected deduction.
- Deposit return.
- Vehicle pre-existing damage versus new damage.
- Maintenance and repair responsibility.
- Insurance validity or claim handling.
- Unauthorized vehicle substitution.
- Vehicle downtime and replacement.
- Owner/driver access or handover.
- Harassment, threats, coercion or retaliation.
- Trip earnings or settlement reconciliation.

Process:
1. Accept a report through a secure channel.
2. Acknowledge it with a case reference and realistic response expectation.
3. Preserve relevant agreement, handover, vehicle and transaction records.
4. Obtain both parties' accounts and evidence.
5. Use a trained human reviewer who is not the subject of the complaint.
6. Apply proportionate interim safety measures where necessary.
7. Explain the decision and evidence basis.
8. Allow appeal and independent review.
9. Record the outcome in an append-only audit history.

TIMOVO is not a court and should not pretend to determine legal ownership or override an insurer, regulator or court. Where appropriate, refer parties to lawful independent dispute resolution or relevant authorities.

## 15. Partner standards, audits and removal

Monitor:
- Document and insurance validity.
- Vehicle inspection compliance.
- Maintenance and breakdown history.
- Accuracy of vehicle listings.
- Complaint and appeal outcomes.
- Deposit return and settlement timeliness.
- Driver-reported coercion or hidden charges.
- Unauthorized vehicle substitutions.
- Safety incidents and corrective actions.

A partner may be coached, restricted, suspended or removed after a fair evidence-led review. A single unsubstantiated allegation must not automatically end a partner relationship. Immediate temporary holds may be justified where there is a credible imminent safety risk.

Partners must not be allowed to retaliate against drivers who report unsafe vehicles or contract violations.

## 16. Proposed partner portal and technical model

This is a logical design only. No schema migration is authorized.

Potential additive entities:
- `fleet_partners`: legal identity, partner type, verification status, authorized contacts and audit timestamps.
- `fleet_partner_documents`: private evidence, type, validity and reviewer history.
- `fleet_vehicles`: partner ownership/authority and vehicle lifecycle, linked to the canonical vehicle record.
- `vehicle_verifications`: inspection, linked documents, approval scope, reviewer, dates and status.
- `vehicle_assignments`: partner, vehicle, driver, agreement version, effective dates, status and handover evidence.
- `vehicle_condition_reports`: before/after photos, condition checklist, odometer/fuel where appropriate and acknowledgements.
- `rental_agreements`: signed agreement version, rent terms, deposit, responsibilities and termination.
- `rental_ledger_entries`: immutable rent, deposit, payment, refund, adjustment and reconciliation events.
- `partner_disputes`: case category, evidence references, reviewer, outcome and appeal history.

Technical requirements:
- Preserve existing driver, vehicle, profile, booking and document records.
- Do not make a fleet partner a driver by implication.
- Do not grant fleet managers access to driver passwords, private messages or unrelated personal data.
- Server-side authorization must scope every operation to the partner, assigned driver and vehicle.
- Prevent overlapping assignments unless an explicitly supported shift handover is recorded.
- Enforce approval, insurance and inspection expiry at offer eligibility and booking assignment.
- Bind accepted bookings to the exact approved vehicle snapshot.
- Keep private evidence in restricted storage with short-lived access.
- Use immutable financial events and idempotency keys.
- Separate owner statements from driver statements while reconciling to the same underlying events.
- Record all approval, assignment, handover, payment and dispute actions.
- Apply data minimization and a documented retention/deletion schedule.

Do not implement until full backup/restore is proven, migrations are recovered/reconciled, RLS and RPC authorization are reviewed, and an isolated test environment is available.

## 17. Partner and driver user experience

### Driver view
- Vehicle partner name and verified status.
- Vehicle details and approval expiry.
- Rent amount, period, due date and deposit.
- All costs and responsibilities.
- Agreement copy and version.
- Assignment start/end and return process.
- Condition report and evidence.
- Earnings statement and rent receipts, if settlement is integrated.
- Support and confidential dispute route.

### Partner view
- Business/owner verification status.
- Vehicles and their individual approval states.
- Assigned drivers and agreement dates.
- Inspection and document expiry alerts.
- Handover/return records.
- Rent and settlement statements.
- Maintenance/incident reports.
- Support and dispute status.

### Passenger view
Passengers should see only the information needed to identify the assigned vehicle and complete the trip safely. They should not see owner identity documents, rental amounts, private partner contacts, contract details or driver-owner disputes.

## 18. Pilot strategy

Do not launch a complex rental marketplace before TIMOVO can verify and support it.

### Phase 0 — Policy and legal preparation
- Review commercial vehicle and insurance rules in the pilot jurisdiction.
- Finalize partner due diligence and agreement template.
- Define vehicle inspection responsibility.
- Define rent/deposit and dispute policies.
- Confirm support and incident escalation.

### Phase 1 — Manual partner pilot
- Start with a very small number of vetted partners and vehicles.
- Use documented agreements and manual verification.
- Keep rent paid directly between parties unless a tested ledger/provider supports platform collection.
- Verify each driver and vehicle independently.
- Capture handover/return condition reports.
- Review complaints and economics before expansion.

### Phase 2 — Controlled product design
- Design partner portal and vehicle assignment lifecycle.
- Design vehicle-level approval and booking-bound snapshots.
- Design immutable rent/settlement ledger if automation is justified.
- Test access controls and dispute history with synthetic accounts.

### Phase 3 — Limited expansion
- Add partners only when reviewer and support capacity can handle them.
- Publish partner quality standards.
- Audit deposit returns, vehicle downtime and driver net economics.
- Suspend expansion if safety or dispute resolution falls behind.

### Phase 4 — Market localization
For each new country, separately review:
- Commercial insurance.
- Vehicle inspection and registration.
- Rental and consumer contract law.
- Tax and payment rules.
- Driver licensing.
- Data protection.
- Vehicle financing/credit regulation, if ever introduced.

## 19. Success measures

Track:
- Number of approved partners by category.
- Number of individually approved vehicles by class and city.
- Percentage of vehicles with current insurance and inspection.
- Time to verify a partner and vehicle.
- Active driver-to-approved-vehicle coverage.
- Vehicle downtime and breakdown rate.
- Vehicle substitution/mismatch complaints.
- Driver net earnings after rent and operating costs, with sample-size safeguards.
- Rental cost as a share of driver gross and net earnings.
- Deposit return timeliness.
- Disputes per assignment and appeal outcomes.
- Owner settlement accuracy and reconciliation exceptions.
- Passenger safety and service quality.
- Partner and driver retention.

Do not measure success by the number of signed partner agreements alone. A partner with no inspected vehicles or no active eligible drivers adds no real operating capacity.

## 20. Launch gates

No partner vehicle may be used for public trips until:
- Partner authority and identity are verified.
- The individual vehicle passes the required inspection.
- Registration and commercial-use insurance are valid.
- The driver is independently approved and Academy-complete.
- A written agreement is accepted by both parties.
- Vehicle assignment and custody are recorded.
- Passenger-facing vehicle identity is exact and booking-bound.
- Support, incident and dispute procedures are staffed.
- Legal review confirms the arrangement is lawful.
- Financial responsibilities and payment terms are unambiguous.

No automated rent collection, split payouts, lending, deposit custody or lease-to-own programme until the financial, legal, security and reconciliation gates are separately passed.

## 21. Decisions required before implementation

1. Which vehicle classes are eligible for the first pilot?
2. Will the first partner pilot use individual owners, rental providers, fleets or one category only?
3. Who performs physical inspection and how is independence ensured?
4. Which party pays for insurance, servicing, tyres, breakdowns and inspection?
5. What contract model and local legal review are required?
6. Will rent be paid directly between driver and owner initially?
7. What deposit cap, refund deadline and dispute evidence standard are lawful and fair?
8. What partner support coverage can TIMOVO actually provide?

These are open decisions, not hidden assumptions. The initial recommendation is to begin with a small manual partner pilot, direct transparent payment between the parties, no TIMOVO-held deposits and no automated revenue split until the platform's ledger and support are proven.

## 22. Explicit implementation boundary

This document is a proposed programme and technical specification:
- No partner was created or approved.
- No driver or vehicle record was changed.
- No vehicle was assigned or inspected.
- No rental agreement was issued or signed.
- No deposit, rent or trip payment was collected.
- No payment split or payout was enabled.
- No database schema, policy, RPC, source code, storage or deployment was changed.

**Final standard:** TIMOVO should make vehicle access fair and transparent. A driver without a car should have a legitimate route to work, a vehicle owner should have a fair and accountable arrangement, and passengers should receive the exact verified vehicle promised for their trip.
