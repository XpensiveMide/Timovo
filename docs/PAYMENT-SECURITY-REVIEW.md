# TIMOVO Payment Security Review

Review date: 2026-12-07

Scope: read-only inspection of the currently deployed Supabase Edge Function source and the production PostgreSQL schema. No payment was initiated. No database migration, function deployment, secret read, or production data change was performed.

## Existing safeguards confirmed

### Checkout function
- `trip-payment-checkout` is ACTIVE (version 3) and requires a valid JWT.
- It verifies the bearer token with Supabase Auth.
- It loads the booking server-side and checks that the signed-in user is the booking's customer.
- It requires an assigned driver, booking status `accepted`, an agreed fare, and NGN currency.
- It derives the payment amount from `bookings.agreed_fare`; the request body cannot supply an amount.
- It creates a unique provider reference and sends an idempotency key to Paystack.
- It refuses fares below NGN 100 (10,000 kobo).

### Webhook function
- `paystack-webhook` is ACTIVE (version 2), with JWT verification disabled as expected for a provider webhook.
- It validates a webhook HMAC before parsing the event.
- For `charge.success`, it looks up the known payment reference and requires a pending attempt.
- It independently calls Paystack's transaction verification endpoint.
- It checks provider transaction success, exact reference, currency, and amount before marking the attempt succeeded.
- Repeated delivery after success returns an already-processed response.

### Database
- `trip_payment_attempts.idempotency_key` is unique.
- `(provider, provider_reference)` is unique when both values are present.
- Amount, NGN currency, status, and refund bounds have database constraints.
- Payment attempts reference a booking and payer with restrictive foreign-key deletion rules.
- Booking records have a protection trigger; authenticated direct booking changes are blocked unless the authorized offer path sets the transaction-local `timovo.accept_offer` flag.

## Risks / work remaining

1. **Concurrent checkout race:** the checkout function performs a read for an existing pending attempt and then inserts a new attempt. Those steps are not atomic. Two simultaneous requests can both observe no pending attempt. The unique idempotency key protects reuse of the same key, but does not prevent two different keys from creating two pending attempts for one booking. A database-enforced one-active-attempt-per-booking rule or a transactional RPC/lock is needed before live payments.

2. **Idempotency retry handling:** when an insert collides with an existing idempotency key, the function currently returns a generic creation error instead of loading and safely returning the original attempt. Retry behavior should be made deterministic.

3. **Webhook configuration:** the newer timestamped signature path is only accepted when `PAYSTACK_WEBHOOK_SECRET` is configured. The code has a legacy signature fallback using `PAYSTACK_SECRET_KEY`. The deployed secret configuration was not read, so the active signature mode is unconfirmed. Confirm against Paystack's current webhook documentation and a signed test event before production payments.

4. **Webhook transaction context:** the webhook verifies amount/reference/currency and Paystack success, but the inspected code does not additionally compare verified transaction payer/email or metadata booking identity against the stored attempt. Add appropriate cross-checks where the provider response reliably supplies them.

5. **Booking/payment state coupling:** the webhook marks the payment attempt succeeded. The inspected code does not update a booking payment-state column (none was present in the inspected `bookings` columns). Confirm how the application displays and enforces paid status so a successful payment cannot be treated as unpaid or vice versa.

6. **No end-to-end test:** no Paystack test transaction or webhook replay was executed. The existing test plan must include duplicate concurrent checkout requests, retry with the same idempotency key, delayed/duplicate webhook delivery, wrong amount/currency/reference, and failed verification API calls.

## Release decision

**Payments are not approved for live launch yet.** Keep Paystack in test mode and do not enable live payment credentials until the concurrency/idempotency design is fixed, webhook signature configuration is confirmed, end-to-end tests pass, and a recoverable database backup/restore process has been demonstrated.

## Change record

Read-only review only. Production database and deployed functions were not modified. No live or test charge was made.
