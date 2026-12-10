# TIMOVO Booking Cancellation and Paystack Payment Flow Review
**Date:** 2026-12-09  
**Status:** Read-only review of current source and deployed Supabase Edge Functions  
**App branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`

## Executive summary

The existing payment implementation has several useful safeguards: checkout requires an authenticated customer who owns the booking; payment is offered only after a driver accepts; amount and currency are checked again with Paystack during webhook verification; webhook signatures are validated; payment-attempt writes are performed server-side; and a unique idempotency-key constraint exists.

However, the payment and cancellation lifecycle is not complete enough to launch with real money. The most important gap is that a customer or driver can cancel an assigned booking while a payment attempt has succeeded, but the cancellation RPCs do not initiate, record or require a refund. The database has refund-related columns and statuses, but no refund execution workflow was found in the inspected public RPCs or the two deployed Edge Functions.

This is a code/schema review, not a live payment test. No payment records or personal transaction data were queried.

## 1. Existing payment architecture

### Checkout Edge Function — `trip-payment-checkout` (active v3, JWT verification enabled)

The deployed function:
1. Requires POST and checks required environment configuration.
2. Extracts the bearer token and validates it using Supabase Auth `getUser`.
3. Requires booking ID and an idempotency key.
4. Loads the booking server-side and verifies the signed-in user is its customer.
5. Allows checkout only when booking status is `accepted`, a driver is assigned, fare is present, and currency is NGN.
6. Looks for the latest pending Paystack attempt for that booking and payer; if it has a checkout URL, returns the existing URL.
7. If the pending attempt is older than 30 minutes, marks it failed as checkout expired.
8. Creates a pending payment-attempt row, then calls Paystack transaction initialization.
9. Stores the returned checkout URL and returns it to the browser.

The function derives the amount from the server-side agreed fare, not from a client-supplied amount. It converts naira to kobo and rejects amounts below NGN 100.

### Webhook Edge Function — `paystack-webhook` (active v2, JWT verification disabled)

The webhook:
1. Accepts POST only.
2. Validates Paystack's signature against the raw request body. It supports timestamped `Paystack-Signature` verification with a five-minute tolerance and a legacy `x-paystack-signature` HMAC path.
3. Processes only `charge.success` events with a reference.
4. Finds the payment attempt by provider and provider reference.
5. Calls Paystack's transaction verification endpoint.
6. Checks successful provider status, exact reference, currency and amount.
7. Conditionally changes a pending attempt to succeeded and records `paid_at`.
8. Returns success if the attempt was already marked succeeded.

This confirms that the webhook is not trusting the browser return URL as proof of payment. It does not, however, provide a complete ledger, refund, settlement or reconciliation system.

## 2. Payment database structure

The `trip_payment_attempts` table contains:
- booking and payer references;
- provider and provider reference;
- idempotency key;
- amount and currency;
- status;
- amount refunded;
- failure code;
- created/updated timestamps;
- paid/refunded timestamps;
- checkout URL.

Constraints include:
- booking FK with ON DELETE RESTRICT;
- payer FK with ON DELETE RESTRICT;
- unique idempotency key;
- NGN-only currency;
- amount at least NGN 100;
- refunded amount between zero and the attempt amount;
- statuses: `created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, `refunded`.

The table has a customer SELECT policy limited to `payer_id=auth.uid()`. The inspected policies do not grant customers direct INSERT/UPDATE/DELETE; the Edge Functions use the service role for payment writes.

No unique constraint on `(provider, provider_reference)` was found in the inspected constraints. The reference is generated randomly, but database-level uniqueness should still be considered.

## 3. High-priority findings

### PAY-01 — Paid booking can be cancelled without refund handling (critical)

The customer and driver cancellation RPCs allow cancellation of assigned bookings in `accepted` or `arrived` status. They update booking status, cancellation metadata and pending offers. They do not inspect `trip_payment_attempts`, check whether money has been collected, call a refund provider API, create a refund record, or block cancellation pending a refund decision.

The checkout function allows payment while the booking is accepted. Therefore, a customer can pay and then the customer or driver can cancel before pickup. No automatic refund workflow was found in the deployed functions or inspected public RPCs.

**Required design:** cancellation must enter a controlled payment-aware state machine. If no payment succeeded, cancellation can complete normally. If payment succeeded, cancellation must create a durable refund request, call the provider through a secure server-side process, verify the provider's refund result, record the amount/reference/status, and notify both parties. Never mark a refund successful merely because a request was sent. Partial refunds, provider failure, disputes and support escalation need explicit handling.

### PAY-02 — Checkout idempotency is incomplete under concurrent/repeated requests (high)

The browser generates a fresh random idempotency key for each checkout click. The database enforces uniqueness for a key, and Paystack receives the same key, but the Edge Function does not first look up an existing attempt by that key. It instead checks for a pending attempt, then inserts a new row. Two concurrent requests can both pass the pending-attempt lookup before either inserts. Because the UI generates a new key per invocation, a double tap or concurrent tab can create separate attempts and potentially separate Paystack checkouts.

**Required design:** use a stable booking-scoped checkout intent/idempotency key, enforce a database uniqueness rule for the active checkout intent, and make attempt creation atomic (for example through a narrowly scoped server-side RPC/transaction). Return the same existing attempt for retries. Test parallel requests and webhook retries in isolation.

### PAY-03 — Checkout does not block a second payment after an earlier success (high)

The checkout Edge Function checks for an existing pending attempt but does not check for an already succeeded payment attempt for the booking and payer. The browser's UI uses only the newest attempt per booking to decide whether to show the payment button. A newer failed/cancelled attempt can mask an older succeeded attempt in that UI map. Server-side checkout must be authoritative and refuse a second full payment when the booking already has a successful payment, unless a separately designed additional-charge flow is approved.

### PAY-04 — Payment success is not represented on the booking itself (medium/high)

The webhook marks only the payment-attempt row as succeeded. The bookings table has no payment status or paid-at field, and the reviewed code has no canonical booking-payment summary RPC. The customer UI infers payment from the latest payment attempt. This can make booking state and payment state diverge, and it complicates support, cancellations, driver settlement and reconciliation.

**Required design:** create a canonical payment state derived from immutable payment/refund events or a carefully maintained booking-payment aggregate. Do not add a simple mutable boolean without a clear transaction/ledger model.

## 4. Additional payment safeguards to complete

- Add a unique constraint/index for provider + provider reference after checking existing data in an isolated restored copy.
- Validate Paystack transaction customer identity and booking metadata where available, in addition to signature/reference/amount/currency.
- Persist provider event IDs or a webhook inbox to make event processing auditable and resilient to retries/out-of-order events.
- Handle concurrent webhook deliveries safely with row locks or a single atomic conditional transition and verify affected-row count.
- Add reconciliation for pending attempts, successful provider charges not recorded locally, duplicate events, failed refunds and provider outages.
- Keep secret keys only in Edge Function secrets; never expose them in the browser.
- Define who pays provider fees, whether fares include them, driver payout timing, platform commission and dispute handling before enabling real payments.
- Test all amounts and currency conversions using synthetic data and Paystack test mode before any live key is used.

## 5. Cancellation workflow findings

### Customer cancellation
- Pending unassigned bookings: customer ownership is checked; reason must be 5–300 characters; booking is locked; booking is marked cancelled; pending offers are rejected.
- Assigned bookings: customer ownership is checked; only accepted/arrived trips can be cancelled; booking is locked; cancellation metadata is written; pending offers are rejected.
- Customer cannot use this RPC after trip start.

### Driver cancellation
- Driver identity must match assigned driver; only accepted/arrived trips can be cancelled; booking is locked; cancellation metadata is written; pending offers are rejected.
- Driver cannot use this RPC after trip start.

### Not yet resolved
- No payment-aware refund path.
- No documented cancellation-fee/no-show policy.
- No visible passenger/driver appeal or support resolution flow in the reviewed cancellation handlers.
- The functions do not explicitly restore driver availability. Confirm whether drivers are expected to manually go online again after cancellation; do not assume a defect without checking product intent and the full availability workflow.
- No tested compensation/reassignment flow after a driver cancels.

## 6. Front-end findings

- Customer UI only shows a Pay button for an accepted booking if the latest payment attempt is not succeeded.
- It displays “Payment received” only when the latest attempt is succeeded.
- It displays pending status when the latest attempt is pending.
- It does not show refund status or cancellation/refund progress.
- The browser return message explicitly tells the user that a return from Paystack does not prove payment; the webhook must verify it.
- Customer and driver cancellation controls are available for accepted/arrived bookings.
- The browser uses a fresh random idempotency key for every checkout invocation.

## 7. Recommended release gates

1. Complete full database, Auth and Storage backups and verify an isolated restore.
2. Build a synthetic isolated environment with no real money and no production customer data.
3. Model payment, cancellation and refund states together; define the source of truth and allowed transitions.
4. Implement stable idempotency and atomic checkout attempt creation.
5. Prevent repeat successful payment for the same booking.
6. Implement refund request, provider verification, durable refund events and reconciliation.
7. Add booking-level payment summary and customer/driver support visibility.
8. Test duplicate clicks, concurrent checkouts, webhook retries, out-of-order events, cancel-before-pay, cancel-after-pay, provider outage, partial refund and full refund.
9. Verify all payment and cancellation functions against passenger, driver, admin and anonymous identities.
10. Obtain separate explicit approval before production migration, deployment or live payment activation.

## 8. Scope and no-change record

- Inspected deployed Edge Function source for `trip-payment-checkout` and `paystack-webhook`.
- Inspected database table columns, constraints, RLS policies and cancellation RPC definitions.
- Inspected the app's payment and cancellation UI handlers on `feature/timovo-live-trip-map`.
- No payment rows or transaction/customer details were queried.
- No live payment was initiated.
- No refund was initiated.
- No database writes, migrations, secret changes, code edits or deployments were performed.
- No real-world payment or cancellation behavior was tested.
