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
- Refund totals are reconciled from Paystack by the service-role-only `reconcile_paystack_refund_totals` RPC. It locks the payment attempt, rejects totals above the original payment, ignores stale provider updates, and rejects conflicting totals with the same observation timestamp.
- The refund reconciliation RPC stores the latest cumulative refunded amount and observation-start timestamp on the payment attempt, and now also appends each accepted cumulative snapshot to the private `private.paystack_refund_reconciliation_snapshots` history table. A unique payment-attempt/timestamp key makes repeated identical snapshots idempotent. Stale snapshots are ignored and same-current-timestamp conflicting totals fail closed. These records are aggregate observations, not individual refund events.
- `trip_refund_requests` is the passenger/admin request workflow. Its requested or approved state is not proof that money was refunded; even a request marked processed must not replace the verified Paystack refund aggregate as the financial source of truth.
- These signals are suitable inputs for a future trusted award processor, but no automatic awards or reversals are enabled.

## Partial-refund design constraints
- A future reversal processor must compare the latest verified cumulative refund total with the previously processed verified total for that payment attempt. It must apply only the newly observed delta, not the entire cumulative amount on every webhook or reconciliation retry.
- The payment attempt row must be locked while recording the refund snapshot and writing any corresponding rewards reversal, so concurrent retries cannot apply the same delta twice.
- Observation timestamps must be monotonic: stale snapshots must not reduce the recorded cumulative total, and same-timestamp conflicting totals must fail closed. The timestamp is captured before reading Paystack, not copied from the newest `updatedAt` on an individual refund record. Each reconciliation reads all pages twice and proceeds only if both complete scans match.
- A refund request, admin approval, or unverified provider status must never create a points reversal.
- The new private snapshot history preserves accepted cumulative observations but still does not establish individual refund-event identity. Do not infer per-refund IDs or event-level traceability from these aggregate snapshots. If event-level audit or dispute tracing is required, extend the integration using durable provider refund IDs from verified Paystack records before enabling rewards reversals.
- Partial reversal rounding, whether refunds reverse points proportionally, and treatment of fees/discounts must be defined alongside the earning formula before implementation. Do not guess these rules.

## Deliberately not implemented or activated
- No points-to-naira exchange rate.
- No trip award amount or eligibility formula.
- No welcome credit, referral award, redemption, expiry, or promotion.
- No automatic award on `bookings.status = 'completed'`.
- No conversion of cash/offline rides into paid-online eligibility.
- No automatic reversal based on refund state yet.
- No passenger-facing claim that rewards are live.

## Required next stage before any activation
1. Product owner approves earning and redemption rules, limits, expiry, rounding, and funding.
2. Trusted transactional RPCs atomically write the ledger and update account totals.
3. Eligibility requires verified trip completion and a defined payment/settlement policy; partial and full refunds must reverse rewards proportionately and idempotently.
4. Use the private append-only cumulative snapshot history as the audit baseline; add provider-ID-level event records only when verified individual refund IDs are available. Process only verified cumulative deltas under a payment-row lock.
5. Referral abuse controls, support/admin audit, suspension, and safe adjustment flows are tested.
6. Disposable PostgreSQL tests cover concurrency, duplicate events, reversals, stale/conflicting refund snapshots, and privilege boundaries.
7. A separate release decision authorizes production migration and later activation.

Do not manually insert rewards rows or enable the programme to test the UI.
