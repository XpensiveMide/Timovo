# TIMOVO Payment Reservation and Finalization RPC Design

Date: 2026-12-07
Status: IMPLEMENTATION SPECIFICATION ONLY — NOT DEPLOYED
Branch: feature/timovo-live-trip-map
Production safety: No production database, Edge Function, secrets, payment settings, or deployment changed.
Hard prerequisite: Complete database + Storage backup and isolated restore before implementation.

## 1. Verified current implementation

The currently deployed checkout Edge Function is ACTIVE version 3 with JWT verification enabled. The webhook is ACTIVE version 2 with JWT verification disabled and internal signature validation.

Checkout currently:
1. Authenticates the passenger with Supabase Auth.
2. Reads the booking with the service-role client.
3. Checks booking ownership, accepted status, assigned driver, agreed fare and NGN.
4. Looks for a pending attempt for booking/payer/provider.
5. If the pending attempt has a checkout URL, returns it.
6. If a pending attempt is older than 30 minutes, marks it failed and continues.
7. Inserts a new pending attempt with a new provider reference and supplied idempotency key.
8. Initializes Paystack.
9. Marks the attempt failed on a provider initialization error, or writes the checkout URL on success.

Critical weaknesses:
- Steps 4–7 are separate requests, not one database transaction.
- The 30-minute expiry can retire an attempt whose provider outcome is uncertain.
- Insert and checkout_url update errors are checked incompletely; the update result is ignored.
- The browser generates a fresh random idempotency key for each checkout click.
- The current code can therefore create a new provider reference after a previous network-uncertain request.
- No database-level serialization prevents two different idempotency keys from reserving attempts for the same booking.

The current webhook:
1. Validates signature against raw request bytes.
2. Looks up the attempt by provider reference.
3. Independently verifies the transaction with Paystack.
4. Checks success, exact reference, currency and amount.
5. Updates a pending attempt to succeeded.

Critical weaknesses:
- It does not lock the payment attempt and booking together.
- It does not update a canonical booking payment state.
- It does not inspect affected-row count after the conditional update.
- It returns success even if another concurrent webhook already changed the row between SELECT and UPDATE (the database state may still be correct, but the response cannot prove this invocation finalized it).
- It has no durable webhook inbox before performing potentially slow provider verification.

## 2. Existing schema to preserve

Observed columns in `public.trip_payment_attempts`:
- id uuid primary key
- booking_id uuid not null
- payer_id uuid not null
- provider text nullable
- provider_reference text nullable
- idempotency_key text not null
- amount numeric not null
- currency text not null default NGN
- status text not null default created
- amount_refunded numeric not null default 0
- failure_code text nullable
- created_at / updated_at timestamptz
- paid_at / refunded_at timestamptz
- checkout_url text nullable

Existing constraints:
- amount >= 100
- 0 <= amount_refunded <= amount
- currency = NGN
- status in created, pending, succeeded, failed, cancelled, partially_refunded, refunded
- unique idempotency_key
- unique provider + provider_reference where both are non-null
- foreign keys to bookings and auth.users, both ON DELETE RESTRICT

Existing indexes:
- primary key id
- unique idempotency_key
- unique provider/reference partial index
- booking_id, created_at DESC

Existing access:
- authenticated role has SELECT only, filtered by payer_id = auth.uid()
- no authenticated INSERT/UPDATE/DELETE grant was observed
- service_role and postgres have administrative privileges
- no payment-specific table triggers were observed

Preserve client write denial. Never solve checkout problems by granting browser clients direct write privileges to payment attempts.

## 3. Database reservation RPC

Proposed internal function: `public.reserve_trip_payment_attempt(p_booking_id uuid, p_payer_id uuid, p_idempotency_key text)`.

This is a server-only function. It must be SECURITY DEFINER with an empty search_path and fully qualified object references. Revoke EXECUTE from PUBLIC, anon and authenticated; grant only to service_role. The service-role Edge Function must pass the payer ID obtained from verified Supabase Auth, never from an untrusted request body.

Atomic operation:
1. Validate non-null booking ID, verified payer ID and bounded idempotency key.
2. Lock the booking row FOR UPDATE.
3. Verify the booking exists and customer_id equals the verified payer.
4. Verify booking status is accepted, driver_id is assigned, agreed_fare is present and currency is NGN.
5. Check for the supplied idempotency key:
   - If it exists with the same booking, payer, provider, amount and currency, return the same attempt and current state.
   - If it exists with a different request fingerprint, return an idempotency conflict. Never reuse it across another booking/payer/amount.
   - If it belongs to the same request but is failed/cancelled, return that terminal attempt for inspection; a new retry must use a new key and only proceed after the old provider reference is confirmed not chargeable.
6. Check whether the booking already has a successful or refunded/partially-refunded payment attempt. If so, return that authoritative attempt; do not create another chargeable attempt.
7. Check for any existing attempt in created or pending state. Return it regardless of age. Do not auto-fail it based on elapsed time.
8. Only if no successful, refunded, active or uncertain attempt exists, insert exactly one new attempt with status created (or pending if provider-init flow is explicitly designed to use pending from the start), the server-derived amount and NGN.
9. Return a structured outcome: created, reused, already_paid, conflict, or not_payable, plus attempt ID, status, reference, amount, currency, and checkout URL if present. Do not return sensitive provider response data.

Booking row lock serializes reservation requests for the same booking. A unique partial index is a second defence, not the only defence.

### Idempotency behavior

- Same key + same request: same attempt.
- Same key + different request: conflict.
- Different key + an active/uncertain attempt: return that attempt or a clear conflict; never create a second one.
- Existing succeeded/refunded attempt: no new checkout.
- Existing failed attempt: allow a new key only after a trusted provider lookup confirms the prior reference cannot later settle.
- A network timeout is not a definitive failed result.

### Secondary database invariant

After existing rows have been inspected and reconciled, consider a partial unique index for one nonterminal attempt per booking/provider. Do not create it until active-state semantics and all old attempts are reconciled. Do not include a simplistic age cutoff. Successful and refunded states must also block a second collection for the same booking.

The final index predicate must be aligned with the finalized state machine and verified against actual data before applying.

## 4. Provider initialization and persistence

Checkout Edge Function changes required:
1. Authenticate user exactly as today.
2. Call reservation RPC.
3. If already paid, return an already-paid result; do not redirect to Paystack.
4. If an existing attempt has a checkout URL, return the same URL/reference.
5. If attempt is uncertain or pending without checkout URL, reconcile its existing provider reference first. Never create a new reference solely because a timeout or age threshold elapsed.
6. For a newly reserved attempt, initialize Paystack with its stable provider reference and stable idempotency key.
7. On definitive provider rejection, record failed with checked database result and safe failure code.
8. On network timeout/ambiguous provider response, keep the attempt active/uncertain and reconcile by the same reference.
9. Persist checkout URL with checked database result. If persistence fails after Paystack initialization, do not create another attempt; the existing attempt/reference remains the recovery anchor.
10. Return a generic message and stable reference; never expose secret keys or raw provider credentials.

The provider initialization idempotency key should be stable for the reserved attempt, not regenerated for each internal retry.

## 5. Payment finalization RPC

Proposed internal function: `public.finalize_trip_payment_success(p_provider text, p_reference text, p_provider_transaction_id text, p_verified_amount numeric, p_verified_currency text, p_provider_email text, p_metadata_booking_id uuid)`.

This is server-only and called only after the webhook function independently verifies the transaction with Paystack. Inputs from the webhook are not trusted until Paystack verification succeeds.

Atomic operation:
1. Lock payment attempt by provider/reference FOR UPDATE.
2. Lock corresponding booking FOR UPDATE.
3. Verify the attempt payer, booking, expected amount and currency.
4. Verify provider transaction ID is not already attached to another attempt (add unique storage after provider ID field is designed).
5. Verify booking identity from provider metadata where available; compare payer email where available with the stored/authenticated payer identity, allowing for legitimate email changes only through a controlled policy.
6. If attempt already succeeded with the same provider transaction ID, return idempotent already_finalized.
7. If attempt is not pending/created, or booking fare/status conflicts, retain receipt evidence and route to payment_review; do not drop a real successful provider charge.
8. If booking has a different successful attempt, route the new verified receipt to payment_review/duplicate-charge refund workflow.
9. Update attempt to succeeded, paid_at and provider transaction ID.
10. Update canonical booking payment state to paid in the same transaction.
11. Return finalized/already_finalized/review_required/conflict.

A browser callback or URL parameter must never invoke this function or set payment state.

## 6. Canonical booking payment state

The current inspected bookings columns did not include a canonical payment state. Introduce one only after backup and schema review.

Suggested constrained values:
- unpaid
- pending
- paid
- payment_review
- partially_refunded
- refunded

Trip status remains a separate field. A cancelled trip can still have payment_state=paid until a verified refund completes.

Do not let a client update this column. Only server-side finalization/refund functions can change it. Expose it through passenger booking reads and authorized admin operations; do not expose provider secrets.

## 7. Webhook receipt inbox and retries

Recommended durable inbox table:
- event_id or deterministic event key
- provider
- provider reference
- event type
- received_at
- payload hash
- minimal validated payload or encrypted/restricted raw body as justified
- processing status, attempts, last_error_code, processed_at

Flow:
1. Verify signature against raw bytes and reject invalid/stale requests.
2. Parse and validate event structure.
3. Persist the event durably and idempotently.
4. Acknowledge only after the durable receipt is committed.
5. Process event asynchronously or through a bounded retry/reconciliation worker.
6. Independently verify transaction/refund state with Paystack.
7. Call atomic finalization/refund RPC.
8. Keep raw payload access restricted; redact PII and never log secrets.

If durable event receipt cannot be saved, return a retryable error so Paystack retries. Do not acknowledge an event that was not durably recorded.

## 8. State transition rules

Existing status values must be migrated deliberately. Candidate rules:
- created -> pending, failed, cancelled, or needs_review
- pending -> succeeded, failed, cancelled only after provider confirms no charge, or needs_review
- succeeded -> partially_refunded or refunded only after provider confirms refund
- partially_refunded -> refunded after remaining refund is confirmed
- failed/cancelled are terminal only when provider outcome is definitively non-chargeable
- needs_review blocks new collection until reconciled

The existing CHECK constraint does not include needs_review or refund_pending. Add new states only in the same reviewed migration as function changes and tests. Do not deploy Edge Function code that writes states rejected by the current constraint.

## 9. Cancellation/refund safety

- Keep trip cancellation independent from payment refund state.
- On cancellation, inspect canonical booking payment state.
- Unpaid booking: no refund.
- Pending/uncertain attempt: reconcile with Paystack; do not assume no payment.
- Paid booking: create an authorized refund request with stable unique refund reference.
- Store refund operation separately with requested amount, currency, reason, actor, provider refund reference, status and timestamps.
- Use Paystack refund status confirmation, not API acceptance alone, to mark refunded.
- Enforce cumulative refunds <= verified paid amount in the database transaction.
- Repeated refund request returns/reconciles the same refund operation.
- Duplicate or late successful charge after cancellation is preserved as a real receipt and sent to refund/support review.

## 10. Tests required before production

Reservation concurrency:
- 20 concurrent calls for one booking using different keys create at most one active attempt.
- 20 concurrent calls with same key return same attempt.
- Same key with different payer/booking/amount is rejected.
- A successful/refunded attempt prevents new chargeable attempt.
- A pending attempt older than 30 minutes is not auto-failed.
- Provider-uncertain attempt blocks new attempt until reconciliation.

Checkout:
- Provider initialization succeeds and checkout URL is persisted.
- Provider initialization fails definitively and failed state is persisted.
- Provider timeout leaves attempt recoverable.
- Checkout URL persistence failure does not create a second attempt on retry.
- User cannot pay another passenger's booking.
- Client-supplied amount/currency is ignored or rejected.

Webhook:
- Invalid signature/stale timestamp cannot change state.
- Duplicate webhook is idempotent.
- Concurrent webhook deliveries finalize once.
- Provider verification mismatch cannot finalize.
- Database outage returns retryable response and later retry completes.
- Provider transaction ID duplicate is caught.
- Booking cancellation/fare change after checkout is routed to review/refund.

Refund:
- Duplicate refund request uses same stable refund reference.
- API acceptance is not shown as completed refund.
- Partial and full refund amounts cannot exceed paid amount.
- Delayed/duplicate refund events are idempotent.
- Cancellation without payment does not create refund.
- Paid trip cancellation remains paid until provider-confirmed refund.

Frontend:
- Payment return query string only triggers authenticated server refresh.
- Browser callback cannot set paid state.
- UI displays canonical booking payment state, not only newest attempt.
- Payment attempt history remains visible without allowing another charge while payment is uncertain.
- Refresh, multiple tabs, slow network and repeated taps do not create a second attempt.

## 11. Implementation gate

This document is a specification only. No SQL migration or Edge Function has been deployed or applied. The next implementation should be drafted as reviewable files on the feature branch, then tested in an isolated environment after database and Storage backup/restore is complete.

No production changes until:
- DB and Storage exports exist and are checksum verified.
- Restore has been tested in a disposable non-production environment.
- RPC grants/RLS and state transitions are independently reviewed.
- Concurrency and idempotency tests pass.
- Paystack test-mode success/failure/timeout/webhook/refund tests pass.
- Real device and network recovery tests pass.
- User explicitly approves any production mutation.

Public launch remains the final step. Live payments remain disabled.
