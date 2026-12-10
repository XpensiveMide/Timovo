# TIMOVO — live Paystack checkout, webhook and financial-integrity audit

**Date:** 7 December 2026  
**Status:** Read-only code/schema audit; no test charges, refunds, production writes or deployment

## Executive summary

TIMOVO has an active Paystack checkout Edge Function and webhook, plus a `trip_payment_attempts` table. The foundation is promising: checkout derives the amount from the accepted booking, requires the signed-in booking customer, stores a unique provider reference and idempotency key, and the webhook validates Paystack's signature and independently verifies transaction status, reference, currency and amount.

However, this is not yet a complete production financial system. The inspected flow does not provide a booking-level atomic payment finalization/paid state, durable ledger, driver earnings/commission/payout records, or a refund workflow. Concurrent checkout attempts and webhook races need stronger database-level serialization and idempotency. Do not accept live payments until those gaps are closed and tested.

## Verified implementation

### Checkout Edge Function

Live function: `trip-payment-checkout`, active, JWT verification enabled.

- Authenticates the bearer token using Supabase Auth `getUser`.
- Reads the booking from the database using the service client and checks the caller is the booking customer.
- Requires booking status `accepted`, assigned driver, a non-empty agreed fare and NGN currency.
- Calculates payment amount from `bookings.agreed_fare`, not a client-supplied amount.
- Rejects amounts below 100 NGN (10,000 kobo) and unsafe integer kobo amounts.
- Creates a random TIMOVO provider reference and a pending `trip_payment_attempts` row.
- Sends the client idempotency key to Paystack's initialize request.
- Reuses the newest pending attempt when a checkout URL already exists.
- Marks a pending attempt failed if provider initialization fails.
- Returns a Paystack authorization URL.

### Paystack webhook

Live function: `paystack-webhook`, active, JWT verification disabled as expected for a provider webhook.

- Reads the raw request body and validates HMAC-SHA512 signature.
- Supports a timestamped signature format with a five-minute freshness check.
- Also accepts a legacy signature header calculated with the Paystack secret; that fallback has no timestamp/replay protection.
- Handles `charge.success` only.
- Finds the matching payment attempt by provider and reference.
- Independently calls Paystack transaction verification.
- Checks provider transaction status, exact reference, currency and expected amount.
- Updates the attempt from pending to succeeded using a conditional status filter.

### Payment table

`trip_payment_attempts` includes:
- Booking, payer, provider and provider reference.
- Idempotency key, amount, currency and status.
- Amount refunded, failure code, created/updated timestamps.
- Paid/refunded timestamps and checkout URL.

Indexes include:
- Unique primary key.
- Globally unique idempotency key.
- Unique provider/reference pair when populated.
- Booking/created-time lookup index.

RLS policy observed: authenticated payer can SELECT their own attempts. No authenticated INSERT/UPDATE policy was returned in the policy inventory, consistent with writes being handled by privileged server functions.

## Gaps and failure modes requiring remediation

### 1. Concurrent checkout creation

The Edge Function checks for an existing pending attempt and then inserts a new row. Those steps are not one atomic database operation. Two simultaneous requests can both observe no pending attempt and create separate attempts because the schema has no verified unique constraint enforcing one active pending payment per booking/payer.

The unique idempotency key protects reuse of the exact same key, but the browser generates a new random key for each checkout click. This is not enough to prevent two different keys racing for the same booking.

**Required:** one server-side RPC/transaction that locks the booking and creates or returns the single active payment attempt. Enforce the active-attempt invariant in the database. Use a stable idempotency key per booking/payment intent, not a fresh key per click.

### 2. Checkout URL persistence failure

After Paystack initialization, the function updates `checkout_url` but does not check whether that database update succeeded before returning the authorization URL. If persistence fails, the customer can be sent to checkout while a later retry finds a pending row with no URL and blocks retries for up to 30 minutes.

**Required:** treat checkout URL persistence failure as a failed initialization and reconcile with Paystack before allowing another attempt. Never create an untracked charge.

### 3. Webhook race and acknowledgement

Two identical webhook deliveries can both read the same attempt as pending and both verify the transaction. The conditional update prevents a second state transition, but the function does not inspect the affected-row count. It can return HTTP 200 even when another request won the update or when the update matched zero rows without a database error.

**Required:** move finalization into a database transaction/RPC that locks the attempt, checks status, verifies all immutable fields, and atomically writes payment success plus ledger entries. Return a deterministic already-processed response only after confirming the final state.

### 4. Legacy webhook signature fallback

The webhook accepts the legacy `x-paystack-signature` header when the newer timestamped signature is absent. The legacy HMAC is valid authentication but does not provide the same freshness/replay defence.

**Required:** confirm the exact Paystack webhook signature contract for this configured account and endpoint. Prefer the current timestamped format where supported, enforce a narrow time window, and use durable event/reference idempotency. Do not remove a compatibility path until provider delivery format has been verified.

### 5. No canonical booking paid state

The webhook updates `trip_payment_attempts.status` but does not atomically update a canonical payment state on the booking or a booking-payment relation. The frontend reads attempts and displays a paid message if an attempt is succeeded. This is not a durable, transactionally linked booking financial state.

**Required:** a single database transaction should finalize the attempt, create a ledger posting, and update the booking's payment state. Enforce one successful collection per booking unless an explicitly approved split/partial payment model is introduced.

### 6. No ledger, earnings, commission or payout accounting

The inspected schema contains no verified append-only ledger, driver payable balance, platform commission record, settlement batch, or payout reconciliation table. A payment attempt is not an accounting ledger.

**Required:** record immutable double-entry postings for gross customer payment, platform fee/commission, driver payable, refunds, reversals and adjustments. Define commission transparently before collecting money. Track payout status and provider references separately. Never calculate driver earnings from mutable booking fields alone.

### 7. No refund execution and reconciliation

The inspected frontend and active Edge Functions do not demonstrate a refund initiation or provider-confirmed refund workflow. `amount_refunded` and `refunded_at` columns alone do not execute or prove a refund.

**Required:** refunds must be initiated server-side with an idempotency key, tied to a successful original provider transaction, capped by remaining refundable balance, and confirmed against Paystack before the ledger is reversed. Support partial refunds, duplicate webhook delivery, failed/pending refunds, chargebacks and reconciliation. Do not tell a user a refund is complete until provider confirmation is recorded.

### 8. Booking cancellation/payment race

The checkout function checks booking status before creating the attempt, but no lock spans booking status validation, attempt creation and provider initialization. A booking may be cancelled while checkout is starting or while Paystack is processing payment.

**Required:** define a financial state machine for booking/payment/cancellation. On a payment success after cancellation, automatically create a reconciliation case and refund/hold decision; do not silently mark the trip as paid or dispatch a driver. Prevent starting checkout for cancelled/completed trips.

### 9. Amount representation and provider metadata

The current function converts numeric naira to JavaScript Number, multiplies by 100 and rounds. It validates safe integer kobo and uses provider verification for exact amount/currency. This is a reasonable guard but money should be represented and compared as integer minor units or exact decimal arithmetic consistently across the system.

**Required:** persist canonical integer kobo and currency for each payment intent. Treat amount, payer, booking, provider reference and currency as immutable after initialization. Verify provider customer identity where supported, metadata and account/merchant identity, and reject mismatches.

### 10. Operational monitoring and reconciliation

No verified scheduled reconciliation process was found. Webhook delivery alone is not sufficient: webhooks can be delayed, retried, misconfigured or temporarily unavailable.

**Required:** a restricted scheduled reconciliation job should compare stale pending attempts with Paystack verification, identify orphaned successful charges, mismatched amounts and missing ledger postings, and create actionable operator cases. It must never mark a payment successful based only on a browser redirect.

## Recommended financial state model

Use distinct states rather than overloading a single status:

- Payment intent: `created`, `initializing`, `pending`, `succeeded`, `failed`, `expired`, `cancelled`, `reconciliation_required`.
- Refund: `requested`, `processing`, `succeeded`, `failed`, `reconciliation_required`.
- Booking payment: `unpaid`, `paid`, `partially_refunded`, `refunded`, `disputed`.
- Payout: `not_eligible`, `payable`, `processing`, `paid`, `failed`, `held`.

Every state transition should have server-side authorization, a timestamp, a provider reference where relevant, an idempotency key and an append-only audit record.

## Required acceptance tests

1. Two simultaneous checkout requests for the same booking create only one active payment intent.
2. Retrying with the same idempotency key returns the same intent and does not initialize a second provider charge.
3. A different idempotency key cannot bypass the one-active-intent invariant.
4. Client-supplied amount, currency, payer or booking metadata cannot change the server-derived payment.
5. A failed checkout URL database write does not leave an orphaned usable provider checkout.
6. Duplicate and concurrent success webhooks produce exactly one success transition and one ledger posting.
7. Invalid signature, stale timestamp, unknown reference, wrong amount, wrong currency and wrong provider status are rejected.
8. A browser return URL never marks a payment successful.
9. Payment success and booking cancellation racing are reconciled safely.
10. A cancelled or completed booking cannot start a new checkout.
11. Full and partial refunds are idempotent and confirmed by Paystack before accounting is reversed.
12. Driver payable, platform commission and refund totals reconcile exactly to gross collections.
13. Provider outages and missing webhooks are recovered by a reconciliation process.
14. Admin adjustments require reason, authorization and immutable audit trail.

## Free-first order

1. Keep live collections disabled until the release gates are satisfied.
2. Recover authoritative migrations and perform tested database/Storage backups.
3. Implement atomic payment-intent creation and success finalization in staging.
4. Add immutable ledger and refund state machine.
5. Add provider reconciliation and operator exception handling.
6. Run Paystack test-mode end-to-end tests, including concurrency and duplicate delivery.
7. Independently review financial controls before any live charge is enabled.

## Release decision

**NO-GO for live payments and public launch.** The active checkout and webhook are a useful foundation, but no complete ledger, driver payout/commission accounting, refund workflow or atomic booking-payment finalization was verified. Concurrent checkout and webhook handling need stronger transaction guarantees.

No test charge, refund, production write, Edge Function deployment, secret access/change, schema migration or live account modification was performed during this audit.
