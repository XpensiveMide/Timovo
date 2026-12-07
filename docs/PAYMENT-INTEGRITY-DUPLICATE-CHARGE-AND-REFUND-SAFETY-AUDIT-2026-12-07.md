# Payment integrity, duplicate-charge, and refund-safety audit

**Date:** 2026-12-07  
**Scope:** Read-only review of the current payment-attempt schema, indexes, RLS, and previously inspected Paystack Edge Function behavior.  
**Change status:** Documentation only. No payment was initiated, no transaction records were changed, and no SQL or Edge Function was deployed.

## Executive decision

**NO-GO for public live payments until the payment lifecycle is made atomic, idempotent, and independently reconciled.** A successful Cloudflare deployment or a successful payment-provider redirect is not proof that TIMOVO has safely recorded a payment.

## Verified database structure

The current `trip_payment_attempts` table stores booking, payer, provider, provider reference, idempotency key, amount, currency, status, refund amount, failure code, timestamps, and checkout URL.

Verified indexes include:
- Unique idempotency key.
- Unique non-null provider + provider reference pair.
- Booking + created-at lookup index.
- Primary key on payment attempt ID.

RLS currently provides authenticated customers a SELECT policy for their own attempts based on `payer_id = auth.uid()`. The audit did not find a customer-facing INSERT policy in the returned policy set; payment creation is intended to occur through trusted server-side functions, not direct browser inserts.

## Previously verified Edge Function behavior and risks

The current checkout function:
- Requires an authenticated passenger and an eligible accepted booking with an assigned driver and agreed fare.
- Uses NGN and creates a payment attempt before requesting checkout from Paystack.
- Reuses or changes prior attempt state based on age; an attempt older than 30 minutes may be marked failed before a new attempt is created.
- Can leave an attempt pending if the provider request times out.
- Does not check every checkout URL/state update result before returning.

The webhook:
- Is configured with JWT verification disabled, which can be appropriate for provider webhooks only when provider signature verification is correctly enforced.
- Verifies a timestamped HMAC-SHA512 signature and calls Paystack verification.
- Updates the payment attempt to success, but the reviewed flow does not establish a durable webhook inbox, an atomic booking-level payment finalization, or proof that exactly one canonical booking payment is recorded.
- Does not establish that the affected-row count was checked after the update.

These behaviors create important edge cases: a provider may have accepted a charge even when TIMOVO timed out; a retry could create another charge; an old pending attempt could be marked failed while a provider-side payment is actually successful; duplicate or out-of-order webhook delivery could cause inconsistent local state.

## Required financial protections

### P0 — One canonical payment outcome per booking

A booking must have a single authoritative payment state and a defined rule for whether it can be paid once, partially refunded, or fully refunded. Payment attempt success must not independently mean that the booking is financially settled.

**Required design:** finalize payment and booking payment state in one database transaction, protected by a booking-level lock and unique constraints. Reject a second successful charge for the same payable obligation unless the product explicitly supports installments or separately itemized charges.

### P0 — Idempotent checkout and safe timeout recovery

A timeout is an unknown outcome, not a failed payment. Never mark an attempt failed solely because the browser or server did not receive a timely response.

**Required design:** reuse a stable idempotency key for the same checkout intent; query the provider using the existing reference before creating a replacement; keep an explicit `unknown/reconciliation_required` state; only create a new attempt after provider state is authoritatively resolved or the provider confirms no charge occurred.

### P0 — Durable webhook inbox and replay protection

Provider webhooks may be retried, delayed, duplicated, or arrive out of order.

**Required design:** validate signature over the exact raw request body, persist a unique provider event/reference in a durable inbox, acknowledge only after durable receipt, and process each event idempotently. Re-verify the transaction with Paystack server-to-server and compare provider reference, expected amount, currency, payer, and booking. Use monotonic state transitions so a late pending/failed event cannot overwrite a verified successful payment or refund.

### P0 — Refunds must be provider-confirmed and reconciled

A local cancellation is not a refund. A refund request is not a completed refund.

**Required design:** create a durable refund record with unique idempotency key, amount, reason, initiator, provider reference, state, and timestamps. Enforce cumulative refunds not exceeding the captured amount. Reconcile provider status before declaring a refund completed. Never tell a passenger money has been returned until provider confirmation supports that statement.

### P1 — Payment state must not be controlled by client input

The browser must not set paid/refunded status, amount, currency, provider reference, driver payout, or platform commission. The trusted backend must derive the payable amount from the accepted booking fare and server-held configuration.

### P1 — Driver earnings and platform revenue require a ledger

Do not calculate balances from mutable booking fields alone. Keep immutable ledger entries for captured fare, platform fee, driver payable amount, refunds, reversals, and adjustments. Define when driver earnings become available (for example, after completed trip and payment reconciliation) and prevent duplicate payout instructions.

### P1 — Reconciliation and operations

A scheduled reconciliation process should compare local attempts and refunds with provider transactions. It must surface unknown outcomes, amount/currency mismatches, duplicate successful charges, orphan provider transactions, and refunds pending beyond the provider's expected window. A human support path is required for disputed or unresolved money movement.

## Required test cases before enabling real payments

1. Two simultaneous checkout requests for one booking.
2. Client refresh and repeated button taps.
3. Provider accepts charge but checkout HTTP response times out.
4. Provider rejects charge.
5. Duplicate webhook event.
6. Webhook arrives before checkout response.
7. Webhook arrives out of order.
8. Wrong amount, currency, payer, or provider reference.
9. Provider says success but local database transaction fails.
10. Refund requested twice concurrently.
11. Partial refund followed by another refund.
12. Cancellation racing with payment finalization.
13. Trip safety exit while payment is pending or captured.
14. Driver cancellation and passenger cancellation with each payment state.
15. Reconciliation discovers a provider-side charge missing locally.

Tests must assert both database state and provider sandbox state. Do not use live money for test cases.

## Safe implementation sequence

1. Complete trusted database and Storage backup and prove restoration to a disposable environment.
2. Recover exact migration source/history; do not invent migrations from names or current schema alone.
3. Implement payment finalization and refund state machines in staging with transactional locks and idempotency.
4. Add durable webhook inbox, replay protection, provider re-verification, and reconciliation.
5. Add an immutable financial ledger and explicit driver payout workflow before enabling payouts.
6. Run concurrency, timeout, replay, refund, cancellation, and safety-exit tests against provider sandbox.
7. Obtain independent review and explicit owner approval before any production migration or live payment activation.

## Explicit non-changes

- No live or sandbox payment was initiated in this audit.
- No payment attempt or booking record was modified.
- No provider secret or credential was read or disclosed.
- No SQL, Edge Function, webhook, or production setting was changed.
- No deployment or launch occurred.

## Launch gate

**Real payments remain disabled until duplicate-charge prevention, canonical payment finalization, refund confirmation, and provider reconciliation are implemented and tested.**