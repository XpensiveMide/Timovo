# Passenger rewards foundation — release boundary

Status: disabled storage foundation only. This change does not activate a rewards programme.

## What is established
- Separate passenger rewards accounts; driver earnings and driver rewards are not mixed into this ledger.
- Append-only ledger with unique idempotency keys, booking references, reversal references, and structured audit metadata.
- A partial unique database index permits at most one `trip_earned` ledger entry per booking, even if a retried worker uses a different idempotency key.
- Browser users can read only their own account and ledger rows, and only with a live TIMOVO session.
- Browser roles cannot create accounts, insert ledger entries, update balances, or change programme configuration.
- Ledger rows reject updates and deletes, including for the API service role.
- The API service role can append ledger entries but cannot update, delete, truncate, or otherwise rewrite ledger history.
- Programme switch is constrained to `enabled = false`; this migration cannot turn it on.
- Points are explicitly a non-cash unit, not Paystack funds or a cash wallet.

## Verified trip and payment signals
- Trip completion is performed by `public.driver_update_trip_status`: it locks the booking, checks the assigned driver, requires the trip to be in progress, verifies the passenger pickup code before trip start, and writes `status = 'completed'` with `trip_completed_at`.
- Online payment success is recorded only after Paystack verification through the service-role-only `record_verified_paystack_success` RPC.
- Refund totals are reconciled from Paystack by the service-role-only `reconcile_paystack_refund_totals` RPC; stale provider updates are ignored and totals above the original payment are rejected.
- These signals are suitable inputs for a future trusted award processor, but no automatic awards or reversals are enabled.

## Deliberately not implemented or activated
- No points-to-naira exchange rate.
- No trip award amount or eligibility formula.
- No welcome credit, referral award, redemption, expiry, or promotion.
- No automatic award on `bookings.status = 'completed'`.
- No conversion of cash/offline rides into paid-online eligibility.
- No automatic reversal based on refund state yet.
- No passenger-facing claim that rewards are live.

## Required next stage before any activation
1. Product owner approves earning and redemption rules, limits, expiry, and funding.
2. Trusted transactional RPCs atomically write the ledger and update account totals.
3. Eligibility requires verified trip completion and a defined payment/settlement policy; partial and full refunds must reverse rewards proportionately and idempotently.
4. Referral abuse controls, support/admin audit, suspension, and safe adjustment flows are tested.
5. Disposable PostgreSQL tests cover concurrency, duplicate events, reversals, and privilege boundaries.
6. A separate release decision authorizes production migration and later activation.

Do not manually insert rewards rows or enable the programme to test the UI.
