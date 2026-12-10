# TIMOVO Global Payments, Financial Integrity and Driver Payout Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Status:** Read-only audit and proposed financial architecture — not implemented  
**Launch boundary:** No live payment, transfer, refund, payout, bank-account change, provider configuration, database change or production deployment was performed.

## 1. Executive commitment

TIMOVO must make every naira and every future supported currency traceable from the passenger's payment through provider settlement, platform fees, driver earnings, refunds, disputes and payout reconciliation.

The financial system must:
- Charge the passenger only the amount and fees clearly disclosed before confirmation.
- Preserve the agreed driver fare as an immutable trip-price snapshot.
- Calculate platform fees from a published and versioned rule.
- Never mark a payment paid from a browser redirect or client-side claim.
- Prevent duplicate charges, ledger postings and payouts.
- Keep a complete, append-only financial audit trail.
- Reconcile TIMOVO's records with the payment provider and bank settlement reports.
- Pay drivers accurately and on the promised schedule.
- Give passengers and drivers a clear receipt and dispute route.
- Use appropriately licensed payment partners and comply with each operating country's rules.
- Never pretend that an in-app balance is real money held in a regulated account.

**Core rule:** A payment attempt, a verified successful charge, provider settlement, driver earnings, and completed driver payout are five different events. The application must not confuse them.

## 2. Current state — verified read-only findings

### 2.1 Existing payment foundation

The Supabase project `xgtqeoeuxlvqwyqyolki` is currently reported as `ACTIVE_HEALTHY`, PostgreSQL 17, region `eu-west-1`.

The database contains `trip_payment_attempts` with these observed fields:
- `id`
- `booking_id`
- `payer_id`
- `provider`
- `provider_reference`
- `idempotency_key`
- `amount`
- `currency`
- `status`
- `amount_refunded`
- `failure_code`
- `created_at`, `updated_at`
- `paid_at`, `refunded_at`
- `checkout_url`

Observed constraints:
- Amount must be at least 100 NGN.
- Refunded amount cannot be negative or exceed the original amount.
- Currency is currently constrained to `NGN`.
- Status is limited to `created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, and `refunded`.
- Booking and payer foreign keys use RESTRICT on deletion.
- Idempotency key has a unique constraint.
- Provider + provider reference has a partial unique index.
- A booking/created-at index exists.

The table has RLS enabled. The inspected policy allows an authenticated payer to SELECT their own payment attempts. No direct authenticated insert/update policy was returned in the inspected policy inventory; privileged Edge Functions use the service-role client for server-side operations.

### 2.2 Existing Edge Functions

Two active Supabase Edge Functions were returned:

**`trip-payment-checkout`**
- JWT verification is enabled.
- Checks the caller's authenticated user and email.
- Loads the booking server-side and verifies that the caller is the booking customer.
- Requires an accepted trip with an assigned driver and an NGN agreed fare.
- Creates a Paystack checkout initialization request.
- Creates a payment-attempt row and returns the hosted authorization URL.
- Attempts to reuse a pending attempt for the same booking.

**`paystack-webhook`**
- JWT verification is disabled, as expected for a provider webhook endpoint.
- Validates a Paystack signature using the configured secret path.
- Handles successful charge events.
- Looks up the stored provider reference.
- Calls Paystack's transaction verification endpoint.
- Checks provider status, reference, currency and amount against the stored attempt.
- Conditionally changes a pending attempt to succeeded.

These are meaningful foundations. They do not by themselves establish a complete marketplace accounting or driver-payout system.

### 2.3 Frontend payment behavior

The frontend:
- Calls `trip-payment-checkout` with a booking ID and a newly generated random idempotency key.
- Redirects the customer to the returned Paystack authorization URL.
- Treats the browser return as a prompt to refresh booking/payment status, not proof of payment.
- Reads payment-attempt status from the database and displays successful/pending messages.
- Displays a Pay button for accepted trips unless the latest loaded attempt is succeeded.

Positive: the UI does not rely solely on the callback URL to mark a payment as successful.

Risk to address: generating a fresh random idempotency key on each client invocation does not give a stable retry identity. The Edge Function also checks for an existing pending attempt and then inserts a new row in separate operations. Concurrent requests can race unless reservation is made atomic in the database. A unique idempotency key prevents reuse of the same key, but does not alone guarantee one active payment attempt per booking.

### 2.4 Important missing financial components

The inspected schema and active functions did not establish:
- A double-entry financial ledger.
- Driver earnings/payable records.
- Platform commission records and effective-dated fee rules.
- A driver payout instruction/transfer table.
- Payout reconciliation and reversal records.
- A provider webhook event inbox/deduplication ledger.
- A complete refund request/approval workflow.
- A payment dispute/chargeback workflow linked to ledger entries.
- Cash collection and cash commission reconciliation.
- Settlement reconciliation to provider/bank statements.
- Multi-currency support.
- A driver bank-account verification/change workflow.
- A financial close and audit report.

Do not interpret the absence of these components in the inspected public schema as proof no external provider dashboard or manual accounting process exists. They are not yet demonstrated as integrated TIMOVO capabilities.

### 2.5 Scope boundary

This was a metadata/source inspection. No individual passenger or driver payment records were read. No live payment was initialized, charged, refunded or transferred. No secrets or provider dashboard settings were inspected or changed.

## 3. Financial architecture principles

### 3.1 Separate the five financial stages

1. **Fare agreement:** passenger accepts a specific driver's offer; the accepted fare is frozen to that booking.
2. **Payment authorization/attempt:** a provider checkout is initialized; no completed charge is assumed.
3. **Verified payment:** provider verification confirms a successful transaction with matching reference, amount and currency.
4. **Settlement and allocation:** the provider settles funds; the system records gross amount, provider fee, platform fee, driver payable and any reserve/adjustment.
5. **Driver payout:** provider/bank confirms the transfer; only then is the payable marked paid.

A browser redirect, screenshot, SMS from a passenger, or client request is never proof of payment.

### 3.2 Use a licensed payment partner

TIMOVO should initially integrate through an appropriately licensed and approved PSP/acquiring partner. The PSP should collect and process payment, perform supported settlement/split functions, and handle regulated payment rails.

TIMOVO should not create a stored-value wallet, pool customer funds, offer cash-out balances or act as a money transmitter without the required legal structure, approvals and licences.

The CBN's published payment-system licensing circular states that only Mobile Money Operators are permitted to hold customer funds; other categories are not. This is a critical design constraint, not a substitute for current legal advice. Confirm the latest CBN framework and the exact activities/contractual role with Nigerian payments counsel and the chosen PSP before launch.

Reference: CBN, New Licence Categorisations for the Nigerian Payments System (2020 circular): https://www.cbn.gov.ng/out/2020/ccd/categorization%20of%20psps.pdf

### 3.3 Keep customer funds outside TIMOVO's own operating account where possible

Preferred initial model:
- Passenger pays the PSP through a hosted/approved checkout.
- PSP settles/splits to the eligible platform and driver/subaccount parties where the product, merchant category, country, currency and contract permit.
- TIMOVO records provider-confirmed amounts and settlement evidence.
- Driver payout is initiated through the PSP/bank's approved payout product or settlement mechanism.
- TIMOVO does not hold customer money in an internal wallet.

Paystack documents subaccount and split-payment capabilities for sharing settlement between a main account and partner accounts. Eligibility, supported countries/currencies, fee handling, settlement timing, refunds, chargebacks and driver onboarding must be confirmed with Paystack before choosing this model. A split feature is not a substitute for the platform's own ledger and reconciliation.

References:
- Paystack split payments: https://paystack.com/docs/v2/payments/split-payments
- Paystack multi-split payments: https://paystack.com/docs/payments/multi-split-payments/

## 4. Fare, fees and commission policy

### 4.1 Price transparency

Before a passenger accepts an offer, show:
- Driver's proposed fare.
- Any TIMOVO passenger fee, if applicable.
- Any applicable taxes.
- Any disclosed toll, waiting, airport or special-service charge.
- Total amount due.
- Currency.
- Payment method.
- Cancellation/refund terms.

Do not add an undisclosed service fee after the passenger accepts the fare. Do not silently alter an accepted fare.

The passenger's accepted total and driver's agreed gross fare must be stored as a booking price snapshot, with a versioned pricing/commission policy reference.

### 4.2 Commission policy

The platform commission must be:
- Published before the driver accepts platform terms.
- Configurable by country, city and service type.
- Versioned with effective dates.
- Applied consistently to the defined commissionable base.
- Shown to the driver before accepting a trip.
- Recalculated only by a server-side trusted rule.
- Auditable for each completed booking.
- Reversible through explicit adjustment entries, never by editing historical ledger rows.

No final percentage is approved in this programme. TIMOVO should model a low, sustainable and transparent commission, test affordability against driver net earnings and operating costs, and validate the model with drivers before publishing a rate.

Avoid competing hidden charges to both passenger and driver. If the platform charges a passenger service fee, show it separately and explain what it pays for.

### 4.3 Illustrative calculation only

This example is arithmetic, not an approved TIMOVO fee:

| Item | Illustrative amount |
|---|---:|
| Passenger pays for trip | ₦5,000 |
| Example platform commission at 10% | ₦500 |
| Driver gross payable before other agreed adjustments | ₦4,500 |
| PSP fee | Separately recorded from actual provider report |
| Driver net payout | Depends on agreed fee bearer and verified settlement |

Do not use this example as a production rate. The fee bearer must be disclosed and modelled so that provider fees do not silently reduce the driver's agreed earnings.

## 5. Double-entry ledger — financial source of truth

The payment-attempt table records checkout attempts. It must not become the only accounting record.

Design a separate append-only ledger with balanced debit and credit entries. Every journal transaction must balance within its currency.

Proposed conceptual entities:
- `financial_accounts`: chart-of-accounts identities and account type.
- `financial_journals`: one immutable business event / journal header.
- `financial_entries`: debit/credit lines with amount, currency, account, booking, payment, payout and source references.
- `financial_event_inbox`: provider webhook event ID, provider, received timestamp, payload hash, verification status and processing result.
- `commission_rules`: country/city/service, rate or fixed fee, basis, effective interval, version and approval metadata.
- `driver_earnings`: booking-specific gross earnings, platform fee, adjustments, net payable, currency and availability status.
- `driver_payouts`: payout request, provider transfer reference, bank destination snapshot, amount, currency, status and reconciliation state.
- `refunds`: requested amount, approved amount, provider reference, status and journal linkage.
- `cash_collections`: cash fare declaration, driver confirmation, passenger receipt/confirmation, commission obligation and reconciliation.
- `financial_adjustments`: controlled, reason-coded adjustments linked to a case and approver.

These are proposed design concepts, not existing tables and not instructions to create them now.

### 5.1 Ledger rules
- Never update or delete a posted journal entry.
- Correct mistakes with a compensating/reversal journal.
- A journal is posted atomically: either all entries commit or none do.
- Total debits equal total credits per journal and currency.
- Use integer minor units (kobo, cents, etc.) for payment calculations where supported; avoid binary floating-point for money.
- Preserve original amount/currency and provider's exact amount in minor units.
- Keep currency conversion as a separate, explicitly priced event with rate source, timestamp and spread.
- Every entry references a booking or a documented non-trip adjustment.
- Every provider event is idempotently associated with one financial posting.
- Restrict posting authority to trusted server-side functions.
- Maintain immutable actor, timestamp, reason and source-event audit information.

### 5.2 Example accounting model

For a successful passenger digital payment, conceptually record:
- Debit: PSP clearing/receivable for the gross amount.
- Credit: driver payable for the driver's net entitlement.
- Credit: TIMOVO commission revenue for the platform fee.
- Credit/debit: PSP fee expense or payable according to the provider's actual fee and settlement model.

The exact chart-of-accounts and tax treatment must be approved by a qualified accountant. Do not assume the PSP's net settlement equals the gross passenger payment.

When the PSP settles:
- Debit: bank/settlement cash for the amount received.
- Credit: PSP clearing for the corresponding gross less fees/adjustments, with separate fee entries.

When the driver payout completes:
- Debit: driver payable.
- Credit: cash/PSP payout clearing.
- Record provider transfer reference and confirmation.

## 6. Digital payment lifecycle

1. Passenger accepts a driver fare and sees final price breakdown.
2. Server validates booking ownership, accepted state, fare snapshot and currency.
3. Server atomically reserves one payment intent for that booking and payer.
4. Server creates a stable idempotency identity and payment reference.
5. Server initializes hosted checkout with the PSP.
6. Passenger completes the provider's authorization process.
7. Browser returns to TIMOVO; UI displays “checking payment”, never “paid” solely from redirect.
8. PSP webhook is received and signature-verified.
9. Server fetches provider verification details using the stored reference.
10. Server checks expected payer/merchant metadata where available, amount, currency, reference, transaction status and payment channel.
11. Server deduplicates the provider event and atomically marks the attempt verified and posts the ledger journal.
12. TIMOVO displays a receipt and updated booking payment state.
13. Settlement reports are imported or fetched and reconciled.
14. Driver payable becomes eligible under the agreed payout schedule after trip completion and risk checks.

Paystack documentation recommends webhooks as the primary success signal and signature verification for each event; transaction verification is the authoritative check before updating application records. A redirect is not payment proof.

References:
- Paystack payment flow: https://paystack.com/docs/v2/payments/concepts/payment-flow
- Paystack verify payments: https://paystack.com/docs/payments/verify-payments
- Paystack transaction API: https://paystack.com/docs/api/transaction/

## 7. Idempotency, concurrency and webhook safety

### 7.1 Payment intent reservation
The current client generates a fresh random key each time it invokes checkout. Future implementation should use a stable logical intent for the booking/payment attempt and have the server reserve it atomically.

Required protections:
- Unique idempotency scope: provider + payer + booking + intent.
- At most one active checkout intent for a booking under the defined policy.
- Repeated requests return the existing intent/checkout URL where safe.
- Concurrent requests cannot create competing active charges.
- A failed or expired intent may be replaced only through a controlled state transition.
- Never mark an old attempt failed solely because it is old without checking provider status first.
- The same idempotency key with a different amount or currency must be rejected.

### 7.2 Webhook inbox and event processing
- Verify signature over the raw request body using the current provider specification.
- Reject invalid signatures.
- Store a provider event ID or stable event fingerprint with a unique constraint.
- Persist minimal required event metadata and payload hash; restrict and redact raw payloads.
- Handle duplicates safely.
- Do not assume events arrive in order.
- Fetch authoritative transaction status from the provider when required.
- Atomically apply state transition and ledger posting.
- Return success only when the event is safely recorded/processed or safely deduplicated.
- Retry transient failures; route persistent mismatches to a reconciliation queue.
- Never post a second journal for the same payment reference.

### 7.3 Race conditions
A conditional update of a payment attempt is useful, but ledger posting must share the same database transaction and concurrency lock. The database should enforce unique journal source references so concurrent webhook deliveries cannot duplicate accounting.

## 8. Driver earnings and payout experience

Driver dashboard should clearly show:
- Completed trip fare.
- Platform commission and its calculation basis.
- Provider fees borne by each party.
- Adjustments and reasons.
- Net driver earnings for each trip.
- Pending, available, processing, paid, failed and reversed payout totals.
- Expected payout date/time window.
- Payout reference and destination bank (masked).
- Dispute/appeal status.

Do not show an “available balance” unless it is backed by a legally and operationally defined payable/settlement model. Avoid presenting a stored-value wallet or implying drivers can withdraw funds that TIMOVO does not actually hold.

### 8.1 Payout schedule
Proposed pilot policy for discussion:
- Pay eligible completed trips on a predictable daily or next-business-day schedule, subject to provider settlement and risk checks.
- Publish weekend/bank-holiday exceptions.
- Show when a payout is delayed and why.
- Do not indefinitely hold driver earnings without a disclosed contractual/legal basis.
- Use a clear review/appeal process for legitimate disputes.
- Do not freeze unrelated completed-trip earnings due to one disputed trip unless lawful, necessary and proportionate.

### 8.2 Bank account safety
- Verify account name/number through the PSP or bank-supported name enquiry.
- Ensure the verified beneficiary matches the driver's legal identity or documented business arrangement.
- Require step-up authentication for bank-account changes.
- Notify driver on old and new verified contact channels.
- Apply a cooling-off period or manual review for high-risk changes.
- Never trust a bank account number submitted from the browser without server-side verification.
- Keep account details masked in normal UI and logs.
- Maintain history of who changed the destination and when.

### 8.3 Failed payout
- Preserve the driver payable balance.
- Record provider failure code and transfer reference.
- Do not create another payout until the previous transfer's status is checked.
- Retry using a stable payout idempotency reference if supported.
- Escalate name mismatch, closed account, wrong destination or suspected fraud.
- Inform the driver without exposing other drivers' financial data.

## 9. Refunds, cancellations and disputes

### 9.1 Refund rules
Define policy by trip state, jurisdiction and reason:
- Duplicate payment.
- Driver cancellation.
- Passenger cancellation.
- Driver no-show.
- Passenger no-show.
- Safety incident.
- Service not delivered.
- Incorrect fare or unauthorized fee.
- Provider duplicate/technical charge.
- Partial service or agreed adjustment.

Refunds must be:
- Linked to original payment reference.
- Capped at the unrefunded amount.
- Approved by an authorized server-side workflow.
- Idempotent.
- Recorded with provider refund reference.
- Reflected in the ledger as a new compensating transaction.
- Communicated with realistic provider settlement timing.

Never rewrite the original payment amount or delete the original successful charge record.

### 9.2 Disputes and chargebacks
- Create a case with booking, payment and provider reference.
- Record passenger/driver evidence with restricted access.
- Apply evidence-retention rules and privacy controls.
- Track provider deadlines and response status.
- Separate temporary risk holds from final liability decisions.
- Provide both parties a fair explanation and appeal path.
- Reconcile chargeback fees and reversals separately.
- Do not automatically assume a driver or passenger is dishonest.

### 9.3 Safety-related payment disputes
A safety report must not automatically become a payment verdict. Safety response, trip dispute, refund decision and driver disciplinary decision should be coordinated but separately reasoned and documented.

## 10. Cash payments

Cash is important for a Nigeria-first service and should be considered as a distinct payment method, not a fake digital transaction.

Proposed cash flow:
1. Passenger sees “Cash to driver” before confirming.
2. Driver sees the agreed fare and cash-payment indicator.
3. On completion, driver records cash collected.
4. Passenger receives a receipt and can confirm or dispute the amount.
5. The platform records the completed cash fare and the platform commission obligation according to the published driver agreement.
6. Commission collection/reconciliation occurs only through a lawful, transparent and agreed method.

Cash is not a PSP payment. Do not create a fake `succeeded` Paystack attempt for cash.

Important policy decision:
- Do not silently deduct commission from an unregulated stored-value “driver wallet”.
- Do not force a driver into debt without clear terms and lawful collection mechanisms.
- Do not penalize drivers for a passenger's disputed cash claim without review.
- Evaluate a licensed PSP's permitted collection/settlement options or a transparent invoice/settlement model with counsel and accountant.

Cash dispute evidence may include passenger confirmation, driver declaration, trip fare snapshot and support case. Do not collect unnecessary sensitive data.

## 11. Platform revenue and sustainable pricing

Potential lawful revenue streams to evaluate:
- Transparent per-trip platform commission.
- Clearly disclosed passenger service fee where justified.
- Business/fleet tools under a separate subscription.
- Delivery service fees.
- Corporate transport contracts.
- Optional value-added services that do not compromise safety or fair access.

Avoid:
- Hidden charges.
- Charging a driver commission on a cancelled trip without a disclosed valid basis.
- Arbitrary driver penalties as a revenue source.
- Selling passenger/driver financial or location data.
- Manipulating driver offers or fare displays.
- Unclear surge pricing.
- Making drivers pay to access basic safety or dispute support.

A sustainable business should optimize for repeat use, fair driver net earnings, passenger affordability, low fraud and low support cost—not the highest possible take rate.

## 12. Multi-country and multi-currency architecture

Current payment schema is NGN-only. Do not remove this constraint casually; expand only after a country-by-country payment design is approved.

For each supported country define:
- Country and legal entity/merchant-of-record model.
- Licensed PSP/acquirer and approved payment methods.
- Supported settlement currency.
- Currency exponent/minor-unit rules.
- Tax and invoice requirements.
- Refund and chargeback timelines.
- Driver KYC/beneficiary verification.
- Payout rails and cut-off times.
- FX provider, rate source and disclosure if conversion is needed.
- Data residency and retention obligations.
- Sanctions/fraud screening and local restrictions.
- Local-language receipts and support.

Store money as integer minor units with ISO currency code and explicit currency exponent. Some currencies do not use two decimal places. Never assume all currencies use kobo/100.

Never convert one currency to another using a hidden or hard-coded rate. Store the quoted rate, source, timestamp, original amount, converted amount and disclosed FX spread/fee.

## 13. Fraud and financial risk controls

### Passenger controls
- Verified account and risk-based step-up checks.
- Rate limits on checkout initialization.
- Detect repeated failed attempts and suspicious device/session changes.
- Server-side ownership and booking-state validation.
- No reliance on browser-supplied amount or currency.
- Detect duplicate charge references.

### Driver controls
- Approved driver identity and vehicle records.
- Verified beneficiary account.
- Bank destination change notifications and risk review.
- Detect unusual cancellation/payment/refund patterns.
- Monitor multiple accounts sharing payout destinations, with privacy and due process.
- Clear appeal process for risk flags.

### Staff/admin controls
- Least-privilege finance roles.
- Separate approval and execution for high-value refunds/payout adjustments.
- MFA and session controls.
- No shared admin credentials.
- Full audit trail.
- Daily exception reports.
- Two-person approval thresholds to be set before launch.
- Never expose service-role or PSP secret keys to browser code.

## 14. Reconciliation and financial close

Reconciliation is mandatory, not an optional accounting feature.

Daily reconciliation should compare:
1. TIMOVO payment attempts.
2. Verified provider transactions.
3. Provider settlement reports.
4. Bank statement/settlement credits.
5. Refunds and reversals.
6. Provider fees and chargeback fees.
7. Ledger journals.
8. Driver payable balances.
9. Payout instructions and confirmed transfers.
10. Cash collection and commission obligations.

Every mismatch receives a case:
- Missing provider transaction.
- TIMOVO says paid; provider says not successful.
- Provider says paid; TIMOVO not updated.
- Amount/currency mismatch.
- Duplicate event or duplicate journal.
- Settlement shortfall or delay.
- Refund missing or duplicated.
- Payout sent to wrong/unknown beneficiary.
- Cash amount disputed.
- Fee/tax mismatch.

Daily close report:
- Opening balances.
- Gross collected.
- Provider fees.
- Refunds/reversals.
- Platform revenue.
- Driver payable created.
- Driver payouts completed.
- Outstanding driver payable.
- Cash trips and commission due.
- Closing clearing balances.
- Unresolved exceptions and owners.

No unexplained balance should be silently carried forward.

## 15. Privacy and security for financial data

- Store only provider tokens/references needed for reconciliation; do not store full card numbers or CVV.
- Use hosted checkout or provider-approved tokenization.
- Never log secret keys, authorization headers, OTPs or full bank account numbers.
- Mask beneficiary information in dashboards.
- Encrypt sensitive financial data at rest and in transit.
- Keep payout and refund permissions separate from routine support access.
- Use RLS for customer/driver visibility and server-side authorization for privileged operations.
- Protect SECURITY DEFINER functions and service-role usage.
- Keep provider webhook secrets in managed secrets, never Git.
- Retain receipts and financial audit records for the legally required period, then delete/anonymize where allowed.
- Include data subject access/correction and complaint processes without compromising accounting integrity.

## 16. Testing programme — before real money

Use provider test mode/sandbox and synthetic accounts only.

### Checkout and verification
- Successful payment.
- User closes checkout.
- Failed/abandoned transaction.
- Pending/processing payment.
- Webhook arrives before browser callback.
- Browser callback arrives before webhook.
- Invalid signature.
- Replayed webhook.
- Duplicate webhook delivered concurrently.
- Amount mismatch.
- Currency mismatch.
- Reference mismatch.
- Unknown reference.
- Provider verification unavailable.
- Provider timeout after initialization.
- Duplicate checkout clicks and concurrent requests.
- Same idempotency key with changed amount.
- Old pending checkout with provider-side successful payment.

### Ledger and payout
- One payment produces exactly one journal.
- Every journal balances.
- Commission calculation matches stored policy version.
- Provider fees reconcile.
- Driver payable matches trip entitlement.
- One payout cannot be sent twice.
- Payout timeout with unknown provider outcome.
- Payout success/failure/reversal.
- Wrong bank beneficiary blocked.
- Refund partial/full/duplicate.
- Chargeback and later reversal.
- Cash declaration and dispute.
- Currency rounding and FX tests.

### Access control
- Passenger sees only their own payment/receipt.
- Driver sees only their own earnings/payouts.
- Support sees minimum required details.
- Finance sees authorized financial reports.
- Admin cannot silently edit posted journal entries.
- Unauthorized users cannot invoke payout/refund functions.
- Webhook endpoint accepts valid provider events without user JWT but rejects invalid signatures.

## 17. Phased rollout

**Phase 0 — policy and legal design**
- Confirm company/merchant entity and PSP relationship.
- Obtain Nigerian payments/legal/accounting review.
- Confirm what funds TIMOVO may receive, hold, split or pay.
- Agree driver commission, cash and payout terms.
- Confirm provider eligibility and pricing.

**Phase 1 — accounting foundation**
- Define chart of accounts and immutable double-entry journal model.
- Define payment-intent, webhook inbox and payout state machines.
- Define reconciliation and financial close.
- Review current payment code and database constraints.
- Design migration and backup/restore plan.

**Phase 2 — sandbox**
- Implement ledger and server-side idempotent posting.
- Add provider webhook event deduplication.
- Add refund and payout simulation.
- Add automated financial invariants.
- Test concurrency and recovery.

**Phase 3 — closed pilot**
- Small number of invited drivers and passengers.
- Low transaction limits.
- Daily human reconciliation.
- Manual payout approval under dual control if required.
- Publish support and dispute routes.
- No stored-value wallet.

**Phase 4 — city expansion**
- Expand only after reconciliation is consistently clean.
- Measure payment success, refund rate, chargeback rate, payout timeliness, driver earnings accuracy and support resolution.
- Review provider fees and customer affordability.
- Add additional payment methods only after separate testing.

**Phase 5 — global expansion**
- Add country-specific PSP integrations and currency models.
- Complete local regulatory, tax, KYC and consumer-protection review.
- Keep the financial ledger provider-neutral so TIMOVO can switch PSPs without losing financial history.

## 18. Proposed financial service metrics

These are proposed targets, not measured current results:

| Metric | Proposed control |
|---|---|
| Duplicate successful charges caused by TIMOVO | Zero |
| Duplicate ledger postings | Zero |
| Unbalanced posted journals | Zero |
| Payment status accuracy | 100% reconciled to provider |
| Driver payout accuracy | 100% of approved payable amount |
| Daily reconciliation | Every operating day |
| Payout status visibility | Every payout has traceable state/reference |
| Unresolved financial exception | Named owner and ageing |
| Refund auditability | 100% linked to original payment and case |
| Commission transparency | Fare/fee breakdown shown before trip acceptance |

Targets should be refined against actual pilot performance and PSP service commitments.

## 19. Immediate priority list

**P0 — do not accept real payments until**
1. Confirm the PSP merchant/account setup and legal role.
2. Review current checkout and webhook source for race conditions and provider-specific requirements.
3. Establish stable server-reserved payment intent idempotency.
4. Add provider event deduplication and atomic ledger posting design.
5. Define a double-entry chart of accounts and reconciliation process.
6. Prove refunds and reversals.
7. Confirm driver payout mechanism, beneficiary checks and settlement timing.
8. Agree transparent commission and cash policy.

**P1 — before a closed pilot**
9. Implement driver earnings and payout visibility.
10. Implement finance/support permissions and dual approval.
11. Complete sandbox test matrix.
12. Reconcile provider statements and bank settlement.
13. Publish passenger and driver financial terms.

**P2 — before expansion**
14. Add city/country-specific fee and tax configuration.
15. Add multi-currency and local PSP adapters.
16. Automate daily close and exception reporting.
17. Run independent financial controls review.

## 20. Explicit non-implementation statement

This programme is documentation only:
- No Paystack charge or checkout was initiated.
- No real or test payment was made.
- No refund or payout was requested.
- No bank account or beneficiary was added or changed.
- No provider secret or dashboard setting was accessed or changed.
- No Edge Function was deployed or modified.
- No SQL, table, policy, index, migration or ledger was created.
- No user, booking, payment or financial record was changed.
- No production deployment was performed.

**Final standard:** TIMOVO must be able to explain every unit of currency from passenger authorization through verified collection, provider settlement, platform revenue, driver payable, payout, refund or dispute. If the numbers cannot be reconciled, the system is not ready to handle real money.
