# TIMOVO Paystack payment and refund test / release plan

Status: preparation only. This document does not authorize production changes.
Last reviewed: 28 December 2026.

## Current release boundary

- Payment and payout implementation is being reviewed in TIMOVO PR #136 on branch `product/complete-workspace-structure`.
- Do not merge PR #136, apply migrations, deploy Supabase Edge Functions, change Cloudflare Pages production, configure a live Paystack webhook, initiate a refund, or send a driver payout without the user's separate explicit approval for that action.
- No dedicated TIMOVO Supabase staging project/branch is confirmed in the current build record. Verify the actual environment before testing; never use the EquipMarket project as TIMOVO staging.
- New payment, refund and payout code remains source-only until deliberately deployed to an isolated test environment and verified.
- Do not use Netlify previews or Netlify deployment workflows for TIMOVO. The intended hosting workflow is Cloudflare Pages.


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

- [ ] Review the complete PR diff and all SQL migrations.
- [ ] Complete the test matrix above in isolated staging with Paystack test credentials.
- [ ] Verify Paystack webhook retry behaviour for retryable 5xx responses.
- [ ] Verify the Edge Function's configured signature scheme matches the actual webhook signature headers in the test account.
- [ ] Confirm payment/refund status transitions with the product owner and support process.
- [ ] Confirm monitoring and manual reconciliation steps for provider/API outages.
- [ ] Obtain explicit approval to merge TIMOVO PR #136.
- [ ] Obtain separate explicit approval before applying migrations to production.
- [ ] Obtain separate explicit approval before deploying Edge Functions or changing Paystack live webhook settings.
- [ ] Perform a controlled live smoke test only after all prior gates pass; no live refund should be used as a casual test.

## Operational support guidance

- Do not tell a customer a refund is complete merely because a refund was requested or is pending/processing/needs-attention.
- A failed refund means the provider did not complete the customer refund; escalate for a safe retry/manual support process.
- A processed refund is provider-confirmed as processed; customer bank posting may still take additional business days.
- If provider history cannot be retrieved or conflicts with the database, preserve the last known payment record and escalate for manual reconciliation. Never guess a refund amount.
