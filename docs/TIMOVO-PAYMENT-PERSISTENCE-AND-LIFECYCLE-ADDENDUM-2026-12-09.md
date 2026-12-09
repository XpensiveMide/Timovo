# TIMOVO Payment Persistence and Lifecycle Addendum — 2026-12-09

This addendum extends `TIMOVO-PAYMENT-EDGE-FUNCTION-STATIC-REVIEW-2026-12-09.md` with read-only schema findings from the live database.

## Live payment schema findings

The live `public.trip_payment_attempts` table contains:
- Booking and payer references.
- Provider and provider reference.
- Globally unique idempotency key.
- Amount and NGN currency.
- Status, refunded amount, failure code.
- Created/updated/paid/refunded timestamps.
- Checkout URL.

The status constraint permits:
`created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, `refunded`.

The table also has:
- A unique idempotency-key index.
- A unique partial index on (provider, provider_reference) when both values are present.
- An index on (booking_id, created_at DESC).
- A nonnegative refunded-amount constraint that prevents refunded amount exceeding the original amount.
- A booking FK with ON DELETE RESTRICT and payer FK with ON DELETE RESTRICT.
- A currency constraint currently limited to NGN.

## Important lifecycle mismatch

The deployed webhook source currently handles `charge.success` and transitions the payment attempt from pending to succeeded. It does not implement refund or partial-refund events, even though the database status model includes `partially_refunded` and `refunded` states plus refund amount/timestamp fields.

The `bookings` table has no payment-status column in the current live schema. Therefore, the payment attempt can record a successful charge, but there is no separate booking-level paid state in this schema. Do not interpret a browser return URL or a payment-attempt row alone as a complete trip-payment lifecycle.

## Required future lifecycle design

Before enabling live collection:
1. Define whether payment is mandatory for every service or only selected services.
2. Define exactly when funds are captured, held, released, refunded, or disputed.
3. Define how a verified successful payment is associated with the booking without relying on browser redirects.
4. Define how refunds and partial refunds are verified with Paystack and reflected atomically in the payment record.
5. Define reconciliation for webhook delays, duplicate events, network failures and manual support cases.
6. Preserve immutable provider references and auditable state transitions.
7. Test all transitions with Paystack test mode in a separate project before production.

## No changes

This was a read-only schema review. No SQL, function, payment attempt, booking, secret, or deployment was changed.
