# TIMOVO Payment, Cancellation and Refund Safety Review — 2026-12-09

## Scope and method

Read-only review of the active Supabase Edge Function source for `trip-payment-checkout` and `paystack-webhook`, public-schema payment/booking columns, constraints, RLS, triggers, cancellation RPCs, and the customer booking-history UI on `feature/timovo-live-trip-map`.

No payment was initiated. No test charge, refund, provider request, schema change, source change, secret read, user-data change, or production deployment was performed. This is a static review, not a live Paystack integration test or penetration test.

## Current payment architecture

- Customer starts payment from an accepted booking.
- The checkout Edge Function verifies the caller's JWT and confirms the booking belongs to that customer.
- The server reads the agreed fare from the booking, uses NGN, creates a payment-attempt row, and initializes Paystack checkout.
- The Paystack webhook verifies a signature, then calls Paystack's transaction verification endpoint before marking the attempt succeeded.
- The customer UI reads payment-attempt rows and displays the latest attempt status for each booking.

## Positive controls confirmed

1. **Caller authentication and booking ownership:** checkout requires a valid Supabase user session and checks `booking.customer_id` against the authenticated user.
2. **Server-calculated amount:** checkout obtains the amount from `bookings.agreed_fare`; it does not accept a client-supplied amount.
3. **Payment state gate:** checkout only starts for an assigned booking in `accepted` status, with an agreed fare and NGN currency.
4. **Paystack verification:** webhook verifies the provider transaction rather than trusting the event body alone. It checks successful transaction status, exact reference, currency and amount.
5. **Webhook replay handling:** a previously succeeded attempt is acknowledged as already processed.
6. **Payment-row visibility:** payment attempts have RLS SELECT limited to the payer. The authenticated role has SELECT only on this table; no direct client write grant was found.
7. **Database constraints:** payment rows require NGN, a minimum amount, bounded refunded amount (0 through amount), an allowed status, a unique idempotency key, and a booking foreign key with ON DELETE RESTRICT.
8. **Secret handling:** Paystack secret is read from Edge Function environment variables, not embedded in the front-end source.

## Findings and risks

### P0 — Paid assigned trips can be cancelled without a refund decision

All three cancellation RPCs (customer pending cancellation, customer assigned cancellation, driver assigned cancellation) update booking status and cancellation metadata. The customer/driver assigned cancellation functions permit cancellation in accepted or arrived status but do not inspect `trip_payment_attempts` before cancelling.

A successful payment attempt therefore does not block cancellation or trigger a refund request. The payment attempt may remain `succeeded` while the booking becomes `cancelled`.

**Required:** A server-side cancellation/payment state machine must lock the booking and relevant payment rows, then determine whether the trip is unpaid, paid, partially refunded, or refunded. If paid, create a durable refund request and expose a clear `refund_pending` state; do not claim money has been returned until Paystack confirms it. Preserve a cancellation even if the refund provider is temporarily unavailable, while keeping the financial liability visible and retryable.

### P0 — No implemented refund workflow found

The payment table contains `amount_refunded` and `refunded_at`, and statuses include `partially_refunded` and `refunded`. However:
- No refund Edge Function was present in the project's listed active Edge Functions.
- No refund RPC or refund table was found in the reviewed public routines/schema.
- The Paystack webhook handles only `charge.success`; no refund event processing was found.
- No refund reference, provider refund ID, refund request status, retry state, or refund audit history is stored in the reviewed payment-attempt schema.
- The customer UI does not display refunded/partially-refunded states or a refund progress/reference.

**Required:** Add a dedicated refund ledger with immutable request and provider-event records, provider reference/ID, amount, currency, status, timestamps, failure reason, initiator, and idempotency. Use a server-side refund integration and verify provider outcomes. Never update `amount_refunded` merely because a refund request was sent.

### P0 — Checkout idempotency is not fully enforced at booking level

- The frontend creates a new random UUID idempotency key for each checkout click.
- The checkout function accepts that key and passes it to Paystack.
- The database enforces uniqueness of the idempotency key, but does not enforce one active payment attempt per booking.
- The checkout function first queries for an existing pending attempt with a checkout URL, then inserts a new attempt if none is found. Two concurrent requests can both pass the lookup and insert separate attempts because the generated keys differ.
- The function does not first look up an existing attempt by the supplied idempotency key.

**Required:** Enforce a stable server-side idempotency design: use a booking-scoped request key, look up/reuse the existing attempt by that key, and add a database-level concurrency guard for one active checkout per booking. Lock the booking/payment scope while creating an attempt. Handle provider timeouts by reconciling the existing reference before creating another charge attempt.

### P1 — Webhook payment recording is not transactionally linked to the booking

The webhook updates the payment-attempt row to `succeeded`, but does not update a canonical booking payment state or create a durable financial event/ledger entry. The booking remains in its trip lifecycle status, and the UI infers payment from the latest attempt row.

The webhook's conditional update filters by `id` and `status='pending'`, but does not inspect the number of rows updated. A concurrent duplicate webhook can race after both requests read a pending attempt. The succeeded-state replay check is helpful but does not replace atomic event processing.

**Required:** Process webhook events through one database transaction/RPC that locks the payment attempt, validates current state, records a unique provider event, updates the payment state, and records the corresponding booking financial state. Ensure duplicate and concurrent events are harmless and auditable. Persist provider transaction ID and verified metadata needed for reconciliation.

### P1 — Checkout expiry can be marked failed without checking provider state

When a pending attempt is older than 30 minutes and has no checkout URL, the checkout function marks it failed and may proceed to create another attempt. It does not first query Paystack to determine whether the earlier initialization or payment succeeded. The current code also ignores errors returned by several database update calls.

**Required:** Before expiring or replacing an attempt, reconcile the existing Paystack reference. Treat unknown provider outcomes as `reconciliation_required`, not automatically failed. Check and handle every database write result.

### P1 — Cancellation and payment state can become inconsistent

The booking cancellation functions lock the booking row, but do not lock/check its payment attempts. The payment checkout function reads the booking, then separately queries/inserts payment attempts. This leaves a race between checkout/payment success and cancellation.

**Required:** Use a consistent lock order and a shared server-side transaction for cancellation/payment state transitions. If checkout has been initialized but is not yet confirmed, cancellation must stop new checkout attempts and reconcile any in-flight provider reference before deciding the final financial state.

### P1 — UI does not communicate all payment states

The booking history displays:
- “Payment received” for `succeeded`.
- “Payment awaiting confirmation” for `pending` on active bookings.
- A pay button for accepted bookings unless the latest attempt is succeeded.

It does not render failed, cancelled, partially_refunded, refunded, or ambiguous/reconciliation-required states. It selects the latest attempt by creation time, so a newer failed attempt can obscure an older successful payment if multiple attempts exist.

**Required:** Derive a booking-level payment summary from the complete payment/refund ledger, not simply the newest attempt. Show the customer a clear status, amount, reference, refund state, and next action. A prior successful charge must never be hidden by a later failed attempt.

### P1 — Webhook signature configuration needs an explicit production check

The webhook supports a timestamped `Paystack-Signature` path when `PAYSTACK_WEBHOOK_SECRET` is configured, and a legacy `x-paystack-signature` fallback using the Paystack secret key. The code does not expose secret values, and this review did not inspect them.

**Required:** Confirm through a safe configuration checklist that the correct Paystack webhook signing configuration is set for the active environment. Test valid, invalid, stale-timestamp, replayed, and malformed signatures in a non-production test environment. Do not expose or paste secret values into chat or source control.

### P2 — Payment minimum and currency are hard-coded to NGN

Checkout converts the agreed fare to kobo and rejects amounts below ₦100. This is consistent with the current Nigeria-only payment implementation, but it is not a multi-currency or international payment system.

**Required:** Keep Nigeria launch explicitly NGN-only until separate country/currency/provider rules, settlement, fees, refunds, and compliance are designed and tested.

## Required financial state model

At minimum, keep trip lifecycle separate from financial lifecycle:

- Trip: pending, accepted, arrived, in_progress, completed, cancelled.
- Payment: not_required, unpaid, checkout_pending, paid, reconciliation_required, refund_pending, partially_refunded, refunded, payment_failed.

Use an append-only payment event/refund ledger. A booking can be cancelled while its refund remains pending; do not overload the trip status to imply money has been returned.

## Priority pre-launch work

1. **P0:** Prevent paid cancellations from silently leaving a successful charge without a refund case.
2. **P0:** Implement auditable, idempotent refunds and provider confirmation.
3. **P0:** Make checkout attempt creation concurrency-safe and booking-scoped.
4. **P1:** Make webhook processing atomic, duplicate-safe, and linked to a canonical financial state.
5. **P1:** Reconcile uncertain/expired attempts with Paystack before retrying.
6. **P1:** Show all payment and refund states; never let a newer failed attempt hide an earlier success.
7. **P1:** Verify webhook secrets and signature cases in a sandbox/test environment.
8. **P2:** Keep NGN-only scope clear until multi-country payments are separately engineered.

## Test cases required before any real customer charge

- Customer A cannot initialize payment for Customer B's booking.
- Client cannot alter amount, currency, payer, or provider reference.
- Concurrent checkout clicks for one booking produce one reusable active attempt.
- Provider timeout after initialization is reconciled before a new attempt is created.
- Invalid signature, wrong reference, wrong amount, wrong currency, non-success provider status, and stale timestamp are rejected.
- Replayed and concurrent duplicate webhooks create exactly one successful payment record.
- Successful payment followed by customer cancellation creates a refund case and never silently appears as simply cancelled/unpaid.
- Successful payment followed by driver cancellation creates the same auditable refund path.
- Refund request timeout is reconciled; no duplicate refund is issued.
- Partial refund and full refund update ledger totals correctly.
- A later failed attempt cannot hide an earlier successful payment.
- Database/provider outages leave a visible reconciliation-required state and never falsely tell a customer that payment/refund succeeded.

## Change log

- Review report only. No payment, refund, Paystack configuration, database, user data, source code, branch deployment, or production setting changed.
