# TIMOVO Paystack payment and refund test / release plan

Status: preparation only. This document does not authorize production changes.

## Feature-branch Paystack verification hardening — CI passed

On 2026-12-26, the feature branch was hardened so transaction verification in `paystack-webhook/helpers.ts` accepts only recognized `sk_test_` or `sk_live_` key modes and requires the provider's `data.domain` to exactly match that key mode. Missing or mismatched domains fail closed. The webhook's direct `charge.success` verification now also requires an exact provider domain instead of accepting an omitted domain. The driver-payout finalization handler was deliberately not modified.

The isolated payment workflow completed successfully in GitHub Actions run **51957042461** (run 698). It passed all three Edge Function type checks, payment checkout helper tests, payment-status helper tests, Paystack signature/refund helper tests (including new missing-domain, wrong-domain and invalid-key cases), checkout concurrency SQL tests, and refund reconciliation SQL tests. No live Paystack request, real transfer, production database write or deployment was performed.

This is a verified improvement to the webhook/transaction verification paths only. Driver payout finalization remains a separate release blocker: its missing independent live-payment gate, optional domain validation, optional provider transfer-code check, lack of an atomic pre-provider claim, and uncertain-timeout reconciliation behavior still require a separately authorized remediation and isolated concurrency/retry tests.

## Current release boundary

- Keep all payment changes on `feat/vehicle-verification-foundation` until reviewed.
- Do not merge PR #2, apply migrations, deploy Edge Functions, configure a live Paystack webhook, or initiate a refund without explicit approval.
- TIMOVO currently has no dedicated Supabase staging project/branch. EquipMarket is a separate production project and must not be repurposed as staging.
- The refund reconciliation migration `202612100014_paystack_refund_reconciliation.sql` must be tested against a non-production database before it is applied to production.
- The webhook and migration are source changes only until those steps are deliberately completed.

## Read-only driver-payout finalization security audit

Audit date: 2026-12-26. The current `supabase/functions/admin-finalize-driver-payout/index.ts` was inspected without modification (source revision `d67148e7f87a2274df8e896369b789ed870f0309`). Driver payout finalization remains a release blocker. The current handler has useful protections—POST-only requests, origin allow-list, bounded request body, UUID/OTP validation, verified user and active session, admin queue RPC, recipient lookup, Paystack verification of reference/amount/NGN/recipient, and reconciliation RPC—but the following safeguards are not established by the current code. The separate `paystack-webhook` handler already requires a recognized `sk_test_`/`sk_live_` key and an explicit `PAYSTACK_ALLOW_LIVE_PAYMENTS=true` gate for live mode. That protection is not present in `admin-finalize-driver-payout`; the live-payment gate must cover every endpoint capable of moving money, not only incoming payment webhooks:

1. **No explicit live-payment kill switch.** The handler derives an expected test/live domain from the secret-key prefix, but does not require an independent `PAYSTACK_ALLOW_LIVE_PAYMENTS=true` release gate before calling Paystack.
2. **Provider domain is not mandatory.** In the payout handler, the condition only rejects a domain mismatch when `tx.domain` is present. The separate `paystack-webhook` charge-success verification has the same optional-domain pattern. Require an exact provider-reported match to the expected `test` or `live` domain in every payment-verification path; a missing domain must fail closed.
3. **Provider transfer code is not mandatory and exact.** The reconciliation call falls back to the stored transfer code when the verified provider response omits `tx.transfer_code`; the verified response should contain and exactly match the expected provider transfer code.
4. **No atomic finalization claim is visible before the external Paystack call.** Two concurrent authorized requests could both observe the same `otp` queue row and attempt finalization. The existing `admin_claim_driver_payout_transfer` RPC in migration `20261223045500_driver_payout_transfer_initiation_claim.sql` only claims a `prepared` transfer by moving it to `initiating`; it does not claim or serialize the later OTP-finalization step. A separate database-backed finalization claim/lease and compare-and-set transition must serialize that operation before contacting Paystack.
5. **Timeouts require authoritative reconciliation before retry.** A timeout after Paystack may have accepted the OTP must not permit a blind second finalize request. The system needs an authoritative transfer-status reconciliation path and a durable `finalizing/unknown` state with safe operator recovery.
6. **Concurrency and failure tests are release requirements.** Test simultaneous admins, repeated submissions, provider acceptance followed by client timeout, verification timeout, mismatched/missing domain, missing/mismatched transfer code, and database reconciliation failure. Assert that no path creates a duplicate transfer or records a payout as paid without provider-confirmed success.

Do not weaken or bypass this handler to work around these gaps. Any future remediation must preserve existing admin MFA/session checks, use a database-enforced atomic claim, and be tested against a disposable Supabase project with Paystack test credentials before a separate review and explicit release approval. No live transfer or payout is authorized by this audit.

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
- [ ] Obtain explicit approval to merge PR #2.
- [ ] Obtain separate explicit approval before applying migrations to production.
- [ ] Obtain separate explicit approval before deploying Edge Functions or changing Paystack live webhook settings.
- [ ] Perform a controlled live smoke test only after all prior gates pass; no live refund should be used as a casual test.

## Operational support guidance

- Do not tell a customer a refund is complete merely because a refund was requested or is pending/processing/needs-attention.
- A failed refund means the provider did not complete the customer refund; escalate for a safe retry/manual support process.
- A processed refund is provider-confirmed as processed; customer bank posting may still take additional business days.
- If provider history cannot be retrieved or conflicts with the database, preserve the last known payment record and escalate for manual reconciliation. Never guess a refund amount.

## Expanded read-only audit of all Paystack money-moving endpoints — 26 December 2026

A follow-up source audit inspected the complete Edge Function set for checkout, refund, driver payout initiation, and driver payout finalization. No handler was changed and no provider request was made.

The passenger checkout, payment-status, refund submission, and incoming webhook handlers contain the shared explicit live-payment gate and recognized test/live key-mode checks. The webhook also has exact provider-domain enforcement from the earlier feature-branch hardening.

The audit found additional release blockers in the two driver payout endpoints:

### Driver payout initiation — additional blockers

File: supabase/functions/admin-initiate-driver-payout/index.ts (read-only inspection).

- It checks that a Paystack secret exists but does not require the shared PAYSTACK_ALLOW_LIVE_PAYMENTS=true gate before calling the transfer API.
- It infers the expected provider domain from the key prefix but does not first reject an unrecognized key mode.
- Its verification accepts a missing provider domain because the mismatch check is conditional on tx.domain being present.
- It does not require the verified response to contain an exact provider transfer code before recording the event; it falls back to the initiation response and can still pass an empty string.
- It does have a database claim for the prepared-to-initiating stage, which is useful, but this does not solve the separate OTP-finalization serialization gap below.

### Driver payout OTP finalization — previously identified blockers confirmed

File: supabase/functions/admin-finalize-driver-payout/index.ts (read-only inspection).

- No explicit independent live-payment kill switch.
- Unrecognized key modes are not rejected before Paystack calls.
- Missing provider domain is accepted.
- Missing verified provider transfer code can fall back to the stored transfer code.
- No database-enforced atomic claim/lease is acquired before the external OTP finalization request.
- Timeout after provider acceptance needs durable unknown/finalizing state and authoritative reconciliation before retry.

The earlier six-point audit therefore understated the complete payout risk: both payout endpoints need the shared live-payment gate and strict provider identity/domain verification, while the initiation endpoint also needs a mandatory provider transfer-code check. Finalization additionally needs atomic concurrency protection and safe uncertain-timeout handling.

**Release rule:** keep all driver payout initiation and finalization unavailable for live money movement until these gaps are remediated and tested together. Do not bypass either endpoint, and do not modify the protected OTP-finalization handler or create an alternate payout route without the user's explicit authorization. Any future remediation must preserve admin MFA and active-session checks, claim state atomically in the database before contacting Paystack, and test concurrency, duplicate submissions, missing/mismatched provider fields, timeouts, and reconciliation failures against disposable Supabase and Paystack test environments.

No payout, live transfer, customer-data operation, production database write, merge, or deployment was performed during this audit.

**Payout endpoint CI coverage — 26 December 2026:** The Paystack reconciliation workflow now type-checks both driver payout initiation and OTP-finalization Edge Functions, in addition to checkout, payment-status and webhook handlers. Changes to either payout endpoint are included in both push and pull-request path filters. Run **51962508121** passed all five Edge Function type checks, checkout/payment helper tests, Paystack webhook helper tests, checkout concurrency SQL tests, and refund reconciliation SQL tests. This validates compilation and existing tests only; it does not resolve the payout live-gate, provider-domain/transfer-code, OTP atomic-claim, or uncertain-timeout release blockers documented above.


## Refund submission domain verification hardening — 26 December 2026

The refund submission/reconciliation handler now uses a shared strict Paystack key-mode parser. It rejects malformed or unrecognised secret-key modes, preserves the explicit live-payment flag, and requires the provider transaction domain to be present and exactly match the selected test/live key mode during both existing-refund lookup and authoritative refund-history reconciliation. This closes a missing-domain acceptance gap in refund verification; it does not resolve the separate driver payout initiation/finalization blockers above.

Regression coverage now includes recognised/unrecognised key modes, exact live-flag matching, missing/wrong provider domains, refund identity matching, and authoritative refund-history validation. The Paystack reconciliation workflow includes the refund endpoint and shared mode helpers in push/PR path filters and runs their Deno type checks/tests.

- Refund submission recovery run **51963521549** passed: refund Edge Function type check, lookup/identity helper tests, isolated PostgreSQL claim-state/privilege tests, and the existing-provider-refund-ID no-resubmission regression.
- Payment reconciliation run **51963678104** passed: all five Edge Function type checks (driver payout initiation/finalization, refund submission, webhook, payment status and checkout), strict key-mode/domain tests, refund reconciliation helper tests, webhook/checkout/payment-status helper tests, checkout concurrency SQL and refund reconciliation SQL.

These are mocked-provider and disposable local PostgreSQL tests. No live Paystack API call, customer refund, payout, production database write, migration, deployment or production secret change was performed. The payout endpoints remain blocked for live transfers until their separate release blockers are fixed and authorized.


## 26 December 2026 — payout initiation claim and reconciliation RPC source confirmation

A second read-only source pass inspected `20261223045500_driver_payout_transfer_initiation_claim.sql` and the current payout initiation Edge Function. It confirms the initiation path has protections that must be preserved during any OTP-finalization remediation:

- `admin_claim_driver_payout_transfer(uuid)` performs a single conditional update from `prepared` to `initiating`; a second caller cannot claim the same transfer.
- The claim RPC checks the active TIMOVO session, authenticated user, admin allow-list membership and JWT AAL2, and grants execution only to `authenticated`.
- The initiation Edge Function checks the Paystack key mode and the independent `PAYSTACK_ALLOW_LIVE_PAYMENTS` gate before the provider mutation.
- Provider timeout leaves the transfer in `initiating` and returns a reconciliation instruction rather than resetting it to `prepared`.
- `record_paystack_driver_transfer_event` is restricted to `service_role` and locks the transfer row with `FOR UPDATE` before applying a provider event.

This confirms the primary remaining atomicity gap is specifically the later OTP-finalization call: the existing initiation claim only transitions `prepared` to `initiating` and does not serialize two OTP-finalization requests for an `otp` transfer. The event RPC's row lock serializes database event writes, but it does not prevent two external Paystack finalize calls that happen before either event is recorded. A dedicated finalization claim/lease must be designed around the current state machine and preserve the existing initiation and MFA protections.

The event RPC also merits a separate state-transition test matrix. Its current terminal-state guard protects a recorded `success` from later non-reversal events and protects `reversed` from non-reversal events; a verified reversal is intentionally permitted after success. Tests must explicitly distinguish a legitimate provider-confirmed reversal from stale, duplicate or out-of-order webhook/finalizer events and assert compensation accounting remains idempotent.

This is a source-level confirmation only. No payout SQL, Edge Function, database, Paystack account, production setting or deployment was changed. Live payouts remain disabled pending a separately authorized OTP-finalization remediation and isolated concurrency/reconciliation tests.


## Public trip-share protection and staged cutover — 26 December 2026

The public trip-share page now calls the `public-trip-share` Edge Function instead of invoking `get_public_trip_share` directly through the anonymous REST RPC. The function validates the 64-character token format, hashes the token with SHA-256, enforces a database-backed limit of 12 requests per token per minute, uses no-store responses, and does not log the bearer token. The existing 15-second page refresh is retained.

The rate-limit foundation and direct-RPC permission cutover are deliberately separate migrations:

- `20261226190000_public_trip_share_rate_limit.sql` creates the private digest-keyed rate-limit table and service-role-only atomic quota function.
- `20261226191000_retire_direct_public_trip_share_rpc.sql` revokes direct `PUBLIC`, `anon` and `authenticated` execution only after the new Edge Function and updated page have been deployed and verified.

Regression coverage checks the original trip-share token/expiry/revocation/location-freshness contract, passenger ownership RPC grants, rate-limit threshold and cleanup, service-role-only grants, staged direct-RPC cutover, Edge Function routing/configuration, no-store responses and the existing page refresh interval.

GitHub Actions run **51979057627** (feature-branch run 2548, commit `74f0944759c93b74f57a50bac5d156cbdc20887c`) passed the complete workflow, including the protected public trip-share contract test. This is CI evidence only. Neither migration has been applied to the hosted database, the Edge Function/page have not been deployed, and no existing anonymous permission has been revoked. The cutover remains blocked until a compatible deployment is verified.

## Next payout remediation sequence — no production changes authorized

The next technical priority is the separate OTP-finalization race in `admin-finalize-driver-payout/index.ts`. The existing initiation claim only serializes `prepared → initiating`; it does not serialize concurrent OTP finalization requests after the transfer reaches `otp`. The event RPC's `FOR UPDATE` lock protects database writes after provider calls, not the external Paystack calls themselves.

Before changing the protected finalization handler, the safe design and tests must establish:

1. An atomic, MFA- and active-session-gated claim for an `otp` transfer, bound to its exact transfer row and provider transfer code.
2. A durable in-progress/unknown state that remains locked after network timeout, process crash, provider acceptance without a verified response, or local reconciliation failure. No blind second OTP call is permitted.
3. A narrowly scoped release/retry path only after a definitive provider response proves the OTP attempt was rejected without finalizing the transfer; ambiguous responses remain locked for authoritative reconciliation.
4. Exact Paystack reference, NGN amount, recipient, required transfer code and mandatory provider domain verification, plus the shared independent live-payment kill switch and rejection of unknown key modes.
5. Concurrency tests proving two simultaneous administrators cannot issue two external finalization calls; duplicate, stale, reversed and out-of-order event tests; timeout/recovery tests; and idempotent cancellation-compensation accounting.

The protected OTP-finalization source remains unchanged pending explicit authorization. Do not apply a migration, deploy an Edge Function, enable live payouts, or perform a provider transfer as part of this feature-branch work.


## Hosted Supabase read-only verification — 26 December 2026

A read-only check of the connected hosted Supabase project confirms the rollout has not occurred:

- The deployed Edge Function list does **not** yet contain `public-trip-share`. The existing `admin-finalize-driver-payout` is active at version 1 with JWT verification enabled.
- Fetching the deployed `admin-finalize-driver-payout` source confirms the live version still has the audited gaps: it calls Paystack OTP finalization without first acquiring an atomic database claim; it does not use the shared strict key-mode parser or independent live-payment gate; its verification accepts a missing provider domain; and it falls back to the stored transfer code when the verified response omits one. The protected source was not changed.
- Current Supabase security findings still include one anonymous-executable SECURITY DEFINER function: `public.get_public_trip_share(text)`. This is the expected outstanding direct-RPC exposure until the new Edge Function and page are deployed and verified, after which the separate retirement migration can be applied.
- The security advisor also reports leaked-password protection disabled and 80 authenticated-executable SECURITY DEFINER functions. These findings require function-by-function authorization review; the count alone does not prove all 80 are exploitable, because many enforce admin, ownership, MFA or active-session checks internally. The prior source audit grouped the known functions by intended authorization boundary; do not mass-revoke grants without checking every client callsite and function body.

No Edge Function was deployed, no migration or permission change was applied, no auth setting was changed, and no payout or Paystack request was made. The immediate sequence remains: (1) complete a safe atomic OTP-finalization design and isolated concurrency tests; (2) only then authorize and update the protected finalizer; (3) verify it in an isolated test environment with Paystack test credentials; (4) separately deploy and verify public trip-share routing before retiring its direct anonymous RPC; and (5) address remaining Auth and SECURITY DEFINER findings by verified callsite-aware changes.


The production-repository cross-check also confirms `main` still contains the old `trip-share.html` client call to `/rest/v1/rpc/get_public_trip_share` (blob `ccd1409982590ea6025891b9cf94deb3816003ed`). The feature branch contains the protected Edge Function route, but it has not been merged to `main`; the hosted project does not list the new function. Therefore, **do not apply the direct-RPC retirement migration**. The currently live client and database grant still depend on the old route.
