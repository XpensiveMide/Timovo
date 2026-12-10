# TIMOVO Driver Earnings, Commission, Fare and Payout Policy
Date: 2026-12-09
Status: Founder policy proposal — not yet implemented or approved for live financial use
Applies to: Driver earnings, passenger fares, platform fees, payment reconciliation and future payouts
Project branch: `feature/timovo-live-trip-map`

## 1. Purpose and promises

TIMOVO should make the money side of every trip understandable before either party commits. A driver must be able to see the fare they offered, any platform fee, any legally required tax or separately approved charge, and the amount expected to belong to them. A passenger must see the full amount they are being asked to accept and pay.

The policy is designed around five promises:

1. No hidden commission or unexplained deduction.
2. The driver proposes the fare; the passenger chooses whether to accept it. TIMOVO does not turn the product into passenger bidding.
3. The accepted fare is the agreed trip price. It must not silently change after acceptance.
4. A payment screen, provider authorization, successful charge, settled funds, driver earnings and a completed payout are different states. The app must label them accurately.
5. TIMOVO must never claim that a driver has been paid until the payout provider or bank outcome has been verified.

This document is a proposed operating and product policy. It does not create a commission rate, wallet, payout schedule, refund service or financial entitlement in the live application.

## 2. Current implementation facts and limits

The reviewed development branch currently supports a driver sending an offer and the passenger accepting a specific offer. The passenger booking form submits no customer-set price. The acceptance function copies the selected database offer into the booking's agreed fare.

The reviewed payment path uses Paystack checkout and a server-side webhook. The current flow is NGN-only. It verifies the provider transaction's status, reference, currency and amount before treating the attempt as successful.

The review did **not** verify an implemented driver wallet, earnings ledger, commission calculation, payout request, bank-transfer integration, payout batch, driver statement or automatic settlement to drivers. Do not display these as existing capabilities or promise payout timing until they are built and tested.

The payment review identified launch-blocking risks:
- A successfully paid assigned booking can be cancelled without an implemented refund decision or refund workflow.
- There is no complete refund service/ledger in the reviewed project.
- Concurrent checkout requests can create competing payment attempts for one booking.
- A stale pending attempt can be marked failed without first reconciling its Paystack reference.
- A webhook transition may acknowledge success without verifying that the database row actually changed.
- Payment success and booking cancellation can race and become inconsistent.

These findings mean real-money public launch is not ready. Fixes, backup, preview tests and provider reconciliation are required before relying on customer funds or paying drivers.

## 3. Fare and offer lifecycle

### 3.1 Request and driver offer

1. The passenger submits a service request with the relevant pickup, destination, service type and service-specific details.
2. An eligible driver reviews the request and submits a fare offer.
3. The driver sees the fare amount they are proposing before submitting it.
4. The passenger sees the offered total, service scope, driver and vehicle information, and any clearly disclosed included/excluded costs.
5. The passenger may accept or decline. Silence or opening the screen is not acceptance.
6. On acceptance, the server records the selected offer as the agreed fare. The browser must not be trusted to supply or alter that amount.

A driver must not be pressured to accept an unprofitable trip. A passenger must not be charged a price they did not accept. The platform must not quietly rewrite a driver's quote.

### 3.2 Fare freeze after acceptance

The accepted fare is the agreed trip price. It remains fixed unless a clearly defined adjustment is supported by the service rules, disclosed before the relevant action, and expressly accepted by the passenger.

A route change, extra stop, waiting charge, toll, loading service, additional parcel, cargo change or other extra must not be added retrospectively without an approved rule and passenger agreement. If the passenger declines an optional change, the original accepted scope and fare remain the reference, subject to safe and lawful completion/cancellation rules.

The system should preserve:
- Original driver offer and version.
- Offer timestamp and expiry time.
- Passenger acceptance timestamp and actor.
- Agreed amount and currency.
- Any later approved adjustment, its reason, actor, evidence and passenger confirmation.
- Cancellation, payment, refund and dispute events.

No old offer or accepted-fare record should be overwritten to hide the history.

### 3.3 Quote validity and fairness

Driver offers should have a server-enforced expiry. The passenger must be told when an offer is no longer valid and invited to request a fresh offer. A stale offer must not remain silently acceptable.

TIMOVO should adopt a transparent per-service fare reasonableness policy before launch. It may set a published maximum or flag an unusual quote for review, but it must not silently cap a driver's amount. Any fare guardrail must be understandable, applied consistently and appealable.

No discriminatory pricing based on protected or sensitive personal characteristics. Avoid opaque or predatory surge practices. If demand-based adjustments are ever considered, disclose the method and total before acceptance, and review their effects on affordability and driver earnings.

## 4. What a fare screen must show

Before passenger acceptance, show one clear total in NGN and, when the pricing design is finalized, a breakdown that explains:
- Driver's offered trip amount.
- Any platform fee charged to the passenger, if one exists.
- Any tax or statutory charge, only where applicable and properly reviewed.
- Any optional service or add-on charge, with the passenger's consent.
- Total amount due and who receives each component.
- What is included and excluded (for example, tolls or waiting), using only rules actually implemented for that service.

Before a driver accepts an offer or completes a trip, show the driver-facing estimate:
- Fare amount offered by the driver.
- Platform commission or fee, if applicable.
- Any lawful, separately disclosed deduction.
- Estimated driver net earnings.
- Whether the amount is an estimate, earned, pending settlement or available for payout.

Do not show a commission percentage or a “you will receive” amount until the applicable rule is configured server-side and the calculation has been tested.

## 5. Commission policy — decision still required

No live TIMOVO commission percentage has been verified. The founder must approve a rate and its effective date after reviewing operating costs, local market conditions, driver economics, tax treatment, payment-provider fees and applicable law.

The approved policy must state:
- Whether the platform fee is a percentage, fixed amount, service-specific amount or a clearly disclosed combination.
- The exact calculation base (for example, accepted fare, excluding or including specified lawful items).
- Whether the fee differs by service or pilot city.
- Whether payment-provider charges are absorbed by TIMOVO or passed on; never pass them on without clear disclosure and legal review.
- How rounding is handled in NGN and kobo.
- Whether any introductory promotion changes the fee, who funds it and when it ends.
- The date and time the rule takes effect.
- How existing accepted bookings are treated when a fee policy changes.

A commission change must not be applied retroactively to an already accepted trip. Drivers must receive advance notice, a plain-language explanation and an opportunity to stop accepting new work before the new rule takes effect.

### Illustrative calculation only — not TIMOVO's rate

If a driver offers **₦5,000**, and a future approved policy hypothetically sets a **10%** platform commission, the illustrative platform fee would be **₦500** and the driver's amount before any applicable tax or other expressly approved item would be **₦4,500**.

This example is arithmetic only. It is not a recommended rate, a current TIMOVO charge, a promise of driver earnings or an implemented calculation. The actual rate remains undecided.

## 6. Driver earnings: separate the states

The product and ledger must use distinct terms:

- **Offered fare:** the amount proposed by the driver. It is not yet earned.
- **Accepted fare:** the amount the passenger accepted. It is not proof of payment or completed work.
- **Payment pending:** a payment attempt exists but has not been verified as successful.
- **Payment succeeded:** the provider transaction has been independently verified. This does not by itself mean the trip is complete or that the driver has been paid.
- **Trip completed:** the server has accepted a valid completion transition. This alone does not prove the customer's payment has settled.
- **Earnings pending reconciliation:** the trip/payment needs reconciliation before earnings become withdrawable.
- **Earned balance:** the driver's calculated entitlement after the trip and financial records satisfy the approved earning rules.
- **Available balance:** earned funds that have cleared all documented holds and are eligible for a payout request.
- **Payout processing:** a payout instruction has been submitted and has a provider/bank reference, but final receipt is not confirmed.
- **Paid:** the provider/bank has confirmed the payout outcome and the ledger has been reconciled.
- **Payout failed/returned:** the provider/bank reports failure or return; the money remains owed and must be returned to the driver's available balance only after reconciliation.
- **Disputed/on hold:** a specific amount is temporarily restricted under a documented, proportionate process. The reason, amount, review owner and next review date must be visible to the driver.

Never label an authorization, pending transaction or unverified bank instruction as “paid.” Never hide a prior successful customer payment merely because a later attempt failed.

## 7. Proposed earnings and payout ledger

Before any driver payout feature is activated, implement a server-controlled, append-only financial ledger. The ledger should record every material event rather than storing only a mutable wallet total.

Each entry should include, as appropriate:
- Unique immutable entry ID.
- Driver account and booking reference.
- Currency (NGN until multi-currency is deliberately implemented).
- Gross accepted fare and the fare version.
- Commission/fee amount and the policy version used.
- Taxes or other lawful deductions, separately identified.
- Adjustments, credits, refunds, chargebacks or reversals with reason and linked source event.
- Driver net entitlement.
- Provider payment reference and verified transaction ID, where relevant.
- Event type, timestamp, source and authorized actor.
- Idempotency key and reconciliation status.

Ledger entries should be created through trusted server-side functions, not direct client writes. Ordinary users must not edit or delete financial history. Corrections should be new, linked reversal/adjustment entries, not silent edits.

The displayed wallet/balance is a derived summary of ledger entries. It must reconcile to the underlying entries and provider records. A dashboard number alone is not proof that funds exist.

## 8. When driver earnings become payable

The final earning trigger must be approved and implemented before launch. The proposed rule is:

1. The trip reaches a valid server-confirmed completed state.
2. The accepted fare and any approved adjustment are reconciled.
3. The customer's payment is verified and the relevant funds have reached the defined cleared/settled state, or a separately approved cash-payment process has been implemented with appropriate controls.
4. The platform fee and lawful deductions are calculated using the policy version applicable to that booking.
5. The driver entitlement is posted to the ledger.
6. Any legitimate hold is separately recorded with a reason, amount, review date and appeal route.
7. The remaining amount becomes available for payout according to the approved payout schedule.

Do not make drivers wait indefinitely because an internal team has not reviewed an ordinary completed trip. Define and publish realistic processing targets after provider settlement and operational tests establish what TIMOVO can meet.

Do not assume cash rides, cash collection, driver cash remittance or cash-out are supported. The current reviewed payment path is Paystack checkout and NGN; any cash option requires a separate product, reconciliation, fraud and legal design.

## 9. Payout operations — future capability, not currently verified

Before launch, choose and test a supported payout provider and permitted destination types. Publish the exact payout methods, supported banks/accounts, payout days, cut-off times, minimum amount (if any), charges and expected processing windows. These details are intentionally **TBD**; no provider, minimum, schedule or fee is promised here.

A safe payout flow should:
- Verify the driver identity and ownership of the destination account.
- Require the driver to confirm payout details and protect changes against account takeover.
- Use a unique idempotency key for every payout instruction.
- Prevent the same earnings from being paid twice.
- Lock or reserve the amount while a payout is processing.
- Store the provider reference and status.
- Reconcile provider/bank outcomes, including delayed, failed, returned and duplicate events.
- Restore availability only after a failed/returned payout is confirmed.
- Provide a clear receipt and payout history.
- Escalate unknown outcomes for human reconciliation rather than blindly retrying.

Never ask drivers to disclose passwords, OTPs, PINs or full card credentials to TIMOVO staff. Staff must not change payout destinations informally through chat.

## 10. Refunds, cancellations, chargebacks and disputes

A cancellation is not automatically a refund. A refund request is not proof that money has been returned. A provider refund confirmation must be verified and recorded before the app displays “refunded.”

Before real-money operations, implement:
- A booking/payment state machine that locks and reconciles booking and payment records together.
- A durable refund request and provider-event ledger.
- Refund references, amount, currency, status, timestamps, initiator and failure/retry details.
- Idempotent refund requests and duplicate-webhook handling.
- A customer-facing refund status and reference.
- A driver earnings reversal/adjustment only when supported by the actual financial outcome and fair policy.
- A dispute and chargeback process with evidence access restricted to authorized staff.
- Clear rules for who bears a refund, chargeback or provider fee, subject to legal review.

Do not deduct a disputed amount from a driver's available earnings merely because a complaint was made. Use a documented risk-based hold only where lawful and justified, tell the driver what is held and why, set a review deadline, and provide an appeal. Do not create an unexplained negative balance or automatic debt collection. Any recovery from future earnings must be lawful, contractually disclosed, itemized and appealable.

If a customer pays after a booking has been cancelled, or the payment outcome is unknown, the system must create a reconciliation case. It must not silently keep the funds, mark the trip paid, or ask the customer to pay again before the first reference is resolved.

## 11. Driver statements and transparency

A future driver earnings screen should show:
- Trip date and booking reference.
- Service type and completed status.
- Accepted fare and approved adjustments.
- Commission/fee and the policy version.
- Taxes and other lawful deductions as separate lines.
- Net earnings.
- Payment/settlement status.
- Any hold, with reason and review date.
- Payout date, amount, destination masked for privacy, provider reference and outcome.

Provide a date-filtered statement that can be saved or downloaded once implemented. The driver should be able to compare trip-level entries with weekly/monthly totals. A total must be traceable to its underlying bookings and ledger entries.

## 12. Errors, support and appeals

Provide a dedicated earnings/payout help route separate from emergency safety reporting. A driver should be able to raise a query about:
- A missing completed trip.
- A fare or commission calculation.
- A payment not reconciled.
- A delayed, failed or returned payout.
- A refund or chargeback affecting earnings.
- An incorrect destination account or suspected account compromise.

Give each case a reference, status, owner or responsible queue, response expectation and history. Keep internal fraud/safety notes private. Financial decisions should have reasons and an appeal path, preferably reviewed by a different authorized person for contested decisions.

Support must not promise 24/7 response unless a staffed and tested operation exists. Publish only service hours TIMOVO can actually meet.

## 13. Privacy, security and financial controls

- Use least-privilege server-side access for ledger, payout and provider secrets.
- Do not expose bank account details, provider secrets or internal risk notes to other drivers or passengers.
- Mask destination account details in driver-facing history.
- Require strong account protection for payout-detail changes and staff financial actions.
- Log sensitive staff access and all manual adjustments.
- Separate duties: the person approving a manual adjustment should not be the only person reconciling it.
- Reconcile ledger totals against payment-provider settlement and payout reports on a defined schedule.
- Alert on duplicate charges, duplicate payouts, unmatched provider references, negative balances and unexplained ledger differences.
- Keep financial and dispute records only for a documented lawful retention period; obtain privacy/legal review before setting deletion rules.
- Never use AI to invent fares, commission, tax, payment status or payout outcomes. AI may explain verified ledger facts but cannot authorize money movement.

## 14. Decisions required before implementation

The founder and qualified local advisers must decide and document:
1. Commission structure and rate, by service/city if needed.
2. Whether the passenger pays any separate platform fee.
3. Fare rounding and any per-service price guardrails.
4. Treatment of tolls, waiting, extra stops, cancellations and optional add-ons.
5. Payment provider settlement assumptions and payout provider.
6. Payout schedule, minimum, fees and destination eligibility.
7. Refund, chargeback, cancellation and driver-liability rules.
8. Whether cash is ever supported and, if so, the full reconciliation model.
9. Tax treatment, invoicing/receipts and required records.
10. Driver contract terms, worker/contractor classification, insurance and local transport requirements.
11. Financial-record retention, privacy notice and complaint/appeal handling.

These are not decisions to guess in code. Obtain Nigerian legal, tax, accounting, payments and transport advice, and review local requirements for each city before enabling the relevant service. This document is not legal, tax or financial advice.

## 15. Implementation and release gates

Do not activate a live wallet, commission deduction or payout until all of the following are complete:

- Founder-approved commission and fare policy with effective dating.
- Server-side fare and commission calculation with deterministic tests.
- Append-only ledger and reconciliation tooling.
- Booking/payment/cancellation state machine with atomic transitions.
- Refund workflow verified against provider outcomes.
- Booking-scoped payment idempotency and one-successful-charge invariant.
- Safe stale-payment reconciliation and atomic webhook finalization.
- Payout provider integration with idempotency, account verification and failure handling.
- Driver statements and customer receipts that match ledger/provider records.
- Access controls, audit trail, support ownership and appeal workflow.
- Legal/tax/privacy/insurance review for the initial pilot city.
- Preview-only tests using test credentials and synthetic accounts; no real customer funds.
- Full backup and restore verification before schema migrations.
- Explicit founder approval before any production migration, payment activation or deployment.

## 16. Suggested build sequence

1. Approve the commercial decisions in Section 14; do not hard-code assumptions.
2. Fix and test the existing Paystack duplicate-attempt, stale-attempt, webhook and cancellation/refund blockers.
3. Design the immutable financial ledger and event model.
4. Implement server-side commission calculation with policy versioning.
5. Build read-only driver earnings statements from reconciled ledger entries.
6. Select and integrate a payout provider only after operational and legal review.
7. Add payout requests, reconciliation, failed/returned handling and appeals.
8. Run end-to-end preview tests and independent financial reconciliation.
9. Launch only in a city with verified drivers, support ownership and all financial gates satisfied.

## 17. Explicit non-promises

Until separately implemented, tested and approved, TIMOVO does not promise:
- A specific commission percentage.
- A guaranteed driver earning amount.
- Instant, same-day, daily or weekly payouts.
- A driver wallet or cash-out feature.
- Cash rides or cash remittance.
- Any particular bank, payout provider, minimum balance or payout fee.
- Automatic refunds or instant refund completion.
- Nationwide operational availability.

The product should be ambitious, but money-related statements must remain exact and verifiable. Driver trust depends on paying what is owed, explaining every deduction and correcting errors with an auditable process.
