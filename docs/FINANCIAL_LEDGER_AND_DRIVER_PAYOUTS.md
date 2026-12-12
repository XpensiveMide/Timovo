# TIMOVO money movement, commission ledger and driver payouts

Status: implementation specification and pure-money calculation module committed to the feature branch. **No production database or Paystack configuration has been changed.** Do not enable automatic deductions or transfers until the staged database workflow and provider onboarding are complete.

## Commercial rules

- Initial proposal: 10% platform commission, calculated only on the agreed trip fare.
- Driver sets the offered fare; passenger compares and chooses. No automatic lowest-price selection.
- Passenger-facing driver offer is the full fare. This model adds no separate passenger platform surcharge.
- Commission is earned only after BOTH a verified successful passenger payment and a completed trip.
- Driver share is 90% before fuel, maintenance, insurance, tax and other driver operating costs.
- A cancellation or a trip that never completes earns no platform commission.
- Refunds reverse the platform and driver allocations proportionally, with cumulative reconciliation to prevent duplicate webhook postings.

## Calculation module

`supabase/functions/_shared/commission.ts` is the server-side source for integer-kobo calculations. The rate is a server constant (1,000 basis points); clients cannot supply the rate or settlement amounts. Decimal NGN inputs are parsed without binary floating-point arithmetic. The refund helper calculates cumulative commission reversals from the original fare and cumulative processed refund, so the caller posts only the delta from the previous cumulative total.

The unit tests cover conversion, invalid input, exact 10% allocation, kobo rounding, partial/full refunds and invalid refund totals.

## Required database model before activation

Create the following through a reviewed Supabase migration on an isolated staging database first:

### 1. Immutable trip financial snapshot

One row per paid, completed booking, unique on booking ID and payment attempt ID:

- booking_id, payment_attempt_id, driver_id, payer_id
- provider, provider_reference, currency
- gross_fare_kobo, commission_rate_bps, commission_kobo, driver_earnings_kobo
- cumulative_refund_kobo, commission_reversed_kobo, driver_earnings_reversed_kobo
- state (held, payable, partially_refunded, refunded, payout_pending, paid, held_for_review)
- created_at, completed_at, last_reconciled_at

Snapshot amounts/rate/reference must never be editable by customers, drivers or browser clients. The database should use a unique constraint for booking/payment identity and a trigger or restricted RPC for state transitions.

### 2. Append-only double-entry ledger

Every financial event is posted as a balanced journal batch. Store integer kobo, currency, account code, debit/credit side, booking/payment reference, idempotency key, event type, and server timestamp. Enforce that each journal batch balances to zero per currency. Revoke direct INSERT/UPDATE/DELETE from anon and authenticated roles. Only a tightly scoped server routine may post entries.

Suggested account flow:
- Successful collection: debit Paystack clearing; credit customer-funds-held liability.
- Completed trip: debit customer-funds-held liability; credit TIMOVO commission revenue and driver-payable liability.
- Refund: debit the relevant held/revenue/payable balances; credit Paystack clearing/refund liability.
- Driver transfer: debit driver-payable liability; credit Paystack clearing.

Do not treat an internal ledger entry as proof that Paystack has actually moved funds. Provider transfer success must be verified independently and reconciled against the ledger.

### 3. Settlement readiness

A settlement is created only when the server has confirmed:
- a booking has an assigned driver and agreed NGN fare;
- Paystack transaction verification matches reference, amount, currency and successful status;
- the booking reached completed status through the existing authorized trip-lifecycle RPC;
- the payment is not refunded/reversed and there is no unresolved dispute.

Payment success and trip completion can arrive in either order. Two database triggers (or one idempotent reconciliation RPC called by both trusted events) must reconcile both states. A unique booking/payment constraint prevents duplicate settlement.

### 4. Refunds and disputes

- Continue using Paystack's verified refund history as the authoritative cumulative refund total.
- Update the settlement only from the server-side refund reconciliation routine.
- Calculate cumulative fee/driver reversals from the original snapshot and post only the difference from amounts already reversed.
- Never allow processed refunds to exceed the original payment.
- Put chargebacks, reversals, provider history gaps and unknown statuses into held_for_review; do not create negative driver balances silently.
- Preserve a full audit trail. Do not delete or rewrite old journal entries.

### 5. Driver payout onboarding

Before transfers:
- collect driver bank details through an authenticated, consented flow;
- verify account name and bank code using the provider; require an approved driver and vehicle;
- create and store the provider transfer-recipient code server-side, never expose account numbers or recipient codes in public APIs;
- define payout minimums, schedule, fees, holds, dispute window and failed-transfer retry rules;
- obtain driver acceptance of the fee and payout terms.

The transfer worker must:
- calculate available balance from posted ledger entries, never from client input;
- use a unique immutable transfer reference and idempotency key;
- check no active hold, dispute, refund or negative balance;
- initiate transfer from the server only;
- verify transfer status with Paystack before marking a payout paid;
- reconcile duplicate, pending, reversed and failed transfers safely;
- require admin MFA for manual overrides and maintain an audit trail.

**Do not auto-transfer on trip completion in the first release.** First build held/payable balances and an admin-reviewed payout queue. Automate only after real provider test-mode and staging tests, finance reconciliation and operational sign-off.

## Current Paystack integration review

The existing checkout already derives the amount from the server-side accepted booking, checks booking ownership, uses idempotency/open-attempt guards, resumes and verifies pending attempts, and blocks duplicate charges after successful payment or refunds. The webhook validates Paystack signatures, verifies the original transaction amount/currency/reference, records success idempotently, and reconciles refund totals from provider history.

However:
- checkout currently charges the full fare;
- payment success only marks the payment attempt as succeeded;
- trip completion is not yet connected to a financial settlement snapshot;
- no commission journal or driver-payable ledger exists;
- no driver bank-recipient onboarding or transfer/payout workflow is implemented;
- provider test/live mode, webhook secret configuration and actual settlement reconciliation have not been verified.

Therefore the 10% estimate in the app is **not a collected fee**, and no driver payout is active.

## Release gates

1. Isolated Supabase staging database available (the current project exposes only its production/main database branch).
2. Apply the reviewed migration on staging; run Supabase security/performance advisors.
3. Add automated tests for journal balance, event ordering, idempotency, partial/full refunds, cancellations, disputes, payout failures and concurrent webhooks.
4. Test Paystack test-mode checkout, webhook signatures, refund history and transfer recipient/payout lifecycle using provider sandbox identities only. Never add fake TIMOVO users/drivers/bookings to production.
5. Reconcile every test case to provider statements and ledger totals.
6. Confirm legal operator, driver fee disclosure, privacy notices, payout terms and accounting/tax treatment.
7. Obtain explicit approval before applying any migration or deploying any payment function to production.

## Strategic context — do not drop these requirements

The money model supports the wider TIMOVO strategy: balanced driver-first fairness, driver-set offers, passenger choice, fair-fare guidance, reliable driver discovery, verified driver/vehicle identity, trip safety, AI voice/text booking, rides, express delivery, parcel/logistics and business/corporate transport. Expand operationally area by area across Nigeria only when approved driver supply, support and safety are ready; nationwide directory presence is not proof of nationwide live coverage.

## Implementation now present on the feature branch

The draft migration `supabase/migrations/20261212000200_secure_trip_settlement_ledger.sql` now defines:

- A private trip settlement snapshot, unique by booking and payment attempt.
- Append-only journal batches and entries in integer kobo, with a deferred database check that every posted batch balances.
- Separate clearing, customer-funds-held, unapplied-funds-held, commission-revenue and driver-payable accounts.
- Driver attribution on payable ledger entries so a driver's available balance can be calculated without mixing earnings across drivers.
- Payment-success and booking-completion triggers that reconcile in either event order; the reconciliation takes a share lock on the booking to serialize against trip completion.
- Idempotent collection, completion and cumulative refund journal keys. Unmatched payments, multiple successful attempts, mismatched amounts, cancelled paid bookings and non-approved driver/vehicle pairs are held for review rather than paid out.
- A private, service-role-only payout request routine. It verifies the approved driver, checks unresolved finance alerts and computes the available driver balance from the ledger. It reserves a single active payout request per driver and stores only the provider recipient code, not raw bank account details.
- Direct table access for anon/authenticated is revoked; the service role is the only application role with read access to the private financial tables. Journal batch/entry rows reject updates and deletes.

The Paystack webhook on the feature branch now explicitly retries settlement reconciliation after verified charge success and after refund aggregate reconciliation. The database triggers also invoke the same idempotent routine.

## Validation boundary

- Deno commission/refund tests, Paystack webhook type-check and PostgreSQL top-level SQL parsing are part of CI.
- A disposable PostgreSQL 17 workflow applies the migration against an **empty fixture schema** and smoke-tests the entry guards and grants without creating any user, driver, vehicle, booking, payment or payout rows.
- These checks validate migration installation and access boundaries; they do not prove a full payment lifecycle, actual provider money movement, bank payout, or a production Supabase migration.
- No live Supabase schema or Edge Function has been changed. The feature branch migration must be reviewed and exercised on an isolated staging project before it can be applied to production.
- Payout requests are a private queue foundation only. There is no driver bank onboarding screen, admin approval screen, Paystack transfer initiation, transfer verification or paid status workflow yet. Do not mark any driver payout as paid or claim that TIMOVO has collected commission.

### Admin payout review

The feature migration also adds an MFA-protected admin queue and review RPCs. The queue returns payout request ID, driver name, amount, status and review timestamps, but never exposes the provider recipient code. An admin with AAL2 MFA can approve, hold or reject a request. Every decision is recorded in an append-only financial admin audit table and the driver receives a notification. Approval is **not** a transfer; no Paystack transfer is initiated by these functions.

Payout requests in requested, approved, processing or held states reserve the driver's balance and block a second active request. Approval rechecks the ledger balance and unresolved financial alerts while locking the driver row.

### Empty-schema CI check

The PostgreSQL CI fixture includes only the minimum empty table definitions needed to install the migration. The smoke test inserts no identity, driver, vehicle, booking, payment or payout rows. It verifies function guards, direct table privacy and the service-role/admin RPC grants. This is migration/permission smoke coverage, not a live money-movement test.

### Admin workspace interface

The feature-branch Control Tower now has a driver payout review panel. It calls the MFA-protected queue and review RPCs, displays only driver name, amount, request status and reference, and provides approve/hold/reject actions with a review note. It never displays provider recipient codes or bank account data. The UI explicitly states that approval does not send a transfer. The panel reports that the ledger migration must be applied if the RPC is unavailable.

## Driver bank-account onboarding now implemented on the feature branch

A new authenticated Edge Function, `driver-payout-bank-onboarding`, supports listing active Nigerian banks, resolving a 10-digit account with Paystack, and creating a Paystack transfer-recipient reference. It requires an approved TIMOVO driver and at least one approved vehicle. The verified bank account name must match the driver's TIMOVO legal profile name before a recipient is saved.

The driver dashboard now exposes bank onboarding only after driver and vehicle approval. The account number is entered into a password-style field, sent only to the server-side function for provider verification/recipient creation, and cleared from the page afterward. The database stores the opaque recipient code, bank name/code, account holder name, last four digits and verification timestamp. It does **not** store the full account number. The recipient code and bank-account metadata have no direct anon/authenticated table access; only the service role can read them.

The payout-request RPC now checks that the recipient code supplied by the trusted server matches the driver's currently verified bank recipient and that an approved vehicle still exists. The browser cannot choose another driver's recipient or bypass the bank-verification step.

CI type-checks the bank onboarding Edge Function. This does not yet call Paystack from the deployed TIMOVO service: the function and migration are branch-only. No bank details were submitted, no provider recipient was created, and no real account was changed in this development work.

Still outstanding: secure payout-request UI/Edge Function, driver balance view, Paystack transfer initiation and verification, recipient replacement/deactivation policy, provider sandbox end-to-end tests, and a staging Supabase environment. No transfer is sent by bank onboarding or admin approval.

### Driver balance and payout request

The feature branch now also includes a server-only `driver-payout-request` Edge Function and a driver dashboard panel. It displays the server-calculated available NGN balance from posted driver-payable ledger entries less active payout reservations. A driver can submit a payout amount for admin review; the server derives the driver identity from the verified session and obtains that driver's recipient code from the private bank-account table. The caller cannot provide another driver's ID or a recipient code.

The request is recorded through the service-role-only database routine, which independently rechecks the approved driver, approved vehicle, verified bank recipient, unresolved finance alerts, idempotency and available balance. The interface clearly states that this creates a review request only. It does not send a transfer. No minimum payout threshold has been invented; any future minimum and payout schedule must be documented and agreed before activation.

The driver balance summary now includes the five most recent payout requests with amount, status, creation time and any administrator review note. Drivers can track review progress without direct access to private payout tables or provider recipient codes.
