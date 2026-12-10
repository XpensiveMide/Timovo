# TIMOVO Payment Integration Follow-up Review — 2026-12-10

## Scope and safety
This is a read-only review of the live payment-attempt schema, the feature-branch browser integration, and the previously retrieved deployed payment Edge Function sources. No SQL writes, payment requests, deployments, secret reads, or production changes were made. The production database and existing user/driver/vehicle/booking records remain untouched.

## New verified database findings
The live `public.trip_payment_attempts` table has:
- A globally unique, non-null `idempotency_key`.
- A partial unique index on `(provider, provider_reference)` when both values are non-null.
- A booking-created index on `(booking_id, created_at DESC)`.
- A status check allowing `created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, and `refunded`.
- NGN-only currency and a minimum amount of ₦100.
- Foreign keys to the booking and payer account, with deletes restricted.

These constraints are useful protections. The global idempotency uniqueness means the checkout function must treat a key collision as a retry only when the existing attempt belongs to the same payer, booking, provider and intended amount. A collision with a different context must fail closed; it must never return another user's or another booking's checkout URL.

## Browser integration findings
The feature-branch `index.html`:
1. Invokes `trip-payment-checkout` with the booking ID and a fresh `crypto.randomUUID()` idempotency key.
2. Redirects to the returned Paystack authorization URL.
3. Reads the customer's payment attempts ordered newest-first and displays the newest attempt per booking.
4. Displays “Payment received” only for a `succeeded` attempt; a `pending` attempt is labelled awaiting confirmation.
5. Shows the payment button only while the booking status is `accepted` and the latest attempt is not `succeeded`.

No client-side Paystack redirect verification or `trxref` / transaction-reference callback handler was found in this page. That is not inherently unsafe because the webhook/server-side verification must remain authoritative; however, the return experience should refresh the booking's server-confirmed payment state and clearly tell the customer that a redirect is not proof of payment.

The browser displays only a narrow subset of payment states. `failed`, `cancelled`, `partially_refunded`, and `refunded` do not currently receive explicit customer-facing explanations in the inspected booking card. The UI also uses the newest attempt per booking, so the backend must ensure old attempts cannot mask a later confirmed state and should expose a safe server-derived aggregate/payment summary if multiple attempts are permitted.

## Required test gates before any payment code is changed
- Idempotency: same key + same payer/booking/amount returns the same attempt safely; same key with a different payer, booking or amount is rejected.
- Concurrency: two simultaneous webhook deliveries for one reference produce one state transition and a deterministic already-processed response.
- Amount/currency: mismatched amount, currency, booking, payer, reference, or provider verification result never marks an attempt paid.
- Persistence: failure to save the Paystack authorization URL is reported and recoverable; no orphan checkout is silently presented as a successful setup.
- Webhook lifecycle: charge success, failed, abandoned/cancelled, expired, duplicate, delayed, refund and partial refund events are reconciled without trusting the browser redirect.
- Return UX: success, cancellation, timeout and browser-back flows refresh status from TIMOVO's server; a return query parameter alone never changes payment state.
- Booking lifecycle: define whether payment is due before pickup, whether a trip may start before payment, what happens after cancellation, and how disputes/refunds are handled.
- Access control: a customer can read only their own payment attempts; drivers and other customers cannot see payment references or checkout URLs.

## Current recommendation
Do not deploy a payment change yet. First complete a restorable backup and obtain a genuinely isolated test database. Then implement and test the server-side idempotency and atomic webhook transition, followed by the customer return/status experience. Never test by charging a real customer or using the live Paystack account.

## Explicit non-actions
No migration was applied. No policy or grant was changed. No Edge Function was deployed. No payment was initiated. No secret value was retrieved or recorded. No production deployment or branch merge was performed.
