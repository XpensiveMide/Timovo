# TIMOVO Paystack payment and refund test / release plan

Status: preparation only. This document does not authorize production changes.

## Current release boundary

- The active engineering branch for this work is `feat/passenger-saved-places-mainline`; do not redirect work to the retired `feat/vehicle-verification-foundation` branch.
- Continue implementing and validating safe changes directly on the active feature branch. Do not create routine review-stage handoffs or draft PRs.
- Production migration application, Edge Function deployment, live Paystack webhook configuration, live payments and payouts remain separately gated until the isolated test environment and release checks are complete. Never infer approval for a live financial action from a successful CI run.
- TIMOVO currently has no dedicated hosted Supabase staging project/branch. EquipMarket is a separate production project and must not be repurposed as staging.
- The refund reconciliation migration `202612100014_paystack_refund_reconciliation.sql` must be tested against a non-production database before it is applied to production.
- The webhook and migration are source changes only until those steps are deliberately completed.

## Test environment prerequisites

1. Obtain a dedicated non-production Supabase database. If the current Supabase plan cannot provide another project/branch, use an isolated local Supabase environment operated by a developer, or arrange an appropriate staging project. Never use the EquipMarket project.
2. Use Paystack **test** secret/public keys and a Paystack test-mode webhook URL. Never place secret keys in `index.html`, client-side variables, screenshots, chat messages, or Git.
3. Configure server-side Edge Function secrets only in the test project:
   - `PAYSTACK_SECRET_KEY` (test secret key)
   - `PAYSTACK_WEBHOOK_SECRET` only if the timestamped signature scheme is enabled for that endpoint
   - Supabase-provided `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`
4. Apply the payment schema migrations to the test database in chronological order, including `202612100014_paystack_refund_reconciliation.sql`. Inspect the SQL and confirm rollback/recovery before applying.
5. Deploy the webhook function only to the test project and configure the test Paystack webhook URL to that endpoint.
6. Use test transactions only. Do not issue a live refund to prove the flow.

## Automated simulated-provider coverage

The GitHub Actions workflow runs Deno tests with mocked Paystack HTTP responses and a separate disposable PostgreSQL 17 database. It uses no Paystack credentials, Supabase project, customer data, or real transactions.

Current simulated-provider tests cover:
- valid timestamped and legacy HMAC signatures, expired signatures, and malformed/incorrect signatures;
- exact transaction reference, amount, currency and successful-charge status verification;
- refund history pagination across multiple pages, provider API failure, and an incomplete history that reaches the configured page cap;
- refund event matching and processed-only cumulative aggregation.

The webhook now returns a retryable 503 when a refund event arrives while the local payment attempt is still created/pending, allowing out-of-order charge/refund notifications to settle. This behavior still requires a test-project webhook delivery test to confirm Paystack's actual retry schedule and delivery order.

These automated tests validate helper/API-response contracts; they do not execute the complete Deno.serve handler against a real Supabase Edge Runtime, nor prove checkout UI, database concurrency, Paystack dashboard configuration, or end-to-end booking state changes.

## Required test cases

### Charge and checkout
- A valid successful charge with matching reference, NGN currency and exact amount records one successful attempt.
- Wrong reference, currency, amount, transaction status, invalid signature, stale timestamp, malformed JSON and unknown reference do not mark an attempt successful.
- Replaying the same `charge.success` event is idempotent.
- A second checkout cannot create a new charge for an already-paid booking.
- A pending/ongoing Paystack transaction is resumed only after provider verification; reversed or unknown provider states require manual review.

### Refund lifecycle
- `refund.pending`, `refund.processing` and `refund.needs-attention` do not increase `amount_refunded`.
- `refund.failed` does not increase `amount_refunded` and leaves the original payment recorded as successful (unless a separately verified earlier refund remains).
- `refund.processed` causes a fresh fetch of the original transaction and its complete refund list. Only provider-listed refunds with status `processed` count toward the aggregate.
- One processed partial refund sets `partially_refunded` and the exact cumulative amount.
- Multiple processed partial refunds sum correctly; pending, processing, needs-attention and failed refunds are excluded.
- A full cumulative processed refund sets `refunded`; a later failed refund must not undo a previously processed refund.
- Replaying the same webhook does not double-count.
- Delivering events out of order cannot let an older provider snapshot overwrite a newer one.
- A webhook arriving before the refund appears in the list API returns a retryable error; confirm Paystack retries it and that it later reconciles.
- An incomplete/failed refund-list page, more than 20 pages, malformed provider record, transaction mismatch, currency mismatch or total exceeding the original payment fails closed and does not alter the stored refund total.
- The service-role-only RPC rejects anon and authenticated callers.
- A refund webhook for an unknown transaction reference is not attached to another payment.

## Release checklist

- [ ] Complete automated source and migration validation on the active feature branch; do not create a routine draft-PR or review-stage handoff.
- [ ] Complete the test matrix above in isolated staging with Paystack test credentials.
- [ ] Verify Paystack webhook retry behaviour for retryable 5xx responses.
- [ ] Verify the Edge Function's configured signature scheme matches the actual webhook signature headers in the test account.
- [ ] Confirm payment/refund status transitions with the product owner and support process.
- [ ] Confirm monitoring and manual reconciliation steps for provider/API outages.
- [ ] Once feature-branch tests pass and protected security blockers are resolved, merge the validated feature work directly; production deployment remains a separate gate.
- [ ] Obtain separate explicit approval before applying migrations to production.
- [ ] Obtain separate explicit approval before deploying Edge Functions or changing Paystack live webhook settings.
- [ ] Perform a controlled live smoke test only after all prior gates pass; no live refund should be used as a casual test.

## Operational support guidance

- Do not tell a customer a refund is complete merely because a refund was requested or is pending/processing/needs-attention.
- A failed refund means the provider did not complete the customer refund; escalate for a safe retry/manual support process.
- A processed refund is provider-confirmed as processed; customer bank posting may still take additional business days.
- If provider history cannot be retrieved or conflicts with the database, preserve the last known payment record and escalate for manual reconciliation. Never guess a refund amount.

## Latest automated refund-claim recovery result — 25 December 2026

The active feature branch adds migration `20261225280000_reconcile_existing_paystack_refund_ids.sql` and isolated SQL regression test `supabase/tests/refund_claim_provider_id_test.sql`. An approved refund request that already has a Paystack provider refund ID is moved into lookup-only reconciliation; it must not issue a second provider refund submission. A first approved request with no provider refund ID is claimed once for submission. The claim RPC requires an active administrator session and AAL2 MFA.

The regression test passed in GitHub Actions run `51795317206`, including the existing-provider-ID recovery path and the first-submission claim path. The same workflow still fails its final, intentionally strict driver-payout finalization contract because the ten payout protections listed below are not yet implemented. This refund test result does not authorize production migration, Edge Function deployment, customer refunds, or live payouts.

The Cloudflare Pages feature preview for commit `e1f1770632d03a55f4d7b6ff5f02e940e6d2e619` deployed successfully at https://706d4a77.timovo.pages.dev. The production branch remains `main`; no production deployment or migration was performed.

## Additional hard stop — driver payout finalization

The current `admin-finalize-driver-payout` Edge Function (source SHA `d67148e7f87a2274df8e896369b789ed870f0309` on the active feature branch) is **not release-ready**. Keep live payouts disabled. The following source-level gaps must be corrected and independently tested before any payout finalization can be approved:

- The finalizer currently infers key mode with a `startsWith("sk_live_")` check instead of requiring the same strict `sk_(test|live)_[A-Za-z0-9]+` format used by recipient registration.
- It does not enforce `PAYSTACK_ALLOW_LIVE_PAYMENTS === "true"` when a live key is present.
- It accepts a missing Paystack transfer `domain`; the verified transfer domain must be present and exactly match the configured key mode.
- It must re-check the exact recipient code, transfer reference, transfer code, NGN currency and amount against the stored payout record before recording any terminal result.
- It reads a transfer in `otp` state but does not atomically claim it before calling Paystack. Two concurrent administrators or retries could attempt to finalize the same OTP. Add a database RPC that atomically changes `otp` to a short-lived `finalizing` state, binds the claim to the authenticated MFA administrator and an idempotency/claim token, and rejects a second claimant.
- Define safe recovery for timeouts after Paystack may have accepted the OTP: do not blindly submit the OTP again; verify provider transfer status and reconcile the claim before permitting a retry.
- Require an active MFA-authenticated admin session at the finalization RPC boundary, not merely a successful read of the payout queue.

Required regression coverage after the implementation is permitted:

1. Reject missing, malformed and unexpected Paystack secret-key formats.
2. Reject live key mode unless the explicit live-payment switch is enabled.
3. Reject a missing or mismatched transfer domain.
4. Reject mismatched reference, transfer code, recipient code, NGN currency and exact amount.
5. Prove a non-MFA session cannot finalize.
6. Prove two concurrent finalize requests cannot both claim the same OTP transfer.
7. Prove an expired claim can only be recovered after authoritative provider verification.
8. Prove a timeout never writes `success` or a paid ledger entry without authoritative verification.
9. Verify successful, pending, failed and reversed transfer outcomes are recorded idempotently.
10. Exercise the complete flow in an isolated Supabase test project with Paystack test credentials before any production approval.

**Implementation status:** This is a documented blocker, not a completed fix. The repository write safeguard previously prevented the required finalizer source change. Do not attempt to work around that safeguard or use another route to modify the protected function. Keep payouts and live payments disabled until the permitted change, regression tests and independent security validation are complete.

## Additional Paystack key-mode and response-domain hardening — 25 December 2026

The feature branch now applies a strict secret-key format check (`sk_test_...` or `sk_live_...`, with an alphanumeric suffix) consistently in checkout, payment-status verification and webhook processing. All three retain the explicit `PAYSTACK_ALLOW_LIVE_PAYMENTS === "true"` gate for live keys. Paystack verification responses for charge checkout, charge status, webhook charge events and webhook transfer events must explicitly report the expected `domain` (`test` or `live`); a missing or mismatched domain is rejected. The feature-branch `scripts/test_payment_integrity.mjs` asserts these requirements.

Validation on commit `4eaa20f2953bc2d0f3a17bb063bf2e08038bebf7`: workflow `51751339083` completed successfully. Deno type-checks for webhook, payment status, payment checkout, refund and payout functions passed; payment integrity contracts and checkout/status/webhook helper tests passed; disposable PostgreSQL checkout-concurrency and refund-reconciliation tests passed. The separate full-schema replay workflow `51751339103` also completed successfully, including all 31 job steps. These CI results do not test the protected `admin-finalize-driver-payout` production function or replace hosted staging.

These are source changes on `feat/passenger-saved-places-mainline` only. The connected production Edge Functions remain at their previously deployed versions; no Edge Function was deployed, no production secret was changed, and no real payment, refund or payout was initiated. Do not treat the Cloudflare frontend preview as a backend staging environment.


### Payout finalizer audit boundary — 25 December 2026

A fresh read-only inspection of `supabase/functions/admin-finalize-driver-payout/index.ts` confirmed the blocker remains in the active feature branch. The current implementation still:
- determines key mode with `startsWith("sk_live_")`, so malformed or unexpected key formats are not rejected by a strict parser;
- does not enforce `PAYSTACK_ALLOW_LIVE_PAYMENTS === "true"` before a live finalization request;
- accepts a missing transfer `domain` because it only rejects a present value that mismatches;
- has no atomic database claim that moves an OTP transfer into a single-claim `finalizing` lifecycle before the provider request;
- verifies reference, amount, currency and recipient code, but does not explicitly bind the returned transfer code to the stored transfer code;
- can receive a timeout after the provider accepted the OTP, so retries must be reconciled against authoritative provider status rather than blindly resubmitting.

The current `scripts/test_payment_integrity.mjs` does not read or assert the finalizer source. The successful payment CI run therefore must not be interpreted as finalizer coverage. The protected source write was not attempted again, and no alternate write path will be used.

### Atomic refund webhook transition validation — 25 December 2026

The atomic refund webhook transition migration and its isolated PostgreSQL fixture test now pass on feature-branch commit 1d5e919b8dca3291d18e9315b42c6b476b204998. GitHub Actions run 51777398657 completed successfully:

- Strict Paystack webhook, payment-status, checkout, refund and payout Edge Function type-checks passed.
- Payment/refund/payout contract assertions and checkout, status and webhook helper tests passed.
- Disposable PostgreSQL checkout concurrency and refund reconciliation tests passed.
- Atomic refund webhook transition tests passed, including service-role-only execution, stale-event rejection, allowed state transitions, terminal processed-state protection and idempotent duplicate handling.

The isolated SQL test creates its own refund-request fixture before applying the atomic transition migration, and checks final state after returning to the fixture-owner role. This is test-database validation only. It does not apply the migration to production, deploy an Edge Function, configure Paystack, or authorize a live refund. The payout finalizer blocker above remains unchanged and continues to block payout release.

### Repeated refund-claim regression and latest CI result — 25 December 2026

The refund-claim SQL regression was extended to call the claim RPC again after the first approved submission claim. The repeat call must return `action = 'reconcile'`, retain `request_status = 'processing'`, and preserve the exact original stable `refund_reference`; it must not grant a second submission. The test also retains the existing-provider-refund-ID lookup-only case and the first-claim submit case.

GitHub Actions runs `51800085112` (commit `66ca51f6502baa2830547132cdbb90c79caf44e3`) and `51800107623` (commit `2685041e8f7204af56ee08f88e1c5ce32252c533`) both completed the Deno checks, payment integrity checks, helper tests, checkout concurrency test, refund reconciliation SQL test, atomic refund webhook transition test, and the expanded refund-claim regression successfully. The expanded test explicitly reported: existing provider IDs and repeated claims are reconciliation-only; only the first approved claim may submit.

Both workflow runs then failed at the final driver-payout OTP finalization security contract. The contract reports ten missing protections: strict Paystack key parsing; explicit live-payment switch; mandatory exact transfer domain; exact stored transfer-code match; atomic one-time finalization claim; persisted `finalizing` state; claim migration; administrator MFA enforcement; active administrator session enforcement; and timeout reconciliation without blind OTP resubmission. The separate assertion that the finalizer does not record paid status from OTP acceptance alone passed.

This confirms the expanded refund-claim test is passing in the disposable PostgreSQL workflow, but the overall payment workflow remains failed and payout finalization remains blocked. Do not rerun by weakening the contract. The finalizer source-write safeguard remains in force; no bypass was attempted. No production migration, Edge Function deployment, Paystack setting, customer refund, or live payout was performed.

### Refund claim guard regression expansion — 25 December 2026

The isolated SQL test now additionally proves that an AAL1 administrator cannot claim a refund, an inactive TIMOVO session cannot claim a refund, and a claim exceeding the payment's remaining refundable balance is rejected. The balance fixture is inserted under the database-owner role, then the RPC is invoked under the authenticated role so the test exercises the actual execution grant boundary.

GitHub Actions run `51808422566` on feature commit `2be824c0bc4ed7e48bd68683f7c7fb963d4ed1f8` passed Deno type-checks for all payment and payout functions, payment integrity/helper tests, checkout concurrency, refund reconciliation SQL, atomic refund webhook transition SQL, and the expanded refund-claim SQL regression. The expanded regression reported: single-use claims, provider-ID and repeat calls reconciliation-only, and MFA/session/balance guards hold.

The overall workflow still fails only at the separate driver-payout OTP finalization contract, which continues to report ten missing finalization protections. No production database migration, Edge Function deployment, Paystack configuration, refund, or payout was performed.
