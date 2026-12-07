# TIMOVO Payment Database and Frontend Findings

Date: 2026-12-07
Status: SOURCE/SCHEMA REVIEW ONLY — NO FIXES APPLIED
Branch: feature/timovo-live-trip-map
Production safety: Read-only inspection. No database, Edge Function, payment setting, or deployment was changed.

## Scope

Reviewed the live Supabase schema for `public.trip_payment_attempts`, its indexes, constraints, grants, RLS policies, triggers, current rows, Edge Function source for `trip-payment-checkout` and `paystack-webhook`, and the feature-branch `index.html` payment UI.

## Live database observations

### Table and indexes

The inspected `trip_payment_attempts` table has:
- Primary key on `id`.
- Unique constraint/index on `idempotency_key` (global uniqueness, not composite with payer or booking).
- Unique partial index on `(provider, provider_reference)` when both values are non-null.
- Non-unique index on `(booking_id, created_at DESC)`.
- No index beginning with `payer_id`.
- No payment-specific triggers were returned by the trigger inspection.

### Constraints

Current observed constraints:
- `amount >= 100`.
- `amount_refunded >= 0 AND amount_refunded <= amount`.
- `currency = 'NGN'`.
- Status is restricted to `created`, `pending`, `succeeded`, `failed`, `cancelled`, `partially_refunded`, `refunded`.
- `booking_id` references `bookings(id)` with ON DELETE RESTRICT.
- `payer_id` references `auth.users(id)` with ON DELETE RESTRICT.

This means the earlier proposed state labels `preparing`, `needs_review`, and `refund_pending` cannot be used until the existing status constraint is deliberately migrated. Do not silently start writing new status values from an Edge Function.

### Access control

Observed table grants:
- `authenticated`: SELECT only.
- `service_role` and `postgres`: administrative table privileges.
- No authenticated INSERT, UPDATE or DELETE grant was observed.

Observed RLS:
- One SELECT policy for `authenticated`, limited to rows where `payer_id = auth.uid()`.
- No INSERT/UPDATE/DELETE client policies observed.

This is a good least-privilege foundation. Preserve it. Checkout and webhook must continue to perform writes only from trusted server-side code. Do not grant client write access to payment attempts to make frontend fixes easier.

### Current data

The live table returned no payment-attempt rows at inspection time. This means there are no existing attempt rows to backfill in this snapshot, but it does not substitute for backup/restore or test-mode end-to-end verification.

## Frontend findings (feature branch index.html)

1. Checkout request sends `booking_id` and a fresh `crypto.randomUUID()` idempotency key for each call.
2. The button is disabled while the function call is in progress, which helps with an immediate double tap but does not protect against refresh, retry, multiple tabs, or a new key after a network timeout.
3. Booking history reads payment attempts ordered newest-first and keeps only the first row per booking.
4. UI treats that single newest attempt as the payment truth:
   - `succeeded` displays “Payment received”.
   - `pending` displays “Payment awaiting confirmation”.
   - accepted trips show a payment button unless that newest attempt is `succeeded`.
5. This is not safe when more than one attempt exists. A newer failed/pending attempt can hide an earlier succeeded attempt, and the UI could then offer another checkout. The backend must enforce one authoritative payment state; the frontend should consume that canonical state and display attempt history separately.
6. The callback URL is configured as `/?payment=return`, but no matching `payment=return` handler was found in the inspected feature-branch `index.html`. The return page must refresh server-authoritative booking/payment state and must never mark a booking paid based on query parameters or redirect success alone.

## Design decisions for the next implementation draft

1. Keep client-side write privileges absent on `trip_payment_attempts`.
2. Add a database transaction/RPC for reserving or returning one payment attempt per booking/provider. Lock the booking row and validate customer ownership, accepted trip state, assigned driver, agreed fare, NGN, and absence of a prior canonical successful payment.
3. Add a partial unique index for one active attempt per booking/provider only after defining active/uncertain states and confirming there are no conflicting rows. A database lock/RPC remains the authoritative serialization mechanism; the index is a second line of defence.
4. Do not mark an attempt failed solely because a fetch timed out. Treat unknown provider outcomes as pending/needs-reconciliation and query the same Paystack reference before any new attempt.
5. Preserve globally unique idempotency keys unless the design intentionally migrates to a composite scope. On a key collision, validate ownership and request fingerprint before returning anything.
6. Keep attempt lifecycle separate from trip lifecycle and from canonical booking payment state.
7. Use a transaction/RPC to finalize a verified payment attempt and booking payment state atomically.
8. Model refunds separately from cancellation. A cancelled booking does not mean a refund has completed.
9. Frontend should display the canonical booking payment state, and separately show attempt/refund history; it must not infer paid status from only the newest attempt.
10. Add an explicit safe payment-return refresh path that reads authenticated server state only.

## Required tests derived from these findings

- Existing passenger can SELECT only their own attempt rows; another passenger sees none.
- Authenticated users cannot INSERT, UPDATE or DELETE payment attempts directly.
- Service-side checkout can reserve an attempt while all client write privileges remain absent.
- Two different idempotency keys racing on one booking still produce at most one active attempt.
- Same key/same request returns same attempt; same key/different request conflicts.
- A previous successful attempt cannot be hidden by a newer failed/pending attempt in the UI.
- Query-string `payment=return` or a forged browser callback cannot set paid state.
- Payment attempt state and booking payment state commit atomically.
- Provider timeout followed by a retry reconciles the same provider reference.
- A paid then cancelled trip remains paid/refund-review until provider-confirmed refund state changes it.
- New state values cannot be written until status constraints and all code paths are migrated together.

## Gate

No migration, SQL write, RLS change, Edge Function update, test charge, or deployment was performed. Backup/export and isolated restore remain incomplete. This review is not approval for live payments or public launch.
