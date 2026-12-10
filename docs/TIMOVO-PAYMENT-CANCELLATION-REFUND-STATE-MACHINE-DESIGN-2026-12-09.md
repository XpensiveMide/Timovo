# TIMOVO Payment, Cancellation and Refund State-Machine Design
**Date:** 2026-12-09  
**Status:** Design only — no migration, code change, provider request or deployment  
**Target branch:** `feature/timovo-live-trip-map`  
**Related review:** `docs/TIMOVO-CANCELLATION-PAYMENT-AND-REFUND-FLOW-REVIEW-2026-12-09.md`

## 1. Purpose and non-negotiable safeguards

Design one consistent lifecycle for booking, payment, cancellation and refunds so that a cancelled trip cannot silently retain an unresolved customer charge, a successful payment cannot be charged again accidentally, and a refund request is never represented as a completed refund before provider verification.

Preserve existing TIMOVO users, profiles, bookings, messages, driver verification and payment-attempt history. Prefer additive changes and a staged rollout. Do not modify production until full database/Auth/Storage backup and isolated restore are complete and verified.

No payment provider call, real-money movement, production SQL, schema migration, code change or deployment is authorized by this design document.

## 2. Separate operational trip state from financial state

A booking's operational state and its financial state are related but must not be collapsed into one status.

### Booking / trip state (existing)
- `pending`
- `accepted`
- `arrived`
- `in_progress`
- `completed`
- `cancelled`

### Payment aggregate state (proposed)
- `unpaid` — no successful charge exists.
- `checkout_pending` — a valid checkout attempt is awaiting provider result.
- `paid` — a provider-verified successful charge exists.
- `partially_refunded` — verified refund total is greater than zero but less than the captured amount.
- `refund_pending` — refund requested/being processed, not yet verified as successful.
- `refunded` — provider-verified cumulative refunds equal the captured amount.
- `payment_attention_required` — provider state is ambiguous, refund failed, reconciliation is needed, or an operator must resolve it.

The aggregate must be derived from durable payment/refund records or maintained atomically from them. It must never be inferred from the browser redirect or a client-submitted status.

## 3. Allowed payment-attempt transitions

Existing attempt statuses include `created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, and `refunded`.

Proposed transition rules:
- `created → pending`: provider checkout initialization succeeded and a usable provider reference/URL was saved.
- `created → failed`: initialization failed before a provider transaction was established.
- `pending → succeeded`: signed webhook received and independent provider verification confirms exact reference, amount, currency and success.
- `pending → failed`: verified provider failure or a carefully defined expiry process confirms the attempt is no longer payable.
- `pending → cancelled`: provider confirms cancellation/expiry, or an authorized server process confirms it cannot settle.
- `succeeded → partially_refunded`: provider independently verifies a partial refund.
- `succeeded → refunded`: provider independently verifies a full refund.
- `partially_refunded → partially_refunded`: additional verified partial refund, with cumulative amount updated atomically.
- `partially_refunded → refunded`: verified cumulative refunds equal the captured amount.

Never transition a successful payment directly to failed or cancelled to hide a charge. Never reduce the recorded refund total. A provider timeout or unknown response must remain pending/attention-required until reconciliation proves the outcome.

## 4. Checkout creation and idempotency

### Required behavior
1. Authenticate the customer and confirm ownership of the booking.
2. Lock the booking or use an atomic server-side operation to serialize checkout creation.
3. Require booking state `accepted`, an assigned eligible driver, a non-null agreed fare and NGN currency.
4. Refuse a new full-fare checkout if any payment attempt for the booking is already provider-verified as succeeded or partially refunded.
5. Reuse the existing active checkout attempt for the same booking and payer; do not make a new attempt for each browser click.
6. Use a stable booking-scoped checkout-intent key (or equivalent durable intent record), not a newly generated key for every retry.
7. Enforce uniqueness in the database for the intended active checkout identity after reviewing legacy records in an isolated restored copy.
8. Create the attempt atomically before calling the provider. Persist provider initialization result and reference safely.
9. If the provider call times out, reconcile by the same provider idempotency/reference before creating another attempt.
10. Return the same existing checkout URL for safe retries while it remains valid.

Do not use a blanket unique constraint on booking_id if the product needs multiple legitimate attempts after a verified failure. Model an explicit checkout intent/attempt lifecycle and enforce only one active payable attempt per booking.

## 5. Cancellation decision flow

Cancellation authorization remains role-specific:
- Passenger may cancel their own booking only in allowed states.
- Assigned driver may cancel only their assigned trip in allowed states.
- Admin/support may resolve exceptional cases through audited, narrowly scoped actions.

The cancellation operation must atomically determine the financial consequence:

| Booking and payment condition | Required result |
|---|---|
| Pending, no payment | Cancel booking; reject pending offers. |
| Accepted/arrived, no successful payment | Cancel booking; expire/cancel open checkout attempts safely; reject pending offers. |
| Accepted/arrived, successful payment | Record cancellation and create one idempotent refund case; payment becomes refund_pending until verified. |
| In progress | Follow a separately approved safety/operational cancellation policy; do not silently treat as ordinary cancellation. |
| Completed | No ordinary cancellation; use a documented dispute/refund process. |
| Provider result unknown | Keep financial state attention-required; do not claim refunded or issue a second refund blindly. |

Cancellation may be operationally complete while its refund remains pending. The user-facing wording must make that distinction clear, e.g. “Trip cancelled. Refund requested; awaiting payment-provider confirmation.” Never say “Refund completed” until verification succeeds.

## 6. Refund request and provider verification

### Proposed refund case fields
- immutable refund case ID;
- payment attempt ID and booking ID;
- requested amount and currency;
- reason/category and requesting actor;
- idempotency key;
- provider refund reference/ID;
- status: `requested`, `submitted`, `pending`, `succeeded`, `failed`, `needs_review`;
- provider response metadata with sensitive values minimized;
- created/updated/verified timestamps;
- reviewer and decision metadata for manual exceptions.

### Rules
1. Create the refund case and reserve the refundable balance atomically.
2. Enforce cumulative requested/verified refund amounts never exceed captured amount.
3. Use a stable refund idempotency key for retries.
4. Submit provider refunds only from a trusted server-side function.
5. Verify the provider's refund result independently; do not trust a browser or an unverified webhook payload.
6. Make webhook/event handling idempotent and safe under duplicate and out-of-order delivery.
7. Preserve immutable refund events and an audit trail.
8. If provider submission times out, reconcile before retrying.
9. Keep failed/ambiguous refunds visible to authorized support staff; never silently discard them.
10. Notify passenger and relevant support staff after each meaningful verified state change.

Provider endpoint details, signatures, refund response fields and provider idempotency semantics must be checked against current official Paystack documentation and test mode before implementation. This document does not assume those details.

## 7. Data model direction (proposal only)

Prefer additive tables over overloading the existing payment attempt row:

### `trip_refund_cases`
One record per refund request/case. Unique idempotency key. Foreign key to the payment attempt and booking. Narrow status check and amount constraints.

### `trip_payment_events`
Append-only record of payment lifecycle events: checkout created, provider initialized, webhook received, provider verification result, charge succeeded/failed, reconciliation result. Store only required provider metadata; never store secrets, full card details or unnecessary personal data.

### `trip_refund_events`
Append-only record of refund lifecycle events and provider verification outcomes. Link to refund case and payment attempt.

### Optional booking payment summary
If performance or UI requires a summary, expose it through a narrowly scoped security-reviewed view/RPC or maintain it atomically from immutable events. The authoritative source remains the payment/refund records. Do not add an ungoverned mutable `is_paid` boolean.

Before choosing exact columns, inspect all existing migrations, indexes, grants, RLS policies, triggers and legacy rows in a verified isolated restore. No schema SQL is supplied here because migration history and restore evidence are not yet complete.

## 8. Authorization and privacy

- Customers can read only payment/refund information belonging to their own bookings.
- Drivers see only the minimum payment status needed for trip operations; do not expose payer identifiers or provider internals.
- Support/admin access must be explicitly allow-listed and audited.
- Anonymous users cannot read payment or refund records.
- Clients cannot directly insert, update or delete payment/refund state.
- Service-role credentials remain server-side only.
- Provider payloads must be minimized and scrubbed of secrets and unnecessary personal data.
- Do not expose provider references as proof of payment by themselves.

## 9. Reconciliation and operations

A scheduled or operator-triggered reconciliation process should identify:
- attempts stuck in created/pending beyond their expected window;
- provider success without local success record;
- local success not found at provider;
- duplicate or unknown webhook events;
- refund requested/submitted but unresolved;
- provider-confirmed refund missing locally;
- aggregate totals inconsistent with captured/refunded totals.

Reconciliation must be idempotent, rate-limited, observable and auditable. The operational owner and response-time target must be decided before launch. Do not promise 24/7 payment support until it is staffed.

## 10. Required test matrix in an isolated restored environment

| Test | Expected result |
|---|---|
| Customer starts checkout twice quickly | Same active attempt/checkout returned. |
| Two concurrent checkout requests | One payable attempt only. |
| Retry after browser reload | Same active attempt returned. |
| Customer attempts checkout for another user's booking | Denied. |
| Booking not accepted | Checkout denied. |
| Booking already paid | Second full-fare checkout denied. |
| Provider initialization times out | Reconcile same intent; no blind duplicate. |
| Valid signed successful webhook | One transition to succeeded. |
| Duplicate successful webhook | No duplicate charge/event side effect. |
| Wrong amount/currency/reference | Attempt not marked succeeded; alert/review. |
| Customer cancels before payment | Booking cancelled; no refund case. |
| Driver cancels before payment | Booking cancelled; no refund case. |
| Customer cancels after verified payment | One refund case; status refund_pending. |
| Driver cancels after verified payment | One refund case; status refund_pending. |
| Duplicate cancellation request | No duplicate refund case. |
| Refund provider confirms partial amount | Partial refund recorded exactly once. |
| Refund provider confirms full amount | Refunded only after verification. |
| Refund provider times out | Needs reconciliation; no blind retry. |
| Refund fails | Attention required; customer not told refunded. |
| Refund total exceeds captured amount | Rejected atomically. |
| Anonymous user reads payment data | Denied. |
| Other customer reads payment data | Denied. |
| Driver reads unrelated payment data | Denied. |
| Admin/support action | Authorized and fully audited. |

All tests must use synthetic users/bookings and Paystack test mode in an isolated environment. No production customer data or live payment keys.

## 11. Release gates

1. Full database backup, Auth export and Storage-file archive completed.
2. Backup integrity checked and restore tested in an isolated project.
3. Original migration SQL recovered or a verified baseline/reconciliation plan documented.
4. Product decisions approved: cancellation policy, refund eligibility, fee responsibility, partial refunds, support ownership and dispute handling.
5. State machine and schema reviewed for concurrency, RLS, grants and backward compatibility.
6. Automated tests pass with synthetic users and provider test mode.
7. Existing account, booking, message, driver verification and payment history preservation verified.
8. Rollback plan tested.
9. Separate explicit user approval before any production migration, code deployment or live payment activation.

## 12. Current status

- This is an architecture proposal only.
- No migration or SQL was executed.
- No application source was changed.
- No payment or refund provider request was made.
- No secrets or payment keys were read or changed.
- No live booking, payment or customer record was modified.
- Full backup and isolated restore remain incomplete; production implementation remains blocked.
