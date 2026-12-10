# TIMOVO Fleet Commercial Agreements, Vehicle Rental, Revenue Allocation and Settlement Rules

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Founder policy and product contract — not approved for live financial use  
**Related policy:** `TIMOVO-DRIVER-EARNINGS-COMMISSION-FARE-AND-PAYOUT-POLICY-2026-12-09.md`

## 1. Purpose

Define the commercial relationships TIMOVO may support between:
- TIMOVO and the driver;
- TIMOVO and a vehicle owner/fleet provider;
- a vehicle owner and an operating driver;
- a passenger and TIMOVO/transport provider.

The platform must show who supplies the vehicle, who performs the trip, who receives the passenger fare, what fees apply, and who is responsible for maintenance, insurance, damage, fines and downtime.

This document does not set a commission percentage, rental price, revenue share, payout schedule or legal relationship. Those remain explicit decisions requiring local market research, accounting and legal review.

## 2. Four distinct commercial models

### Model A — Driver owns and operates the vehicle
- Driver is the vehicle owner/operator.
- Driver submits vehicle evidence and separately completes TIMOVO driver verification.
- Driver proposes the fare under TIMOVO's offer model.
- Any TIMOVO platform fee is shown before the driver commits and before the passenger accepts.
- No fleet-owner rental or revenue-share deduction applies unless the driver separately opts into a disclosed service.

### Model B — Fleet owner supplies vehicle; driver operates it under a rental agreement
- Fleet owner controls the asset and grants time-bounded vehicle access.
- Driver accepts the specific vehicle, service scope, rental terms and responsibilities before access becomes active.
- Owner-driver agreement states rental amount, payment frequency, deposit (if any), maintenance responsibilities, insurance, fuel/charging, damage, fines, breakdowns, downtime, early termination and dispute process.
- TIMOVO's platform commission is a separate line item from the owner-driver rental payment.
- Do not silently deduct rental from passenger fares unless a lawful, explicit, tested collection and settlement mandate exists.

### Model C — Fleet owner employs or engages its own driver
- Fleet owner is responsible for the employment/contractor arrangement and related statutory obligations, subject to applicable law.
- TIMOVO verifies the driver independently and records vehicle-specific authorization.
- Owner controls employment or shift compensation; TIMOVO does not invent wages or guarantee work.
- TIMOVO's platform fee remains separately disclosed.
- Fleet owner cannot use the dashboard to alter trip fares or override passenger consent.

### Model D — Fleet owner operates a managed transport service
- Fleet account supplies multiple vehicles and drivers.
- Each asset has its own approved service eligibility and driver access.
- Owner may manage dispatch participation and fleet availability, but TIMOVO's booking, fare acceptance, passenger identity and safety controls remain authoritative.
- Any business/corporate contract must define whether TIMOVO, fleet provider or another party contracts with and invoices the customer.

A vehicle can move between models only through a recorded, reviewed agreement change. Do not infer the model from a profile label.

## 3. Required agreement record

Before a vehicle is used under a third-party owner arrangement, create a versioned agreement record containing:
- agreement ID and version;
- fleet account, vehicle asset and owner/provider;
- driver identity;
- commercial model;
- start and end dates;
- service and geographic scope;
- rental or compensation amount, currency and frequency where applicable;
- deposit, permitted deductions and refund rules, if any;
- who pays fuel/charging, routine maintenance, repairs, insurance and statutory fees;
- breakdown, accident, damage, theft and downtime responsibilities;
- vehicle substitution and passenger re-confirmation rules;
- termination, notice and return-of-vehicle process;
- dispute/complaint process and response contacts;
- signatures/explicit acceptance by the required parties;
- effective timestamp and immutable acceptance evidence.

No blank or undisclosed financial term may be treated as agreed. If the parties have no rental agreement, the system must not invent a rental charge.

## 4. Driver fare and fleet-owner share are not the same thing

TIMOVO's existing policy direction is that the driver proposes the fare and the passenger accepts or declines it. This must remain intact.

The product must distinguish:
1. passenger's accepted trip fare;
2. TIMOVO platform commission/fee;
3. payment-provider charge, if any and lawfully disclosed;
4. driver contractual entitlement;
5. fleet-owner rental or other contractual amount;
6. tax/statutory obligations;
7. refunds, reversals, disputes and adjustments.

Do not call all of these “commission”. Do not subtract a fleet owner's share from the driver amount without a signed agreement and an explicit calculation rule. Do not apply two platform commissions to the same fare because both a driver and owner are linked to the trip.

## 5. Revenue allocation sequence

The exact commercial allocation remains to be approved. The future ledger must support a transparent sequence such as:

1. Freeze the passenger-accepted fare and currency on the booking.
2. Record payment attempt and independently verify provider result.
3. Record trip completion/cancellation and any approved adjustment.
4. Reconcile gross passenger payment, refund, chargeback or reversal.
5. Apply the TIMOVO fee using the effective policy version for that booking.
6. Calculate driver entitlement under the applicable driver agreement.
7. Calculate owner rental/contractual receivable separately under the owner-driver agreement.
8. Reconcile who owes whom and whether amounts are collected directly, offset under mandate or invoiced separately.
9. Post linked immutable ledger entries.
10. Mark balances payable only after the defined settlement and hold rules are satisfied.
11. Reconcile provider payout reference and bank/provider outcome before showing “paid”.

The platform must never create money by summing an accepted fare that was not paid or settled. Nor may it pay the same trip entitlement twice.

## 6. Rental collection models

Three possible collection patterns require separate evaluation:

- **Direct owner-driver payment:** driver pays owner outside TIMOVO under their agreement. TIMOVO records the agreement and may show a reminder/status, but does not claim to collect or guarantee payment.
- **TIMOVO facilitated collection:** TIMOVO collects an agreed rental amount on behalf of the owner only after legal, payment-provider, ledger, refund and reconciliation design. This creates additional custody/agency obligations and must not be assumed.
- **Trip-based settlement offset:** rental is calculated from completed trips and deducted from driver proceeds only under an explicit mandate, transparent statement, dispute mechanism and tested ledger. Do not implement as an informal percentage or hidden deduction.

The first model may be simplest for an early pilot, but it still requires legal review and clear evidence of agreement. No model is selected by this document.

## 7. Fare, commission and rental disclosure

Before a driver accepts vehicle access, show:
- vehicle owner/provider identity appropriate to the agreement;
- exact rental/compensation terms;
- payment due dates and payment channel;
- deposit and refund terms, if any;
- maintenance and operating-cost responsibilities;
- damage, accident, insurance and downtime responsibilities;
- platform commission policy separately, with current rate or “not yet configured”;
- example calculation clearly labelled illustrative if the final rules are not live.

Before a passenger accepts a driver offer, show:
- total fare and currency;
- who provides the transport service where legally required;
- any passenger-paid platform fee or statutory charge;
- included and excluded service items;
- total amount due;
- no hidden owner rental charge.

A private owner-driver rental amount should not be exposed to the passenger unless it is genuinely a passenger charge and has been legally and contractually approved.

## 8. Vehicle owner responsibilities

Subject to the applicable contract and law, owner responsibilities may include:
- accurate vehicle ownership/authority evidence;
- maintaining registration, insurance and inspection status;
- keeping vehicle safe and roadworthy;
- timely maintenance and defect repair;
- notifying TIMOVO of damage, theft, sale, lease expiry or material identity change;
- not lending access to an unapproved driver;
- not interfering with an active passenger trip;
- disclosing material restrictions on vehicle use.

TIMOVO must define a defect reporting route and immediately block a vehicle from new dispatch where credible safety evidence requires it. A fleet owner cannot self-clear a TIMOVO safety suspension.

## 9. Driver responsibilities

Subject to applicable law and agreement, driver responsibilities may include:
- maintaining valid driver identity, licence and required compliance;
- using only the exact approved vehicle and authorized service categories;
- inspecting the vehicle before operating and reporting defects;
- protecting passenger property and privacy;
- following passenger vehicle-confirmation rules;
- not substituting vehicles without approval and passenger re-confirmation;
- returning the vehicle and keys according to agreement;
- reporting accident, damage, theft, fine or incident promptly;
- not sharing account credentials or allowing another person to operate under their account.

A driver must have a fair way to report unsafe vehicles, coercive terms, inaccurate deductions or owner misconduct without retaliation.

## 10. Damage, insurance and downtime

Before launch, each agreement must specify:
- insurance type, policy validity and who is covered to drive;
- accident notification and claims process;
- emergency/roadside assistance responsibilities;
- evidence collection and privacy safeguards;
- repair authorization and approved workshops if applicable;
- excess/deductible allocation, only where lawful and agreed;
- fair assessment of negligence and fault;
- no automatic wage/fare deduction without documented basis and dispute route;
- treatment of vehicle downtime, rental pause and replacement vehicle;
- how an incident affects vehicle and driver eligibility.

TIMOVO must not promise insurance coverage or claim handling until a real insurer/administrator arrangement and claims workflow exist.

## 11. Cancellations, refunds and financial disputes

A trip cancellation, failed payment, successful charge, refund, chargeback and driver payout are separate events. Owner rental liability must not be inferred from a trip fare alone.

Required rules:
- passenger refund eligibility and timing are clearly published;
- driver compensation for passenger/driver/platform cancellation is explicit;
- owner rental treatment during cancellation or downtime is in the owner-driver agreement;
- chargebacks and payment reversals are linked to the source transaction;
- disputes have a case ID, evidence, assigned reviewer and appeal path;
- no unilateral unexplained deduction from driver or owner balance;
- no negative balance recovery without legal basis and explicit agreement.

The prior payment review found no complete refund or payout ledger in the reviewed app. Therefore this commercial design must not be treated as a live money-handling capability.

## 12. Fairness and anti-exploitation rules

- Show all recurring rental costs before driver acceptance.
- No hidden deposits, arbitrary penalties or unilateral fee changes.
- No withholding a driver's earned funds to force unrelated rental payment unless a lawful, explicit and separately reviewed agreement permits it.
- No owner or manager may confiscate driver account credentials.
- No forced vehicle use after a driver reports a credible safety defect.
- No discriminatory allocation of work based on protected characteristics.
- Provide clear complaints and appeal channels for both owners and drivers.
- Maintain a transparent record of every fee, deduction, adjustment and agreement change.
- Give reasonable notice before prospective commercial policy changes; never retroactively alter accepted trips or signed agreement terms.

## 13. Financial data and ledger requirements

The fleet dashboard must not display “owner earnings” until a reconciled ledger can distinguish:
- gross passenger fares;
- verified customer payments;
- TIMOVO platform revenue;
- driver payable;
- owner rental receivable/payable;
- provider fees;
- taxes;
- refunds and chargebacks;
- reserves/holds;
- actual settled payouts.

Every entry needs currency, source booking/agreement, policy version, idempotency key, timestamp and reversal linkage. Financial corrections are new entries; never silently overwrite history.

The driver-facing statement and owner-facing statement may show different authorized views of the same reconciled ledger. Neither may expose the other party's private bank information or unrelated commercial agreements.

## 14. Decisions required before implementation

The founder and qualified local advisers must decide:
1. Which commercial models TIMOVO will support in the first pilot.
2. Whether TIMOVO charges the driver, passenger, fleet owner or a disclosed combination.
3. Exact platform fee, calculation base and effective date.
4. Whether owner-driver rental is paid directly or facilitated by TIMOVO.
5. Whether any deposit is allowed and how it is held/refunded.
6. Who bears payment-provider fees and statutory taxes.
7. Payout provider, schedule, minimums, charges and failure handling.
8. Cancellation/refund and driver compensation rules.
9. Insurance, accident, maintenance and downtime allocation.
10. Dispute resolution, retention and legal contracting structure.

Do not ask users to approve a vague “commission percentage” without presenting its full calculation and economic effect.

## 15. Acceptance tests

1. Driver-owned vehicle incurs no invented owner rental.
2. Fleet vehicle cannot be used without a current accepted owner-driver agreement where required.
3. Manager cannot change signed commercial terms without owner authority and new consent.
4. Driver sees rental, deposit and responsibilities before acceptance.
5. Passenger sees the accepted trip fare and no hidden fleet rental deduction.
6. TIMOVO commission is separate from owner rental.
7. No double platform fee is applied because owner and driver are both linked.
8. Accepted fare and signed agreement versions cannot be retroactively rewritten.
9. Direct owner-driver payment is not falsely labelled as collected by TIMOVO.
10. Facilitated collection cannot proceed without ledger/provider reconciliation and legal approval.
11. Failed payment, refund, chargeback and payout failure reconcile correctly.
12. No driver or owner sees another party's private bank details.
13. Safety defect blocks new dispatch and cannot be self-cleared by owner.
14. Active trip is not abruptly terminated by rental dispute or access revocation.
15. Dispute and appeal history remains auditable.
16. Existing driver fare-offer and passenger acceptance behavior remains intact.

## 16. Current status and explicit non-actions

**NO-GO for live commissions, rental deductions, deposits, owner payouts or earnings claims.**

The related driver commission policy is itself a proposal and leaves the live rate undecided. The reviewed payment implementation does not yet establish a complete reconciled driver/owner ledger, refund workflow or payout service. A full database/Auth/Storage backup and successful restore have not been demonstrated.

This document is a policy contract only. No commission rate was selected; no rental price, deposit, payout schedule or revenue share was invented. No SQL, payment, ledger, frontend, notification, storage or deployment change was made. Existing accounts, bookings and payment paths remain untouched.
