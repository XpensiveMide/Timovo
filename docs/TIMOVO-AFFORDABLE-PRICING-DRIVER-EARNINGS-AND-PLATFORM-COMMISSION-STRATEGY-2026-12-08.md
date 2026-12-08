# TIMOVO Affordable Pricing, Driver Earnings and Platform Commission Strategy

**Date:** 8 December 2026  
**Status:** Strategy proposal based on read-only repository and database inspection  
**Scope:** Nigeria-first pricing architecture, with a country-by-country path to global expansion  
**Change boundary:** Documentation only. No application code, database schema, user records, payment settings, production configuration or deployment has been changed.

## 1. Executive direction

TIMOVO must make three outcomes work together:

1. Passengers can understand and afford the total price before choosing a driver.
2. Drivers can calculate whether a trip is worth accepting and see their true net earnings.
3. TIMOVO earns enough disclosed revenue to fund safety, support, reliable technology, payment operations and responsible growth.

The platform must not achieve low passenger prices by pushing drivers into uneconomic work, hiding deductions, or underfunding safety and support. Nor should it maximize commission at the expense of repeat usage and driver retention.

**Recommended product position:** retain the driver-proposed-fare marketplace. Drivers submit a fare; passengers compare eligible offers and choose. TIMOVO may provide neutral route and cost context, but should not silently replace the driver's price or pressure either party into an uneconomic agreement.

No commission percentage, passenger fee, guaranteed income or launch price is approved by this document. Those decisions require real city-level cost and demand data, legal review and explicit business approval.

## 2. What the current system actually does

The read-only inspection of the development branch and Supabase schema confirms:

- The passenger creates a pending booking request. The current product is not automatic dispatch.
- The booking carries a service type, pickup, destination, city, vehicle type, currency and status.
- A passenger-entered customer offer exists as a database field, but the inspected booking validation clears it; the current intended model is driver-proposed fares.
- Drivers submit offers through `driver_offers.offered_fare`.
- The offer-validation trigger rejects a fare below ₦100 and checks the authenticated driver, approval, availability, operating area and active city.
- The passenger accepts one offer. The acceptance RPC locks the booking, driver and offer, assigns the selected driver and snapshots the selected offer into `bookings.agreed_fare`, then rejects competing offers.
- The acceptance RPC returns NGN as the currency.
- The frontend tells passengers that the driver will set the fare and shows a naira-formatted fare notification.
- The inspected booking schema has `customer_offer`, `agreed_fare` and `currency`, but no verified booking-level commission amount, platform fee, driver payable, payment fee allocation, payout status or immutable financial ledger.
- `trip_payment_attempts` contains payment attempt amount, currency, status, provider references, idempotency key, refunded amount and timestamps. It is not a complete trip settlement ledger.

The ₦100 minimum is an existing validation rule, **not** proof that ₦100 is economically viable or a recommended public minimum for every service, city or vehicle.

## 3. Pricing principles

### 3.1 Passenger clarity

Before acceptance, the passenger should be able to see:

- Each driver's proposed fare.
- Vehicle/service class and verified vehicle identity.
- Any separately charged platform or booking fee, if one is ever approved.
- Whether tolls, parking, waiting or other pass-through charges are included or excluded.
- The currency and total amount payable.
- The payment method and any method-specific charge.
- The cancellation and no-show rules relevant to that booking.

The total payable must not be revealed only at the final payment screen. A fee that is unavoidable should be included in the displayed total.

### 3.2 Driver choice and dignity

Before a driver submits an offer, show the information available to estimate trip economics:

- Pickup and destination.
- Estimated route distance and time, clearly marked as estimates.
- Vehicle/service category.
- Any known toll or access cost.
- Driver's proposed fare input.
- A transparent estimate of platform deductions under the current applicable policy, if any.

Do not force a driver to accept a suggested price. Do not penalize drivers merely for declining an uneconomic trip. Avoid a system where a low headline passenger price is achieved by hiding the driver's unpaid pickup distance, waiting time or return journey.

### 3.3 No surprise deductions

- No retroactive commission change on an accepted booking.
- No hidden cash collection fee, withdrawal charge or compulsory subscription.
- No double charging the driver and passenger for the same platform service without a clear, approved rationale.
- No commission on cancelled trips by default. Any exceptional cancellation charge must be separately disclosed, lawful, evidence-based and approved.
- Every fee must have a policy version, effective date, city, service and payer.
- Every receipt must reconcile to the agreed fare and disclosed adjustments.

## 4. Fare formation: driver-proposed model with useful guidance

TIMOVO should retain the current marketplace sequence:

1. Passenger submits a ride or delivery request.
2. Eligible drivers review the request.
3. Drivers submit their own fare offers.
4. Passenger compares offers and chooses one.
5. The accepted offer becomes the agreed fare for that booking.
6. The agreed fare cannot be silently changed. A material change requires a separately agreed, recorded process.

A future fare guidance tool may show a non-binding estimated range based on locally validated inputs:

`Indicative cost = pickup cost + distance cost + time cost + vehicle/service adjustment + disclosed pass-through costs`

The guidance range must not be represented as a guaranteed fare, a driver wage or a regulated tariff. It must be calibrated per city and service category using actual route, fuel/energy, traffic, vehicle and demand data.

### Fare safeguards

- Establish a documented minimum and maximum offer boundary only after market, safety and legal review.
- Enforce numeric precision and currency rules consistently in the database, user interface, receipts and provider integration.
- Reject negative, zero, malformed, excessive or out-of-range values server-side.
- Make rounding behaviour explicit. For NGN, decide whether fares are whole-naira amounts or support fractional values; do not let different screens round differently.
- Preserve the original offer, accepted amount and any authorised adjustment as separate auditable facts.
- Set booking and offer expiry rules so old prices are not accepted after conditions materially change. Expiry must be visible and tested before implementation.

## 5. Driver economics: calculate net, not just gross

A trip's gross fare is not the driver's take-home earnings.

Use the following model for each completed trip:

`Driver trip net = gross fare - platform commission - driver-paid payment fee - vehicle owner/rental share - trip operating costs - other disclosed lawful deductions`

Trip operating costs should include, where relevant:

- Fuel or charging energy.
- Maintenance and repairs.
- Tyres and wear.
- Insurance and required permits.
- Cleaning.
- Data and connectivity.
- Vehicle rental, finance or owner share.
- Unpaid travel to pickup and repositioning after drop-off.

A driver who owns a vehicle and a driver using a partner/rental vehicle have different economics. TIMOVO must not assume the driver owns the vehicle or that all fare proceeds belong to the driver.

### Required earnings measures

Track and report distributions, not only averages:

- Gross fare per completed trip.
- Driver net per completed trip.
- Driver net per engaged hour (time on a trip and its pickup).
- Driver net per online hour (includes waiting for work).
- Net per kilometre, including pickup distance where available.
- Unpaid pickup distance and waiting time.
- Driver cancellation and passenger cancellation rates, interpreted with context.
- Earnings by city, service class, vehicle arrangement and time band.

Do not advertise a guaranteed daily or monthly income unless a funded, legally reviewed employment or guarantee arrangement truly exists.

## 6. Platform commission: decision framework, not an invented rate

The right commission is an empirical decision. Do not copy a competitor's rate or publish a universal percentage because it sounds attractive.

Test at least these models in a spreadsheet and controlled research:

| Model | How it works | Main benefit | Main risk |
|---|---|---|---|
| Low percentage commission | A disclosed share of completed fare | Scales with trip value | Can burden higher fares and still produce little revenue on short trips |
| Fixed capped fee | A disclosed fixed amount, with a cap | Predictable per trip | Can make very short trips uneconomic |
| Percentage with per-trip cap | Percentage applies up to a published maximum | Balances value and fairness | More complex to explain and calculate |
| Introductory pilot fee | Temporary low or zero fee with fixed end date and budget | Helps seed local supply | Must be funded; creates a difficult transition if poorly communicated |
| Passenger-paid service fee | Separately disclosed passenger charge | Can reduce driver deduction | May reduce affordability and conversion; avoid double charging |

**Recommended evaluation approach:** model a low percentage with a per-trip cap against a fixed capped fee and a time-limited pilot. Do not choose a winner until actual local operating costs and driver research are available.

### Fee policy requirements

Every accepted trip must preserve:
- Fee payer.
- Fee type and amount.
- Rate or fixed-fee rule.
- Policy version and effective date.
- Currency.
- Calculation base.
- Payment processor fee and who bears it.
- Driver payable and platform gross revenue.

A commission must not be deducted in the frontend alone. It must be computed and recorded by trusted server-side financial logic, with an immutable ledger entry and idempotent settlement.

## 7. Platform sustainability and contribution margin

TIMOVO's revenue is not the same as profit.

`Platform contribution = platform fee revenue - payment processing costs - refunds/chargebacks borne by platform - variable support costs - safety operations - incentives - other variable trip costs`

The business model must eventually fund:

- Customer and driver support with real acknowledgement and escalation.
- Safety operations and incident response.
- Payment provider charges, fraud monitoring and reconciliation.
- Insurance or other legally required protection where applicable.
- Hosting, maps, communications and security.
- Driver verification and periodic re-checks.
- Local operations, dispute handling and tax compliance.

Do not use a commission that looks small but cannot support safe operations. Do not use high fees to subsidize uncontrolled acquisition spending. City-level contribution should be measured separately; one city's economics must not be disguised by another city's performance.

## 8. City-by-city research and pilot economics

Start with one operationally ready city, not a nationwide pricing assumption. The initial city shortlist includes Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City, but an active city record alone does not prove enough verified drivers, customer support, safety readiness or trip density.

Before setting pilot prices, collect:

### Driver research
- Vehicle ownership, rental or partner arrangement.
- Vehicle type, fuel/energy type and realistic consumption.
- Fuel/energy prices and typical route conditions.
- Maintenance, tyre and insurance costs.
- Average pickup distance and unpaid waiting.
- Driver preferred payout method and fee sensitivity.
- Driver net earnings expectations, separately for online and engaged hours.

### Passenger research
- Current transport alternatives and observed fares by route/time.
- Acceptable price range and willingness to wait for offers.
- Price sensitivity by service class.
- Payment method preferences.
- Reasons for cancelling or rejecting offers.

### Operational research
- Verified driver count actually available by shift.
- Booking request-to-offer conversion.
- Time to first offer and time to accepted offer.
- Completed trips per active driver hour.
- Support and safety cost per completed trip.
- Payment provider fee schedule and settlement timing.

Do not assume current market prices from memory. Collect dated, route-specific evidence and record sample size and source.

## 9. Scenario modelling template

Use real local inputs in this model. The figures below are variables, not claims or recommended prices.

Let:
- `F` = agreed passenger fare.
- `c` = approved commission rate as a decimal.
- `Cmax` = approved maximum commission per trip, if capped.
- `P` = payment processing cost.
- `D` = vehicle owner/rental share paid by driver.
- `O` = driver's operating costs attributable to the trip.
- `S` = variable platform support/safety/operations cost.
- `I` = funded incentive cost allocated to the trip.

For percentage commission with a cap:

`Commission = min(F × c, Cmax)`

If no cap is approved, omit the cap only after business approval.

`Driver payable before personal vehicle costs = F - Commission - driver-paid P - D`

`Driver trip net = F - Commission - driver-paid P - D - O`

`Platform contribution = Commission + any approved passenger fee - platform-paid P - S - I`

If the passenger pays processing separately, it must be disclosed in the total before acceptance and the formula adjusted to prevent double counting.

### Illustrative sensitivity exercise

Build a worksheet with low, middle and high values for:
- Trip fare.
- Trip distance and duration.
- Pickup distance/time.
- Driver vehicle cost per kilometre and per hour.
- Payment fee.
- Commission rate or fixed fee.
- Support and safety variable cost.

Show passenger total, driver gross, each deduction, driver net, platform revenue and platform contribution side by side. Mark every assumption as illustrative until supported by measured data. Test short urban trips, longer trips, high-traffic journeys, low-demand periods and different vehicle arrangements.

## 10. Peak pricing and emergency protections

If demand-based pricing is introduced later:

- Explain the reason for a price change before passenger acceptance.
- Keep driver offers voluntary and transparent.
- Set policy limits only after local research and legal review.
- Monitor unusual spikes and outlier offers.
- Provide a clear passenger choice to wait, compare offers or cancel under the disclosed policy.
- Do not exploit emergencies, disasters, severe weather, public safety incidents or people seeking urgent medical assistance.
- Provide a documented manual override and audit trail for exceptional events.
- Do not label a price "surge" unless the calculation and policy genuinely support that description.

TIMOVO should prefer availability transparency and honest wait estimates over opaque price multipliers.

## 11. Cancellation, waiting, tolls and adjustments

These are frequent sources of distrust and disputes. Policies must be clear before booking:

- Passenger cancellation before a driver accepts.
- Passenger cancellation after acceptance but before pickup.
- Driver cancellation and safety-related exit.
- Passenger no-show after a reasonable, clearly communicated arrival/waiting process.
- Driver no-show.
- Waiting time and any grace period.
- Tolls, parking and access charges.
- Route changes requested by passenger.
- Vehicle breakdown, safety event or service interruption.
- Partial trip, interrupted trip and disputed completion.

Default principles:
- No cancellation charge without clear prior disclosure and evidence that its conditions were met.
- No charge for a driver safety exit merely to discourage reporting danger.
- No automatic penalty based only on a one-sided allegation.
- Any charge or adjustment must be separately itemised, linked to the booking and reviewable.
- A refund promise is not a completed refund; confirm it through the provider and ledger.

## 12. Delivery pricing is a separate product

Do not reuse passenger ride pricing without adapting for cargo and delivery risk.

Delivery pricing may need to account for:
- Pickup and drop-off distance.
- Package size, weight and handling needs.
- Vehicle class and cargo capacity.
- Waiting/loading/unloading time.
- Fragile, valuable or special-handling requirements.
- Return journey or failed-delivery process.
- Multi-stop routes.
- Proof of pickup and delivery.
- Insurance, declared value and liability terms.

TIMOVO Express, Logistics and Business services should have their own disclosed pricing rules. A passenger fare commission model must not silently be applied to commercial logistics contracts.

## 13. Payments and settlement: current NO-GO boundary

The current payment architecture is not ready for live fare collection or driver payouts.

Prior read-only payment integrity work identified material gaps:
- Payment attempts are not a complete immutable financial ledger.
- Checkout idempotency and retry behaviour need strengthening.
- Payment success is not atomically reconciled with booking lifecycle and cancellation.
- Webhook processing needs durable event capture, replay protection and reconciliation.
- Refunds, reversals, disputes and payout liabilities need a complete workflow.
- Cancellation paths do not yet coordinate all payment states.
- A provider-confirmed payment must not silently settle a cancelled or otherwise ineligible booking.

Required before live payments:
1. A durable, immutable financial ledger with balanced entries and correction entries rather than edits.
2. Idempotent checkout that returns the same logical attempt for safe retries.
3. Durable webhook inbox, signature/provider verification, event deduplication and replay handling.
4. Atomic, state-aware payment finalization that checks the booking and amount/currency.
5. Explicit refund, partial refund, reversal, chargeback and dispute workflows.
6. Reconciliation against provider statements and unresolved exception queues.
7. Driver payable calculation and payout ledger.
8. Payout provider confirmation, retry rules and returned/failed payout handling.
9. Independent tests for duplicate requests, duplicate webhooks, delayed webhooks, cancellation/payment races and partial failures.
10. Finance operations, customer support and driver dispute procedures.

**Until all gates pass, do not enable live payments, commission deductions, cashless settlement claims or driver payout promises.** Keep the current booking/fare-offer workflow separate from payment activation.

## 14. Financial UX requirements

### Passenger receipt
Show:
- Accepted driver offer and agreed fare.
- Currency.
- Any approved additional fee or pass-through cost.
- Payment method and status.
- Adjustments, refund status and support route.
- Booking reference and receipt timestamp.

### Driver trip statement
Show:
- Agreed gross fare.
- Platform fee and policy version.
- Payment processing charge and payer.
- Owner/rental share where applicable.
- Other authorised adjustments.
- Driver payable.
- Actual payout amount, status, date and reference.
- A way to dispute an item.

### Driver earnings dashboard
Separate:
- Gross fares.
- Estimated net earnings.
- Confirmed payable balance.
- Paid-out amount.
- Pending, failed or reversed payouts.

Never label gross fare as take-home earnings. Never show a payout as complete before provider confirmation and ledger reconciliation.

## 15. Global expansion and currency design

NGN is the current inspected currency in the acceptance flow. Do not hard-code Nigerian assumptions into the permanent global architecture.

Before each new country:
- Select supported local currency and minor-unit/rounding rules.
- Configure country-specific fare display and settlement.
- Review local transport, platform, worker classification, tax, consumer protection and payment rules.
- Review data residency and payment-provider availability where relevant.
- Define country and city fee policy with effective dates.
- Keep currency conversion separate from the agreed fare. Do not silently convert or reprice an accepted booking.
- Ensure statements preserve the original transaction currency and any separately disclosed conversion.

Do not launch a country merely because its currency can be displayed.

## 16. Fairness, abuse and anti-manipulation controls

Monitor and investigate:
- Repeated extreme underbidding that may indicate coercion or unsustainable pricing.
- Collusion, fake offers or coordinated offer manipulation.
- Fare changes after passenger acceptance.
- Drivers being pressured to pay undisclosed fees.
- Passenger harassment or threats over fare negotiation.
- Discriminatory pricing or refusal patterns.
- False toll, waiting or cancellation charges.
- Platform promotions that shift costs to drivers without informed agreement.

Use evidence, clear rules, human review and appeals. Do not automatically suspend a driver or passenger solely because of one disputed fare report.

## 17. Rollout gates

### Gate 0 — Research and baseline
- Collect dated local fares and driver cost data.
- Interview drivers using owned, rented and partner vehicles.
- Measure passenger willingness to pay.
- Calculate city-level variable operating costs.
- No new commission or fee announced.

### Gate 1 — Pricing policy approval
- Select the fee model using scenario results.
- Approve fee payer, rate, cap, city/service scope and effective date.
- Review legal and tax treatment.
- Publish plain-language passenger and driver explanations.
- No production deduction until financial architecture is ready.

### Gate 2 — Financial foundation
- Complete ledger, idempotency, webhook, refund, reconciliation and payout controls.
- Complete independent concurrency and failure testing.
- Reconcile test transactions end to end.
- Obtain operational sign-off.

### Gate 3 — Controlled city pilot
- Select one city with verified driver supply, support coverage and safety readiness.
- Start with a small cohort and transparent, time-bounded fee policy.
- Monitor driver net earnings, passenger affordability, fulfilment, complaints and platform contribution.
- Pause if driver net economics, safety or support deteriorate.

### Gate 4 — Expand only on evidence
- Publish pilot results and limitations.
- Correct problems before expanding.
- Revalidate pricing for every city, service and vehicle category.
- Do not assume a successful pilot automatically transfers to another market.

## 18. Success metrics and guardrails

Measure weekly and by city/service:

**Passenger**
- Median and distribution of total fare.
- Fare per kilometre and minute, with route context.
- Offer acceptance rate.
- Booking completion rate.
- Cancellation and price-related complaint rates.

**Driver**
- Median and distribution of net earnings per online hour.
- Net earnings per engaged hour.
- Pickup distance and unpaid waiting.
- Driver retention and voluntary online hours.
- Fee disputes and payout reliability.

**Platform**
- Contribution margin per completed trip.
- Variable support and safety cost per trip.
- Payment failure, refund and reconciliation exception rates.
- Cost of incentives and customer acquisition.
- Complaint resolution time.

Targets must be set only after baseline measurement. Publish distributions and sample sizes, not a single attractive average.

## 19. Decisions requiring the founder's approval

These remain open and must not be silently decided by implementation:

1. Which city is the first pricing pilot, subject to operational readiness?
2. Whether commission is percentage-based, fixed/capped or a temporary pilot fee.
3. Who pays payment processing charges for cash and electronic payments.
4. Whether a passenger service fee is ever justified.
5. Whether any promotional subsidy has a defined budget and end date.
6. The local fare guidance range, minimum and maximum offer boundaries.
7. Waiting, no-show, cancellation and toll policy.
8. The country-specific tax and regulatory model.

## 20. Final recommendation

TIMOVO should compete through **fair total prices, driver choice, transparent net earnings and dependable service**, not a race to the lowest headline fare or an arbitrary commission rate.

Keep the driver-proposed-fare model. Add neutral, evidence-based fare guidance only after collecting real local inputs. Test commission structures on paper before selecting one. Build the complete financial ledger and payment controls before collecting money or paying drivers. Pilot in one operationally ready city, publish honest results, and expand only when passengers, drivers and TIMOVO can all sustain the economics.

**Current status:** strategy documented; actual commission, passenger fee, pricing ranges and payment activation remain unapproved. No code or live database changes are part of this work.
