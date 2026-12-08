# TIMOVO Driver Prosperity Programme
**Date:** 8 December 2026  
**Status:** Proposed policy and product specification — not implemented  
**Branch:** `feature/timovo-live-trip-map`

## 1. Purpose

TIMOVO should be a platform where drivers can earn fairly, understand their money, choose when they work, stay safe, receive respectful treatment and grow their livelihoods. The programme must also keep passenger prices affordable and TIMOVO financially sustainable.

This is not a promise of guaranteed income, employment, insurance, discounts or payouts. Each benefit must be funded, contracted, legally reviewed and operationally tested before it is advertised.

**Core promise:** no hidden deductions, no arbitrary penalties, no punishment merely for declining a trip, and no unexplained account restriction.

## 2. The driver prosperity commitments

1. **Transparent earnings:** show gross fare, every deduction and estimated net earnings before a driver commits.
2. **Freedom to choose:** drivers choose their working hours, can go offline and can decline requests without a hidden acceptance-rate penalty.
3. **Predictable money:** publish payout timing, fees, eligibility, failed-payout handling and support route before enabling payouts.
4. **Respect and safety:** protect drivers from threats, harassment, violence, discrimination, unsafe passengers and retaliation.
5. **Fair accountability:** investigate evidence, explain decisions and offer a meaningful appeal.
6. **Practical benefits:** prioritize useful, low-cost partnerships over flashy promises.
7. **Opportunity to grow:** provide training, service-quality recognition and optional paths into fleet or business operations.
8. **No debt trap:** no borrowing, subscription or paid membership should be required to receive trip offers.

## 3. Earnings transparency: the driver money screen

Every offer card should show, before the driver submits or accepts a fare:

- Pickup and destination information permitted for that stage.
- Estimated distance and time, clearly labelled as estimates.
- Driver-proposed passenger fare.
- TIMOVO platform commission or fixed fee, if any.
- Any payment processing deduction and who pays it.
- Any lawful toll or pass-through cost.
- Estimated driver net amount.
- Payment method and expected settlement timing.
- Whether the trip includes a disclosed promotion funded by TIMOVO or another party.

After completion, the trip receipt should preserve the final agreed fare and each adjustment. Drivers should be able to open a daily and weekly statement showing completed trips, gross fares, fees, cash collected, electronic payments, adjustments, refunds/disputes and payout status.

**Never display a misleading “you earned” figure that is actually the gross passenger fare.** Clearly distinguish gross fare, estimated net earnings and money actually paid out.

## 4. Commission and platform fee policy

Do not copy Bolt's or inDrive's commission and do not announce a universal percentage without evidence. A rate that works in one city, vehicle class or trip length may make another trip uneconomic.

### Required rules
- Publish the fee before a driver accepts work.
- Apply the disclosed rule consistently to the relevant city, service and payment method.
- No retroactive fee changes to an accepted booking.
- No undisclosed cash-collection fee, withdrawal fee or compulsory subscription.
- Show the naira amount and percentage where a percentage is used.
- Record fee-policy version on every trip and financial ledger event.
- Provide notice before future policy changes, subject to local law.
- Do not charge a driver a platform commission on a cancelled trip unless a clearly disclosed, lawful and fair policy has been approved and tested.

### Commission experiments before a decision
Model and test these options using synthetic data and driver interviews:
1. Low percentage commission.
2. Fixed, capped platform fee per completed trip.
3. City/service-specific fee with a published maximum.
4. A limited introductory pilot fee, funded within a defined budget and end date.

Compare driver net hourly earnings, passenger total price, platform contribution margin, short-trip viability, driver retention and service fulfilment. Do not select the lowest headline commission if hidden fees or poor support make the real cost higher.

**Decision remains open:** the actual commission rate, cap, fee payer and any introductory offer require unit-economics evidence and explicit business approval.

## 5. Driver net earnings and affordability model

For each city/service, estimate:

`Driver net = fare received - platform fee - payment fee paid by driver - vehicle owner share - trip operating costs`

Operating costs should include realistic fuel/energy, maintenance, tyres, data, cleaning, insurance and vehicle rental/finance where relevant. Do not present a precise net figure if cost inputs are unknown; show an estimate range and explain assumptions.

Track:
- Net earnings per engaged hour.
- Net earnings per online hour (including unpaid waiting).
- Net earnings per kilometre.
- Fuel/energy and maintenance assumptions.
- Empty travel to pickup.
- Rental/owner share where applicable.
- Passenger total cost per kilometre and per minute.
- Platform contribution margin after payment, support, insurance and operating costs.

Use driver research to validate actual costs; do not assume every driver owns their vehicle or has the same fuel economy.

## 6. Driver choice, availability and work commitment

- Drivers decide when to go online and offline.
- A driver may decline or ignore an offer without an acceptance-rate penalty.
- Do not use online hours as a compulsory employment schedule unless a separate lawful contract explicitly establishes one.
- When online, the driver must keep availability truthful, use an approved vehicle, maintain current required documents and follow safe driving practices.
- Drivers should accept only trips they can reasonably complete.
- Repeated accepted-trip no-shows, avoidable late cancellations, deliberate misrepresentation or substantiated unsafe conduct may be reviewed under published rules.
- Explain the difference between declining a request and cancelling an already accepted trip.
- Provide an easy way to pause requests, report an unsafe pickup and return offline after a trip.
- Never encourage speeding or unsafe driving to improve ETA or ratings.

## 7. Payout reliability and financial records

Payouts must not be enabled until the financial ledger, provider integration, reconciliation and support process are complete.

Before launch, publish:
- Supported payout methods and eligibility.
- Settlement timetable, cut-off times and weekends/holidays.
- Minimum payout, if any, and why it exists.
- All payout/provider charges and who pays them.
- Failed, delayed, reversed and returned payout procedures.
- How drivers can dispute a statement or payout.
- What happens to cash trips and cash collected on behalf of the platform.
- Tax reporting and legally required deductions, if applicable.

Technical controls:
- Immutable, auditable ledger entries for fare, commission, provider fee, driver payable, payout, refund, reversal and adjustment.
- Unique event/idempotency keys to prevent duplicate posting.
- Provider-confirmed payout references and status reconciliation.
- No editing a completed payout to hide a correction; record a separate adjustment.
- Daily exception queue for missing, delayed or mismatched settlements.
- Driver-visible status: pending, processing, paid, failed, reversed or under review.
- Least-privilege access and audit trail for financial support staff.

Never promise instant payouts unless the provider, funding, fraud controls and operational support can actually deliver them.

## 8. Cancellation, waiting and no-show fairness

A fair policy should distinguish:
- Passenger cancels before a driver accepts.
- Passenger cancels after acceptance.
- Driver cancels before pickup.
- Passenger is not at the confirmed pickup.
- Driver does not arrive or materially misrepresents arrival.
- Pickup is unsafe or inaccessible.
- Vehicle or driver identity does not match the booking.
- Network outage, app error or force majeure.
- Trip is ended early because of an emergency or safety concern.

Principles:
- Show any possible fee and waiver conditions before booking.
- Do not automatically charge either party merely because a cancellation occurred.
- Use verifiable timestamps and events, not one party's unsupported allegation alone.
- Provide a grace period and a practical contact route for pickup problems.
- Pay drivers fairly for qualifying wasted time only under a funded, disclosed and technically reconciled policy.
- A safety-related cancellation should not be treated as misconduct merely because a trip was not completed.
- Give both parties a dispute and appeal route.
- Never claim a refund or driver compensation is complete until the payment provider/ledger confirms it.

## 9. Driver safety and protection

TIMOVO must provide a genuine response process, not just an emergency icon.

Required protections:
- Clear emergency instructions and a separate route to TIMOVO support.
- Two-way reporting for threats, harassment, discrimination, assault, robbery, property damage and unsafe conduct.
- Booking-linked evidence and a privacy-protecting contact method.
- A staffed or monitored support queue during honestly published operating hours.
- Case acknowledgement, named owner, severity escalation, action history and outcome.
- Safety exit for a driver who reasonably feels at risk, without ordinary cancellation penalties.
- A process to report unsafe pickup locations, threatening passengers and vehicle-related hazards.
- Human review and appeal for restrictions.
- No automatic account suspension solely because a report is filed.
- No retaliation against good-faith reporters.

Do not claim insurance cover until TIMOVO has a signed policy with a licensed insurer, confirmed eligibility, exclusions, limits, claim process and tested claim routing. Explain whether cover applies to the driver, passengers, vehicle, third parties or personal belongings.

## 10. Driver benefits: practical staged programme

Benefits should be introduced only when a partner agreement exists, pricing is verified and the benefit can be used in the pilot city.

### Stage A — Low-cost benefits TIMOVO can build itself
- Clear weekly earnings statement.
- Driver education and safety resources.
- Transparent trip and fee history.
- Fast access to driver support during published hours.
- Recognition for consistent, substantiated service quality.
- Easy document expiry reminders.
- Clear account status and appeal progress.
- Optional driver community feedback sessions.

### Stage B — Partner benefits (only after signed agreements)
- Negotiated fuel/energy discounts.
- Vehicle servicing, tyres and spare-parts discounts.
- Roadside assistance.
- Driver accident/health or vehicle insurance products from licensed providers.
- Phone/data bundles.
- Driver training and road-safety certification.

Every partner benefit must state the provider, price, eligibility, exclusions, location, expiry and complaint route. Never advertise a discount based on an unverified verbal promise.

### Stage C — Longer-term livelihood opportunities
- Vehicle-owner and fleet-partner onboarding.
- Transparent rental/lease partnerships with written agreements.
- Driver mentor/trainer roles.
- Business delivery and corporate transport opportunities.
- Optional fleet management tools.
- Savings products or financial services only through properly licensed partners, with clear consumer protections.

Do not make credit or vehicle financing a condition of platform access. Avoid high-cost loans, wage advances that create dependency, and opaque deductions from future earnings.

## 11. Respect, ratings and performance

Performance measurement must be balanced and evidence-based.

Useful indicators:
- Accepted-trip completion.
- Driver-caused and passenger-caused cancellations, classified by reason.
- Pickup punctuality adjusted for traffic and app/network errors.
- Confirmed vehicle identity compliance.
- Safety and conduct findings after review.
- Passenger feedback and driver feedback.
- Complaint resolution and appeal outcomes.

Safeguards:
- Do not punish a driver for declining requests or going offline.
- Do not let one low rating automatically suspend a driver.
- Exclude verified app/network failures and safety exits from ordinary reliability penalties.
- Consider traffic, weather, pickup pin accuracy and passenger readiness.
- Give notice of a concern, explain the evidence where safe, allow a response and record the decision.
- Use temporary protective restrictions only where risk justifies them, with prompt human review.
- Provide a meaningful appeal route and record reversals to detect unfair patterns.

Passengers must also be held to the mutual conduct code: no abuse, threats, harassment, intimidation, discrimination, physical violence, property damage or retaliation against drivers.

## 12. Driver dashboard product requirements

Recommended dashboard sections:
1. **Today:** online status, completed trips, gross fare, estimated net and payout status.
2. **Trip offers:** clear pickup, destination, estimated time/distance, fare proposal and net breakdown.
3. **Earnings:** daily/weekly statements, filters, receipts and downloadable records where practical.
4. **Payouts:** account status, schedule, references, failures and disputes.
5. **My vehicles:** each vehicle's approval, expiry, inspection and current eligibility.
6. **Documents:** status, expiry reminders, resubmission and review reason.
7. **Safety and support:** emergency guidance, incident reports, case status and contact hours.
8. **Performance:** transparent metrics, context and explanations.
9. **Benefits:** active verified partner offers, terms and eligibility.
10. **Account and appeals:** policy versions accepted, restriction reasons, appeal submission and status.

Use plain language and make critical financial information readable on small screens and low-cost devices.

## 13. Data and technical foundations required

The existing TIMOVO audit found no verified end-to-end driver earnings, commission, payout or cancellation-settlement ledger. Do not assume those capabilities exist.

Design requirements before implementation:
- Append-only financial journal with immutable source events and idempotency.
- Separate driver payable, platform revenue, provider fees, refunds, reversals and payout liabilities.
- Versioned commission/fee policy effective by city, service and date.
- Fare acceptance snapshot and currency/rounding policy.
- Payout instruction and provider reconciliation records.
- Driver-visible statement derived from the ledger, not client-calculated totals.
- Dispute and adjustment case lifecycle with reviewer and audit trail.
- Clear role permissions and protection against driver or support staff altering financial records.
- Privacy-safe analytics and retention schedule.

All critical financial calculations and authorization must run server-side. Frontend display is not enforcement.

## 14. Launch sequence

### Gate 0 — Protect data and restore capability
Recover migration provenance; create and successfully restore-test database and Storage backups; establish isolated staging and synthetic accounts.

### Gate 1 — Make driver eligibility safe
Independent vehicle approval, document expiry, partner/rental authorization, secure uploads, work standards and appeals.

### Gate 2 — Make trips dependable
Idempotent bookings, offer expiry, one active trip per driver, immutable vehicle binding, cancellation/safety exit and reconnect/location freshness.

### Gate 3 — Make driver money correct
Approve fee policy; implement immutable ledger, payment finalization, refunds, payout integration and reconciliation; test duplicate and race conditions.

### Gate 4 — Make driver protection real
Staffed support, incident acknowledgement, mutual conduct process, insurance confirmation and fair appeals.

### Gate 5 — Closed pilot
Select a small city and driver cohort based on real operational readiness. Measure net earnings, passenger prices, fulfilment, safety, support and contribution margin. Do not promise benefits or income that the pilot has not demonstrated.

### Gate 6 — Improve and expand
Only add cities or services when driver supply, passenger demand, safety response, unit economics and legal requirements pass agreed thresholds.

## 15. Success measures

Report by city, vehicle class and service:
- Median and distribution of driver net earnings per online hour.
- Driver net earnings per engaged hour.
- Passenger total cost per kilometre/minute.
- Platform fee as share of completed fare.
- Payout on-time rate and reconciliation exceptions.
- Driver retention and voluntary reactivation.
- Accepted-trip completion and cancellation by cause.
- Time to resolve payout and support disputes.
- Safety incidents and acknowledgement/resolution time.
- Appeal reversal rate and time.
- Vehicle/document compliance.
- Contribution margin after variable operating and support costs.

Set numerical targets only after a baseline. Do not use average earnings alone: show distribution and explain unpaid waiting, vehicle costs and hours.

## 16. Decisions intentionally not made yet

The following require evidence and explicit business approval:
- Commission percentage or fixed fee.
- Passenger service fee, if any.
- Payout provider, schedule and fees.
- Cancellation/waiting compensation amounts.
- Fuel, maintenance, data and insurance partner offers.
- Insurance coverage and premiums.
- Support staffing hours and costs.
- Any driver loyalty or referral reward.
- Whether fleet owners receive a separate product.

No rate or benefit is promised by this document.

## 17. Current project status and release decision

The existing driver onboarding audit identified pending-by-default applications, admin approval and document prerequisites, but also gaps in vehicle-specific approval, document expiry, partner/rental authorization, upload enforcement and conduct/appeal workflows.

The existing fare/earnings audit found that a driver offer becomes the agreed booking fare, but no verified driver earnings ledger, commission ledger, payout ledger, cancellation compensation or refund-case table was identified in that review.

Accordingly:
- No live commission deduction.
- No live driver payout promise.
- No real payment collection.
- No public dispatch.
- No production database or code change as part of this policy document.

The existing NO-GO release gates remain in force. This programme is a target specification, not evidence of implementation.

## 18. Related TIMOVO documents

- `docs/TIMOVO-GLOBAL-PRODUCT-BLUEPRINT-2026-12-08.md`
- `docs/TIMOVO-GLOBAL-COMPETITIVE-STRATEGY-BOLT-INDRIVE-2026-12-08.md`
- `docs/DRIVER-ONBOARDING-AND-OPERATIONAL-READINESS-AUDIT-2026-12-08.md`
- `docs/FARE-EARNINGS-COMMISSION-CANCELLATION-AND-REFUND-AUDIT-2026-12-07.md`
- `docs/PAYMENT-DATABASE-WEBHOOK-AND-CANCELLATION-INTEGRITY-AUDIT-2026-12-08.md`
- `docs/DRIVER-PASSENGER-CONDUCT-ENFORCEMENT-AND-APPEALS-AUDIT-2026-12-08.md`

**Final principle:** TIMOVO should help drivers build sustainable livelihoods without shifting hidden costs or unsafe pressure onto passengers. Fair earnings, safe work and affordable journeys must succeed together.
