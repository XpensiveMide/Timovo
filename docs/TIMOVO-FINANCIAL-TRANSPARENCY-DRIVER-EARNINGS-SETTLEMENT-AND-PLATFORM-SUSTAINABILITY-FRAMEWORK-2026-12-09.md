# TIMOVO Financial Transparency, Driver Earnings, Settlement and Platform Sustainability Framework

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Proposed financial product and operating specification — not implemented or approved for live money movement  
Scope: Passenger fares, driver earnings, platform fees, payment collection, refunds, settlement, payout operations, business accounts and platform unit economics.

## 1. Purpose and financial promises

TIMOVO must be affordable without making drivers absorb hidden costs or allowing the platform to operate at an unsustainable loss.

The financial system must honour these rules:
1. Drivers propose the fare; passengers explicitly accept or decline. TIMOVO must not silently replace this with passenger bidding.
2. The accepted fare and its currency are frozen for the agreed service scope.
3. Every deduction is disclosed before the driver accepts the commercial terms and shown on the final statement.
4. The passenger sees the total payable amount and what it includes before payment.
5. The driver sees gross fare, platform fee, approved adjustments, refunds/chargebacks affecting the trip, and net earnings separately.
6. A successful customer charge is not the same as cleared funds, driver earnings, or a completed payout.
7. A payout is only marked paid after authoritative provider/bank confirmation and reconciliation.
8. No wallet balance, instant payout, guaranteed payout date, commission rate or insurance benefit may be advertised until it exists and has been tested.
9. Financial records are append-only in effect: corrections create reversing/adjustment entries; they do not erase history.
10. The platform must not use driver funds as working capital.

This document extends the existing fare and earnings policy. It does not activate a commission, wallet, payout service or financial product.

## 2. Current implementation and launch blockers

The reviewed development branch supports driver offers and passenger acceptance. The accepted offer is copied into the booking's agreed fare by server-side logic. Paystack checkout uses the stored fare and the webhook independently verifies provider status, reference, currency and exact amount.

The reviewed project did not establish an implemented driver wallet, earnings ledger, commission calculation, payout request, bank-transfer integration, payout batch or automated driver settlement.

The payment reviews found critical issues that must be resolved before live financial operation:
- A successful payment does not reliably prevent another checkout for the same booking.
- Concurrent checkout requests can create competing payment attempts.
- A stale pending attempt may be marked failed without first reconciling with Paystack.
- A webhook may acknowledge an event without confirming the database transition occurred.
- Cancellation after payment does not create a complete refund workflow.
- Late payment success and cancellation can leave booking and payment states inconsistent.
- No complete refund ledger or verified payout/reconciliation process was found.

**Release rule:** do not enable public real-money volume or driver payouts until these defects are fixed, backed up, tested in a safe environment and reconciled against provider records.

## 3. Financial vocabulary and states

Use distinct terms in the interface and database:

- **Quoted fare:** a driver's proposed price, not yet accepted.
- **Agreed fare:** the exact fare accepted by the passenger for a defined scope.
- **Customer payment pending:** payment has been initiated but not verified successful.
- **Customer payment succeeded:** provider verification confirms a successful charge.
- **Funds settled to platform:** the provider settlement record confirms the funds reached the platform's settlement account, net of provider fees and settlement timing.
- **Gross driver earnings:** the driver's contractual share before approved deductions/adjustments.
- **Net driver payable:** amount due to the driver after transparent, contractually authorised entries.
- **Payout queued / processing:** a payout instruction exists but is not yet confirmed paid.
- **Payout succeeded:** provider/bank outcome is verified and reconciled.
- **Refund requested / processing / succeeded / failed:** separate provider-confirmed refund lifecycle.
- **Disputed / reversed / chargeback:** funds or liability are under review; do not silently rewrite the original trip ledger.

Never use “paid” to mean merely “checkout opened,” “transfer requested” or “webhook received.”

## 4. Fare and fee presentation

Before passenger acceptance, show:
- Service type and agreed scope.
- Driver's offered amount and currency.
- Whether tolls, parking, loading, waiting, extra stops or other costs are included or excluded.
- Any separately payable third-party amount and who receives it.
- Offer expiry and conditions for a valid adjustment.
- The final amount the passenger is being asked to accept.

Before a driver is enrolled under a platform fee model, disclose:
- The exact fee method (percentage, fixed amount, subscription or a clearly described combination).
- Whether the fee applies to gross fare, eligible fare components or another defined base.
- How taxes and payment-provider charges are treated.
- Whether a fee is charged on cancelled, refunded or disputed trips.
- How promotions, discounts, tips and adjustments affect the calculation.
- Payout timing, minimum thresholds if any, payout fees and failed-transfer handling.
- The driver agreement, effective date and process for future changes.

No fee may be introduced retrospectively. Material fee changes require advance notice, clear acceptance where legally required and an effective date. Existing accepted bookings keep the terms applicable when accepted.

## 5. Commission model — decision framework, not a selected rate

Do not select a commission percentage by copying Bolt, inDrive or another operator. Their costs, insurance, taxes, market position, driver benefits and operating model may differ.

Evaluate at least three options using actual pilot evidence:

1. **Percentage of completed eligible fare:** scales with trip value but can penalise high-value journeys and requires a precise fee base.
2. **Fixed service fee per completed booking:** easy to explain but may be unfair across very different trip values.
3. **Hybrid fee:** a small fixed component plus a percentage, subject to a disclosed cap/floor if justified.

A subscription model may be evaluated later, but should not be mixed into the initial pilot without evidence that drivers understand and receive value from it.

For each model calculate:
- Driver take-home amount and effective fee percentage.
- Passenger total cost.
- Provider processing costs.
- Support, insurance, safety, fraud, compliance and operational costs.
- Discounts/promotions funded by TIMOVO versus funded by partners.
- Expected contribution per completed trip and per active driver.
- Sensitivity to cancellations, refunds, chargebacks and low utilisation.

**Founder decision still required:** choose the model and rate only after collecting local operating cost evidence, driver feedback, passenger affordability research and legal/tax advice. This document intentionally sets no commission percentage.

## 6. Driver earnings ledger

Create a future immutable, double-entry-compatible ledger rather than treating a mutable profile balance as the source of truth.

Each financial event should contain:
- Unique ledger event ID and stable idempotency key.
- Booking, payment attempt, refund or payout reference where relevant.
- Account/party IDs and currency.
- Debit/credit direction and amount in integer minor units (kobo for NGN).
- Entry type, reason, effective time and recorded time.
- Source system/provider reference.
- Actor (system, driver, passenger, support/admin) and authorisation.
- Related original entry for reversals/adjustments.
- Reconciliation state and audit metadata.

Core event types:
- Customer charge verified.
- Provider settlement received.
- Driver gross earning accrued.
- Platform fee accrued.
- Provider fee allocated under the published agreement.
- Approved tip or bonus, if later supported.
- Refund requested, succeeded or failed.
- Chargeback opened, won or lost.
- Driver adjustment with reason and review.
- Payout requested, processing, succeeded or failed.
- Reversal or correction linked to the original entry.

Do not permit a browser client to write ledger entries or set its own balance. Only trusted server-side functions with narrow permissions should post financial entries. Enforce currency consistency, valid references, idempotency and balanced postings where double-entry accounting is adopted. Keep an auditable event history.

## 7. Settlement waterfall

For each paid and completed booking, the future settlement engine should reconcile the following sequence:

1. Verify the customer payment with the provider.
2. Match the exact provider reference, booking, payer, amount and currency.
3. Confirm provider settlement into the platform's account using settlement reports or authoritative account data.
4. Apply the agreed fare and published fee terms.
5. Record any legitimate provider charges and tax treatment separately; never hide them in an unexplained deduction.
6. Calculate driver gross earnings and net payable.
7. Apply only authorised adjustments supported by evidence and a dispute process.
8. Hold the amount in a clearly labelled payable state until the payout run is approved.
9. Submit payout through an approved provider integration.
10. Verify the final transfer outcome and reconcile it to bank/provider records.
11. Issue a driver statement and update the passenger receipt where relevant.

A failed step must remain visible and retryable. Do not skip directly from customer payment success to driver payout.

## 8. Payout operating policy

Before payout activation, decide and publish:
- Eligible driver status and required verified bank-account ownership.
- Supported banks and account types.
- Payout frequency and cut-off time.
- Minimum payout threshold, if any, and treatment of small balances.
- Transfer fee payer and exact fee disclosure.
- Weekend, public-holiday and provider delay handling.
- Failed, returned, reversed and duplicate transfer handling.
- Driver name/account mismatch procedure.
- Account-change security checks and cooling-off period.
- Dispute, hold and appeal rules.
- Tax documentation and statements.
- Contact channel for payout problems.

Safeguards:
- Require re-authentication or equivalent step-up checks for bank-detail changes.
- Notify drivers of bank-detail changes and payout initiation.
- Apply a cooling-off period or manual review for high-risk account changes.
- Use server-side idempotency so retrying a payout cannot create a second transfer.
- Reconcile every payout instruction against provider status and settlement/bank records.
- Do not allow support staff to alter a payout destination without a logged, approved workflow.
- Never ask a driver to disclose a password, OTP or full card PIN to support.
- Do not promise instant payouts until the provider, bank, fees, liquidity and failure recovery are proven.

## 9. Refunds, cancellations and chargebacks

A trip refund and an insurance claim are separate processes.

For each cancellation:
- Lock and inspect the booking and all related payment attempts in one authoritative transaction.
- Determine whether the booking is unpaid, payment pending, paid, partially refunded, refunded or disputed.
- Preserve the cancellation decision even if the provider is temporarily unavailable.
- If money was collected, create a durable refund decision/request with amount, reason, authoriser, provider reference, idempotency key and status.
- Verify the refund with the provider before marking it succeeded.
- Reconcile partial refunds and prevent total refunded amount exceeding the original charge.
- Explain the expected provider process without inventing a guaranteed arrival time.
- Keep driver earnings and platform fees consistent with the refund decision and the published agreement.

For chargebacks:
- Preserve the original booking, offer, acceptance, payment and communication evidence.
- Record provider deadlines and required documents.
- Give the affected driver a fair notice and opportunity to respond where appropriate.
- Do not automatically declare a driver or passenger fraudulent.
- Make any recovery from driver earnings subject to contract, law, evidence and a fair dispute process.
- Keep chargeback liability separate from ordinary driver earnings.

## 10. Driver statements and passenger receipts

A driver statement should show:
- Booking reference, service type and completion date.
- Original agreed fare.
- Any approved adjustment and reason.
- Gross driver earnings.
- Each platform fee and provider charge allocated to the driver, with the contractual basis.
- Refund/chargeback adjustment if applicable, with status.
- Net payable.
- Payout reference, destination masked, amount, status and confirmed date.
- Opening/closing balance only if a real ledger supports it.

A passenger receipt should show:
- Booking reference and service.
- Agreed fare and currency.
- Separately disclosed charges.
- Payment provider reference in masked/safe form.
- Payment status and refund status.
- Date/time and support route.

Statements must be downloadable or retrievable in-app and must not expose another user's personal or banking information.

## 11. Platform sustainability and unit economics

TIMOVO should grow through positive service quality and disciplined economics, not hidden charges or unrealistic driver promises.

Measure by city, service and cohort:
- Requests received.
- Requests with eligible driver supply.
- Offers received and accepted.
- Completed trips/deliveries.
- Driver active hours and completed jobs.
- Driver gross and net earnings per active hour.
- Passenger total price and repeat usage.
- Cancellation rate by party and reason.
- Provider fees, refunds, chargebacks and fraud losses.
- Support contacts and cost per completed booking.
- Insurance, safety, compliance and operational cost allocation.
- Contribution margin per completed booking.
- Contribution margin after city-level fixed operating costs.

Use the formula:

**Contribution per completed booking**  
= platform revenue actually earned  
− payment/provider costs borne by TIMOVO  
− promotions funded by TIMOVO  
− variable support and operations costs  
− insurance/risk/compliance costs allocated to the booking  
− refunds, chargebacks and fraud losses borne by TIMOVO.

Do not count customer money held for drivers as platform revenue. Do not count a pending payment or unconfirmed transfer as realised cash. Separate gross booking value, platform revenue, driver payable and cash settlement.

Do not launch a city based only on sign-ups. Evaluate verified driver availability, vehicle coverage, service demand, average pickup distance, trip completion, safety readiness and positive or understood contribution economics.

## 12. Affordable pricing without exploiting drivers

- Let drivers see pickup distance, destination, service scope and material job details before offering.
- Give drivers enough information to reject a loss-making or unsafe request.
- Do not use hidden penalties or unpredictable deductions to force acceptance.
- Explain tolls, waiting, loading, extra stops, return trips and cargo handling before the fare is accepted.
- Provide a transparent cancellation policy for both sides.
- Use promotions with a named funding source; do not silently reduce driver earnings to fund passenger discounts.
- Monitor driver net earnings per active hour, not only gross fares.
- Monitor passenger affordability and total trip cost, not only platform commission.
- If a service cannot be delivered safely at an affordable price while paying drivers fairly, do not subsidise it indefinitely without an approved budget.

## 13. Business and corporate accounts

Corporate billing should be a separate controlled account product:
- Verified company identity and authorised account administrators.
- Employee access with least-privilege roles.
- Cost centres, booking references and approved spending limits.
- Clear employee privacy boundaries.
- Written payment terms, credit limits and overdue handling.
- Invoices generated only from reconciled completed services.
- Dispute and adjustment process.
- No credit facility or deferred payment without explicit founder approval, risk controls and legal review.

Do not allow a corporate account to see employees' unrelated personal trips or private location history.

## 14. Tax, accounting and regulatory review

Before live financial operations, obtain Nigerian professional advice on:
- Corporate tax and VAT treatment of platform fees and services.
- Withholding obligations, if applicable to the actual parties and transaction structure.
- Driver tax documentation and reporting responsibilities.
- Payment service provider and payout partner requirements.
- Whether the proposed model creates regulated payment, wallet, escrow, agency or money-transmission obligations.
- Consumer price disclosure, receipts, refund and complaint obligations.
- Accounting treatment of amounts collected on behalf of drivers.
- Record retention, audit trail and financial reporting.
- Cross-border tax and currency treatment before international expansion.

Do not assume that calling a feature a “wallet,” “escrow” or “balance” avoids regulatory obligations. Avoid storing customer funds or offering transferable stored value unless counsel and appropriately authorised providers approve the structure.

## 15. Security, fraud and financial controls

- Keep payment and payout secrets server-side only.
- Separate payment collection, refund approval, payout initiation and reconciliation permissions.
- Require maker-checker approval for manual high-value refunds, payout corrections and bank-detail changes.
- Use least-privilege service roles and narrowly scoped RPCs.
- Never expose provider secret keys or bank account details in client code/logs.
- Redact personal and financial data from logs.
- Use immutable audit records for financial actions.
- Alert on duplicate references, mismatched amounts, unusual refund patterns and payout destination changes.
- Reconcile daily during a live pilot, with exception ownership and documented sign-off.
- Have a documented incident response and provider outage procedure.
- Test duplicate webhook, out-of-order event, timeout, retry, partial refund, chargeback, cancellation/payment race and payout failure scenarios.

## 16. Implementation sequence

### Phase 0 — policy and evidence (no-cost preparation)
- Finalise the fee model only after founder review and driver/passenger research.
- Obtain accounting, tax, legal and payment-provider advice.
- Define accounting events and statement examples.
- Document refund and cancellation rules.
- Build test cases from the current payment audit.
- Do not activate any wallet, commission or payout promise.

### Phase 1 — payment integrity
- Back up the database and preserve existing payment records.
- Implement booking-level atomic checkout idempotency and successful-payment guard.
- Reconcile stale attempts with Paystack before changing their state.
- Make webhook transitions conditional and verify affected row counts.
- Implement durable refund request/provider event records and authoritative refund verification.
- Resolve cancellation/payment race conditions.
- Test in preview/test mode with no real customer charges.

### Phase 2 — driver earnings ledger
- Add append-only ledger schema and server-only posting functions.
- Derive driver earnings from completed, reconciled bookings and approved fee terms.
- Add driver statement view with strict RLS and no direct client writes.
- Add admin reconciliation queue with audit trail and dual approval where appropriate.
- Test all ledger entries and reversals against known examples.

### Phase 3 — controlled payout pilot
- Select an authorised payout provider and verify contractual/legal suitability.
- Implement verified driver bank details, payout idempotency and status reconciliation.
- Run internal low-value test transfers only with explicit founder approval.
- Start with a small, reviewed driver cohort and published payout terms.
- Reconcile each transfer manually before increasing volume.

### Phase 4 — city/service expansion
- Expand only when city-level demand, driver earnings, customer affordability, support, insurance and operational economics are evidenced.
- Re-evaluate fee structure and costs using real pilot data.
- Do not copy one city's fee assumptions into all states or countries.

## 17. Financial release checklist

- [ ] Fee model, rate and fee base approved and disclosed.
- [ ] Driver agreement and passenger price disclosure legally reviewed.
- [ ] Booking-level payment idempotency and duplicate-charge prevention tested.
- [ ] Provider settlement reconciliation implemented.
- [ ] Cancellation and refund state machine implemented and tested.
- [ ] Immutable financial ledger and reversals tested.
- [ ] Driver statements and passenger receipts reconcile to provider records.
- [ ] Payout provider and legal structure approved.
- [ ] Driver bank ownership and change controls tested.
- [ ] Payout idempotency, failure, return and reversal handling tested.
- [ ] Maker-checker controls and audit logs active.
- [ ] Tax/accounting and data retention advice obtained.
- [ ] Pilot unit economics and driver net earnings reviewed.
- [ ] Existing accounts, bookings, payment attempts and financial evidence preserved.

## 18. Current state and change boundary

The reviewed application currently supports driver fare offers and passenger acceptance and has a Paystack checkout/webhook path. The reviews did not verify an implemented driver wallet, earnings ledger, commission calculation, bank payout or automatic settlement system. Payment cancellation/refund and checkout concurrency issues remain launch blockers.

This specification is documentation only. No commission rate was selected, no driver agreement accepted, no payment provider or bank transfer initiated, no fee or premium charged, and no code, schema, account, booking, payment record, production configuration or deployment was changed.
