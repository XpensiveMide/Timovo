# TIMOVO payment database, retry, webhook and cancellation integrity audit — 2026-12-08

## Scope and method

Read-only review of the live Supabase schema and current deployed Edge Function source for `trip-payment-checkout` and `paystack-webhook`. Inspected payment-attempt and booking columns, constraints, indexes, RLS policies, table grants, triggers, payment-related booking columns, cancellation/acceptance/status RPCs, and live payment-attempt counts.

No payment was initiated. No real transaction, refund, webhook replay, database write, migration, secret read, or production configuration change was performed.

## Executive result

**Payment launch remains NO-GO.** The live design has some valuable controls, but does not yet guarantee exactly-once payment intent creation or atomic payment-to-booking finalization.

Positive controls:
- Payment-attempt table has a unique constraint on `idempotency_key`.
- Provider reference is unique per provider when populated.
- Amount must be at least ₦100, currency is constrained to NGN, and refunded amount is constrained between zero and amount.
- Authenticated users can SELECT only their own payment attempts; no authenticated INSERT/UPDATE grant was found on this table.
- Checkout requires a verified Supabase user, booking ownership, an accepted booking, an assigned driver, an agreed fare and NGN.
- Webhook validates Paystack signature and independently calls Paystack's transaction verification endpoint to compare reference, success status, amount and currency.

Critical gaps:
1. The browser creates a new idempotency key every time checkout is invoked; the server does not retrieve an attempt by that key.
2. Concurrent checkout calls can both pass the pending-attempt lookup and create separate payment attempts with different keys/references.
3. Webhook success updates only the payment-attempt row, not a booking payment state or ledger.
4. Webhook does not re-check booking state, so a booking can be cancelled while checkout is pending and a later valid webhook can still mark the attempt succeeded.
5. Webhook's conditional UPDATE does not verify that exactly one row was updated before returning HTTP 200. Concurrent duplicate webhook deliveries can both read pending and both report success, even though only one status transition can win.
6. There is no durable webhook inbox/event table, immutable financial ledger, refund workflow, or reconciliation process visible in the reviewed schema.
7. Customer and driver cancellation RPCs do not coordinate with payment attempts or trigger a refund/void workflow.

## Live schema and controls

### `trip_payment_attempts`

Columns include:
- id, booking_id, payer_id
- provider, provider_reference, idempotency_key
- amount, currency, status
- amount_refunded, failure_code
- created_at, updated_at, paid_at, refunded_at
- checkout_url

Constraints:
- primary key on id
- foreign keys to bookings and profiles/users
- unique `idempotency_key`
- amount >= 100
- currency = 'NGN'
- amount_refunded >= 0 and <= amount
- status allow-list: created, pending, succeeded, failed, cancelled, partially_refunded, refunded

Indexes:
- booking_id + created_at descending
- unique provider + provider_reference when both are non-null
- unique idempotency_key

RLS and grants:
- RLS policy allows authenticated SELECT only when payer_id = auth.uid().
- Authenticated has SELECT on the table.
- No authenticated INSERT, UPDATE or DELETE grant was found.
- Service role and postgres have privileged table access. Keep service-role credentials exclusively server-side.

Live data count at audit time: **zero payment attempts** (zero pending, succeeded, or terminal attempts). No existing payment records were available for reconciliation.

### `bookings`

The booking table has fare, currency, status, driver, cancellation and trip lifecycle fields, but no payment_status, paid_at, payment_attempt_id, refunded amount, or ledger reference columns. Payment state is therefore not part of the booking's authoritative state model.

There is no payment-specific booking trigger.

## Checkout function review

Current deployed `trip-payment-checkout`: ACTIVE, version 3, JWT verification enabled.

Controls:
- verifies the bearer token through Supabase Auth and requires an email;
- reads the booking server-side using the service role;
- checks that the authenticated user owns the booking;
- requires status='accepted', an assigned driver, a non-null agreed fare, and NGN;
- calculates amount from the database fare, not a client-provided amount;
- creates a TIMOVO reference and a payment attempt;
- initializes Paystack with secret credentials held in Edge Function environment variables;
- stores the checkout URL on the attempt.

Gaps:
- Frontend creates `crypto.randomUUID()` every time the user invokes checkout. A tap/retry is a new key, not a retry of the same payment intent.
- Server checks for a recent pending attempt by booking and payer before using the submitted idempotency key. It does not query an existing attempt by the submitted key and return that exact attempt.
- The pending lookup and subsequent insert are separate operations without a booking/payer lock or database uniqueness constraint for one active attempt. Two concurrent calls can both observe no pending attempt and insert two rows because they use different keys.
- A unique idempotency key constraint prevents reuse of an identical key, but does not prevent two distinct keys for the same booking and payer.
- If Paystack initialization succeeds but the database update storing checkout_url fails, the attempt remains pending without a URL. A later request is blocked for up to 30 minutes rather than reliably recovering the provider checkout session by the same stable intent key.
- A client retry with the same idempotency key after a previous attempt has become failed can collide with the unique key and surface as a generic insert failure; the endpoint does not retrieve and return the prior attempt by key.

Recommended repair:
- Create a stable payment-intent idempotency key once per booking payment operation and reuse it across network retries.
- Add a unique active-attempt constraint for the intended business rule (for example, one pending/created attempt per booking and payer/provider), after reconciling any existing data.
- Use a single database RPC or transaction that locks the booking and reserves/reuses the payment attempt atomically.
- Persist provider reference and intent state before network initialization; record initialization failures and make recovery deterministic.
- Bind provider idempotency to the same stable intent key and ensure retry returns the same attempt/reference/checkout state.

## Webhook review

Current deployed `paystack-webhook`: ACTIVE, version 2, JWT verification disabled (appropriate for a provider callback that authenticates itself by signature).

Positive controls:
- validates HMAC-SHA512 signature using configured webhook secret/timestamp mode, with a legacy signature path;
- verifies timestamp freshness for the newer signature format;
- uses constant-time signature comparison;
- fetches the transaction from Paystack's verification endpoint;
- checks successful provider status, reference, currency and exact expected kobo amount;
- returns early if the attempt is already marked succeeded.

Gaps:
- The webhook selects attempt id, amount, currency and status, but does not load or lock the booking.
- It marks only `trip_payment_attempts.status='succeeded'`, sets paid_at, and clears failure_code. It does not set an authoritative booking payment state or append a ledger event.
- It does not check whether the booking is still accepted/assigned and eligible for payment at the time the webhook is finalized.
- The update is filtered by id and status='pending', but the code checks only the database error. It does not confirm that one row was actually updated. If two webhook deliveries both read pending before either update, one may update the row and the other may update zero rows yet still return HTTP 200.
- No durable webhook event/inbox table was found to deduplicate provider event IDs and preserve processing outcomes.
- No reconciliation worker or administrative mismatch queue was found.

Recommended repair:
- Verify the provider signature and transaction as today.
- Persist a unique webhook event/inbox record keyed by provider event identity/reference and event type.
- Call one database finalization RPC that locks both attempt and booking, revalidates booking eligibility, verifies the expected amount/currency/reference, records a unique ledger entry, and changes payment and booking state atomically.
- Make duplicate delivery return an explicit already-processed result only after confirming the durable event/final state.
- If booking is cancelled or otherwise ineligible after the provider captured funds, do not silently discard the success: record the funds received, flag a refund/exception workflow, and prevent dispatch/settlement until reconciled.
- Add scheduled reconciliation against Paystack for attempts left pending, unknown outcomes, or provider/database mismatches.

## Cancellation and payment race

Customer and driver cancellation RPCs lock the booking row and permit cancellation only before trip start (accepted/arrived for assigned trips; pending/unassigned for customer pending cancellation). This protects trip lifecycle state, but these routines do not inspect, cancel, void, or refund associated payment attempts.

Checkout checks that the booking is accepted at checkout initialization. The webhook later checks only the payment attempt and provider transaction; it does not re-read the booking status. Therefore this sequence is possible by code inspection:
1. checkout is initialized for an accepted booking;
2. customer or driver cancels the booking before pickup;
3. Paystack later reports a valid successful charge;
4. webhook marks the payment attempt succeeded although the booking is cancelled.

No automatic refund or exception state is created by the reviewed code. The exact handling of such a real-world sequence has not been tested, and no payment records currently exist.

Required repair:
- Define cancellation rules for each payment state (created, pending, succeeded, partially_refunded, refunded).
- Serialize cancellation and payment finalization on the same booking row or a dedicated payment-state row.
- If payment has already succeeded, require a refund/void workflow and retain immutable evidence of both charge and refund.
- Never mark a cancelled booking paid-and-ready for dispatch without an explicit business rule and customer-facing resolution.

## Release gates

Before any live payment or public ride launch:
1. Stable client intent key and atomic server-side attempt reservation.
2. Unique one-active-attempt rule for each booking/payer/provider.
3. Durable webhook inbox and idempotent atomic finalization.
4. Authoritative booking payment state and append-only ledger.
5. Cancellation/payment race handling with tested refund path.
6. Provider/database reconciliation and support exception queue.
7. Tests for simultaneous checkout calls, same-key retries, different-key retries, duplicate webhook delivery, webhook/cancellation race, amount mismatch, currency mismatch, late webhook, provider timeout and database failure after provider initialization.
8. Clear customer receipt and truthful payment status; no reliance on the browser return URL as proof of payment.

## Release decision

**NO-GO for live payments and public ride dispatch remains unchanged.**

This was a read-only audit. No payment was initiated, no money moved, no database object or record was changed, and no production deployment or setting was modified.
