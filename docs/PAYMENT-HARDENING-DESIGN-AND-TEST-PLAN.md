# TIMOVO Payment Hardening Design and Test Plan

Date: 2026-12-07
Status: DESIGN ONLY — NOT IMPLEMENTED
Branch: feature/timovo-live-trip-map
Production safety: No production database, Edge Function, payment configuration, or deployment changed.
Payment mode: Keep Paystack in test mode. Do not add live credentials or accept live charges.

## Executive decision

Payment readiness remains **NOT PASSED**. The current checkout and webhook source has useful safeguards, including authenticated passenger ownership checks, server-derived fare, provider-reference verification, amount/currency checks, and signature verification. However, the flow is not yet safe for live money because concurrent checkout creation, retry recovery, canonical booking payment state, reconciliation, and refund/cancellation handling are incomplete.

This document is a design and test plan only. It is not a migration, deployment, or completed payment fix.

## Current source verified

Supabase project: xgtqeoeuxlvqwyqyolki
Edge Functions:
- trip-payment-checkout: ACTIVE, version 3, verify_jwt=true
- paystack-webhook: ACTIVE, version 2, verify_jwt=false (provider webhook must authenticate using its signature)

Current relevant database columns:
- bookings: id, customer_id, status, agreed_fare, currency, driver_id; no canonical payment_status column was present in the inspected column list.
- trip_payment_attempts: id, booking_id, payer_id, provider, provider_reference, idempotency_key, amount, currency, status, amount_refunded, failure_code, created_at, updated_at, paid_at, refunded_at, checkout_url.

No production changes were made during this inspection.

## Existing safeguards to preserve

1. Checkout verifies the bearer token with Supabase Auth.
2. Checkout verifies that the authenticated passenger owns the booking.
3. Checkout requires an accepted trip, assigned driver, server-stored agreed_fare, and NGN.
4. The charge amount is derived from bookings.agreed_fare, not a client-supplied amount.
5. Checkout creates a unique provider reference and stores a payment attempt.
6. Paystack initialization sends an idempotency key.
7. Webhook verifies a signature before trusting the event and independently verifies the transaction with Paystack.
8. Webhook checks exact provider reference, success status, currency, and amount.
9. Webhook conditionally changes a pending attempt to succeeded; duplicate success events for an already-succeeded attempt are acknowledged.
10. Existing booking/driver/trip lifecycle controls must remain intact.

## Confirmed defects and failure modes

### P0 — concurrent checkout can create multiple attempts

Checkout first queries for an existing pending attempt and then separately inserts a new row. Two simultaneous requests can both observe no pending row and both insert. The unique idempotency_key constraint does not stop this when the requests use different keys.

Required correction:
- Enforce at database level at most one active payment attempt for a booking/provider, using a partial unique index or a serialized transaction/RPC. Define exactly which states count as active; do not treat a provider-uncertain attempt as safely failed.
- Make the operation atomic: lock the booking/payment coordination row, validate ownership and booking state, then return or create the one authoritative attempt.
- On a uniqueness conflict, read and return the existing attempt only after checking payer, booking, amount, currency, provider, and status.
- Do not expire a pending attempt merely because 30 minutes elapsed if provider initialization or payment outcome is uncertain. Verify/reconcile with Paystack before creating a replacement.

### P0 — idempotency retry is incomplete

The code queries by booking/payer/provider/status, but it does not look up the caller's idempotency key first. A repeated request may return an existing checkout URL, but a different key can be ignored when a pending attempt exists, and a race can create duplicates.

Required correction:
- Scope idempotency keys to the authenticated payer and booking (or use a globally unique key plus explicit ownership checks).
- Store a stable request fingerprint containing booking, payer, provider, amount, and currency.
- Same key + same fingerprint returns the same attempt/result.
- Same key + different fingerprint returns a conflict and never mutates the existing attempt.
- Different key while an active attempt exists returns that active attempt or a clear conflict; it must not create a second chargeable attempt.
- A retry after timeout must first reconcile the original provider reference; never assume timeout means no charge.

### P0 — no canonical booking paid state confirmed

Webhook currently marks trip_payment_attempts.status = succeeded. The inspected bookings column list has no payment state. The app therefore lacks a verified single source of truth for whether the trip is paid.

Required correction:
- Add an explicit, constrained booking payment state through a reviewed migration after backup/restore readiness. Suggested states: unpaid, pending, paid, partially_refunded, refunded, payment_review (final names to be reconciled with existing product states).
- Update payment attempt and booking state atomically in one database transaction/RPC after verified provider success.
- Bind the successful attempt to booking, payer, amount, currency, provider reference and verified provider transaction ID.
- Enforce that a booking cannot be paid twice for the same fare. Additional/duplicate receipts must be recorded for reconciliation and refund review, not silently treated as a second valid payment.
- Ensure the app displays paid only from the server-authoritative booking state, never from a browser callback or query-string flag.

### P0 — webhook must be safe under duplicate and concurrent delivery

Current webhook checks pending then performs an update conditional on pending. It does not check the affected-row count, and booking payment state is not updated in the same transaction.

Required correction:
- Move success finalization into a database RPC/transaction that locks the payment attempt and booking.
- Verify the attempt is still eligible; if already finalized with the same provider transaction, return idempotent success.
- If the booking is cancelled, fare changed, or another payment is already canonical, record the verified receipt as an exception requiring reconciliation/refund review. Never lose evidence of a real provider charge.
- Require the exact provider transaction ID to be unique where available.
- Check the affected row/result from the finalization RPC and return a retryable server error if persistence fails, so provider retries can safely complete the same operation.

### P0 — cancellation and refund are disconnected

Current customer/driver cancellation RPCs do not inspect payment attempts or initiate/track refunds.

Required correction:
- Define cancellation eligibility by trip state and payment state.
- Never issue a refund solely because a browser says payment failed or because a user requests cancellation.
- A verified paid attempt must go through a server-authorized, idempotent refund workflow.
- Store refund request/reference, requested amount, provider response, status, timestamps and actor/reason; enforce cumulative refunds cannot exceed the verified paid amount.
- Verify refund outcome with Paystack and reconcile delayed/duplicate webhook or API results.
- Keep booking and refund states distinct: a cancelled trip is not automatically a refunded payment.
- Provide support/admin review for uncertain, partial, duplicate, and disputed outcomes.

### P1 — provider initialization and persistence uncertainty

Current checkout marks an attempt failed if initialization response is not successful, but a network exception can interrupt the function. It also does not check the result of the database update that stores checkout_url.

Required correction:
- Model explicit states such as preparing, pending, succeeded, failed, expired, refund_pending, partially_refunded, refunded, and needs_review (final vocabulary must match schema).
- Persist provider initialization outcome and checkout URL with checked database errors.
- On network timeout, retain an uncertain state and query Paystack by the known reference before retrying initialization or creating a new attempt.
- Use bounded retries and structured server-side logs with request/attempt IDs; never log secrets or full payment credentials.
- Return generic, actionable user messages without exposing provider secrets or raw backend errors.

### P1 — webhook identity and event validation

Current webhook verifies provider reference, status, currency and amount, but does not compare the provider's payer email or booking metadata with the stored attempt/booking. Timestamped signature handling is present when PAYSTACK_WEBHOOK_SECRET and the new signature header are available; the legacy signature path uses PAYSTACK_SECRET_KEY. Deployed secret configuration has not been inspected.

Required correction:
- Reconcile metadata booking ID and expected payer email where Paystack supplies them, while treating stored database records as authoritative.
- Confirm the currently deployed Paystack signature format and secret configuration using official provider documentation and a signed test event. Do not expose secret values in logs, GitHub, or chat.
- Reject malformed, stale, mismatched or unknown events without changing payment state.
- Keep webhook verify_jwt=false only because signature verification is mandatory inside the function.

### P1 — database constraints and observability

- Add/confirm a payer_id index for trip_payment_attempts after backup and query-plan review.
- Add constraints for allowed status transitions, positive amount, currency and refund bounds.
- Ensure provider_reference and provider transaction identifiers are unique where appropriate.
- Add a safe reconciliation queue/view for pending attempts older than a threshold, provider-verified successes not reflected in booking state, duplicate receipts, failed refunds, and cancelled-but-paid trips.
- Keep access to payment records restricted to the payer and authorized administrators/service role.
- Audit administrator access and log payment/refund decisions.

## Proposed safe state model

Payment attempt states (design proposal; not yet applied):
- preparing: database attempt reserved; provider initialization is in progress.
- pending: provider checkout initialized; result not yet verified.
- succeeded: provider independently verified success and database finalization committed.
- failed: provider definitively reports failure; not merely a timeout.
- needs_review: outcome is ambiguous or conflicts with booking/payment state.
- refund_pending: an authorized refund has been submitted and is awaiting provider confirmation.
- partially_refunded: provider confirms a partial refund.
- refunded: provider confirms the full refundable amount has been returned.

Booking payment state (separate from trip status):
- unpaid
- pending
- paid
- partially_refunded
- refunded
- payment_review

Trip status (pending/accepted/arrived/in_progress/completed/cancelled) remains separate. Cancellation must not imply refund.

## Required test matrix before any live-payment approval

All tests must use Paystack test mode and isolated test accounts/data. Do not use real customer funds.

1. Two simultaneous checkout requests for one booking with different idempotency keys: exactly one active attempt and one provider chargeable reference.
2. Two simultaneous requests with the same key: same attempt/reference returned.
3. Same idempotency key with changed booking/amount/payer: conflict; no second attempt.
4. Client alters amount/currency/booking owner: server rejects; amount always equals agreed_fare.
5. Provider initialization returns failure: no false paid state; safe retry behavior.
6. Provider initialization times out after provider may have accepted request: reconcile same reference; no duplicate attempt.
7. Checkout URL database write fails: attempt remains recoverable and is reconciled; no duplicate charge.
8. Valid signed success webhook: attempt and booking payment state commit atomically.
9. Duplicate webhook: idempotent response; no duplicate payment state transition.
10. Two concurrent valid webhook deliveries: one finalization only.
11. Invalid signature, stale timestamp, wrong reference, wrong amount, wrong currency, wrong metadata/payer: no payment state change.
12. Provider verification API timeout or database outage: return retryable response; later delivery/reconciliation completes safely.
13. Payment succeeds after trip cancellation: receipt retained and routed to refund/review; never lost.
14. Cancellation before payment: no refund is issued.
15. Full and partial refunds: idempotent; cumulative refund never exceeds paid amount.
16. Duplicate refund request and refund timeout: same refund operation reconciled; no repeated refund.
17. Payment already succeeded then another checkout requested: no second chargeable attempt.
18. Driver/passenger cannot read or mutate another user's payment records.
19. Browser callback/query-string spoofing cannot mark a trip paid.
20. Booking fare/state changes after payment attempt creation: finalization detects mismatch and routes to review.

## Implementation sequence (gated)

1. Complete database and Storage backup exports and perform an isolated restore test. This remains NOT DONE.
2. Re-read current migrations, constraints, RLS, triggers, and current Edge Function versions immediately before implementation.
3. Draft SQL migration and RPCs on the feature branch only; do not apply to production.
4. Add unit/integration tests for concurrency, idempotency, webhook and refunds.
5. Deploy only to a safe test environment if available without creating a paid Supabase branch or incurring costs. No test environment is currently confirmed.
6. Run Paystack test-mode signed webhook and refund tests.
7. Review logs, RLS, grants, migration rollback/recovery and backup state.
8. Obtain explicit user approval for any production mutation.
9. Only after all blockers pass, consider live payment configuration.
10. Public launch remains the final step after the full platform launch checklist passes.

## Current decision

**NO-GO for live payments and public launch.**

No production changes, test charges, live charges, database migrations, secrets changes, or deployments were performed while preparing this design. The database/Storage backup and restore test remains a hard prerequisite. The user has no budget; this plan intentionally avoids paid branches or paid services.


## Paystack documentation cross-check (checked 2026-12-07)

Official Paystack documentation was checked after the source review:

- Webhook signatures: https://paystack.com/docs/payments/webhooks/
- Refund lifecycle and refund references: https://paystack.com/docs/payments/refunds/
- Refund API: https://paystack.com/docs/api/refund/

Confirmed against the current webhook code:
- The timestamped signature algorithm matches Paystack's documented format: HMAC-SHA512 over timestamp + "." + raw request bytes, using the complete webhook signing secret; the 300-second timestamp tolerance and constant-time signature comparison are present.
- The parser extracts the signature portion after the key-id separator from each v1 field. It currently does not use the key ID to select among multiple configured secrets; during secret rotation, all active secrets must be supported/verified as appropriate.
- The legacy X-Paystack-Signature verification path remains important until the test environment is confirmed to send Paystack-Signature. Do not delete or rotate the Paystack secret key based only on code inspection.
- Paystack says failed webhook deliveries are retried (live: every 3 minutes for the first 4 tries, then hourly up to 72 hours; test: hourly for 10 hours). Duplicate delivery/resend must therefore be idempotent.
- Paystack recommends acknowledging a webhook quickly before long-running processing. TIMOVO currently performs provider transaction verification and database writes before responding. Before changing this, introduce a durable event inbox/outbox or equivalent: validate signature, persist the event id/reference and raw payload safely, acknowledge only after durable receipt, then process/reconcile asynchronously. Never acknowledge an event that has not been durably recorded.
- Paystack refund creation supports a merchant-supplied unique refund reference (8–64 characters, letters/digits/underscore/hyphen). Reusing a reference returns a conflict and the existing refund should be fetched/reconciled, not treated as a new refund failure. Refund API acceptance means queued/processing, not necessarily completed; handle refund.pending, refund.processing, refund.needs-attention, refund.failed and refund.processed events/states.
- Paystack documents refund amounts in currency subunits and prohibits refunding more than the original transaction amount. TIMOVO must maintain its own cumulative-refund invariant and reconcile provider status before showing refunded.

Important: documentation review does not prove the deployed Paystack dashboard webhook URL, test signing secret, live/test mode, or actual event headers. Those must be checked in a controlled test after backup readiness.
