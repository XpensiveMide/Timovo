# TIMOVO API Security, Abuse Resistance and Reliability Review — 2026-12-09

## Scope
Read-only inspection of the active Supabase Edge Function inventory and source for `trip-payment-checkout` and `paystack-webhook`, selected database catalog metadata, and the previously inspected feature-branch application source. No requests were sent to payment endpoints, no webhook replay or load test was attempted, no secrets were read, and no SQL writes, code edits, deployments, billing changes, or production configuration changes were made.

This is a static review of the two deployed Edge Functions and selected database metadata, not a full network penetration test or availability/load test.

## Executive summary
Positive controls:
- `trip-payment-checkout` is active with JWT verification enabled.
- The function independently validates the bearer token using Supabase Auth, checks booking ownership, requires accepted status, an assigned driver, NGN currency, and uses the server-side agreed fare.
- `paystack-webhook` is active with JWT verification disabled, which is appropriate for a provider webhook only because it performs its own signature verification.
- The webhook verifies the transaction independently with Paystack and checks reference, status, amount and currency before marking the attempt succeeded.
- The webhook handles already-succeeded attempts idempotently.

Important gaps:
- No application-level rate limiting or abuse throttling was identified in either function's inspected source.
- Checkout's OPTIONS preflight response reflects the request Origin, even though ordinary responses restrict allowed origins. This is inconsistent CORS handling and should be tightened.
- Checkout parses the request body without an explicit byte-size cap.
- The checkout's pending-attempt lookup and insert are not atomic. Concurrent calls can create multiple attempts; this matches the previously documented payment idempotency race.
- The webhook reads the full request body without an explicit size cap.
- No dedicated rate-limit/throttle table or extension was identified in the selected metadata. This does not prove the platform gateway has no upstream protection; dashboard-level gateway limits were not inspected.
- No load, failover, alerting, backup restore, or synthetic abuse tests were executed.

## Findings

### NET-01 — No function-level rate limiting observed
**Priority: High before public launch.**

Neither inspected Edge Function contains an application-level per-user, per-booking, per-IP, or global request throttle. The checkout requires authentication and booking ownership, which limits what an attacker can do, but does not prevent repeated valid requests, resource exhaustion, or payment-initialization bursts. The webhook validates signatures, but a burst of valid/replayed provider events can still consume function and verification capacity.

**Recommendation:** Add layered, low-cost controls after a verified backup and isolated test environment:
- Per-authenticated-user and per-booking checkout limits;
- A global provider-call budget and concurrency cap;
- Webhook event deduplication and bounded retry/backoff;
- Request-size and execution-time bounds;
- Monitoring for spikes, repeated failures and duplicate attempts.
Use an atomic database operation or unique constraints for idempotency, not only a client-supplied key. Do not assume IP-only throttling is sufficient behind proxies or mobile networks.

### NET-02 — CORS preflight reflects arbitrary Origin
**Priority: Medium.**

In `trip-payment-checkout`, normal replies allow the production origin and matching TIMOVO Pages preview subdomains. However, the OPTIONS branch returns `Access-Control-Allow-Origin: origin` using the request's Origin without applying the same allow-list. This is inconsistent and unnecessarily permissive. CORS is not authentication and does not replace the JWT/ownership checks, but inconsistent preflight behavior increases the exposed browser surface and makes policy harder to audit.

**Recommendation:** Apply the exact same allow-list to OPTIONS and normal responses. Return no permissive CORS headers for unknown origins. Keep authentication and ownership validation regardless of CORS.

### NET-03 — No explicit request-body size limits
**Priority: Medium.**

Both functions read/parse request bodies without an explicit application-level maximum size. Checkout only needs a small JSON object containing booking ID and idempotency key. The webhook needs a bounded provider event payload. Unbounded body reads can waste memory and execution time.

**Recommendation:** Reject oversized Content-Length values early and enforce a streaming byte cap even when Content-Length is absent or incorrect. Validate content type and strict JSON schema. Apply a reasonable provider-specific webhook limit only after confirming actual Paystack event payload sizes.

### NET-04 — Checkout idempotency is not concurrency-safe
**Priority: High; previously identified payment correctness risk.**

Checkout accepts a caller-provided idempotency key, checks for an existing pending attempt, and then inserts a new attempt. The read and insert are separate operations; simultaneous requests can pass the read before either inserts. The unique constraint/index inventory query did not return a usable index listing in this inspection, so the existence of a unique idempotency constraint is unverified here. A prior payment review also found no confirmed unique provider-reference constraint.

**Recommendation:** Enforce idempotency with a database uniqueness rule over the correct scope and an atomic create-or-return operation. The server should derive or validate a stable key bound to user + booking + payment intent. A second checkout must not create a new attempt if a successful attempt already exists. Test simultaneous calls and retries in an isolated restored database.

### NET-05 — Webhook authentication design is strong in principle but needs replay and duplicate-event tests
**Priority: Medium.**

The webhook:
- checks POST method;
- validates timestamped HMAC-SHA512 signatures when the new signature format and webhook secret are present;
- permits a legacy HMAC signature fallback;
- uses constant-time comparison;
- accepts only `charge.success`;
- independently verifies the transaction with Paystack;
- checks reference, currency and exact amount;
- conditionally updates only a pending attempt;
- returns success for already-succeeded attempts.

These are meaningful controls. Static inspection does not establish how the provider retries, whether old signed events can be replayed within the accepted time window, whether concurrent duplicate deliveries are harmless in all races, or whether every failure path is monitored.

**Recommendation:** Add synthetic signed-event tests for invalid signatures, stale timestamps, duplicate deliveries, concurrent duplicate deliveries, unknown references, mismatched amount/currency, provider timeout, database timeout, and retry after transient failure. Persist provider event identifiers if available and enforce uniqueness. Preserve the existing signature and independent verification checks.

### NET-06 — Edge Function secrets are used server-side; no secret value was exposed in inspected source
**Priority: Positive control.**

The functions retrieve Paystack and Supabase service credentials from the server environment. The inspected function source did not hardcode secret values. No secret values were queried or disclosed. Keep service-role and Paystack secrets out of browser code, Git history, logs and client responses.

### NET-07 — Platform-level availability and alerting not verified
**Priority: High operational launch gate.**

The review did not verify gateway-level rate limits, Edge Function concurrency/quotas, log retention, alert routing, uptime monitoring, database connection headroom, provider outage behavior, or backup restoration. The catalog query found `pg_stat_statements`; it did not confirm an application rate-limit scheduler. A platform metadata inspection cannot prove service availability.

**Recommendation:** Document free-tier limits and test graceful degradation. Add operational alerts for function error rates, database failures, payment verification backlog, webhook failures and abnormal request volume using available no-cost platform capabilities. Establish a human owner and escalation process before promising live support or 24/7 availability. Never show a booking or payment as successful solely because the browser returned from a provider.

## Recommended implementation order
1. Complete database, Auth and Storage backup and isolated restore.
2. Build a non-production test harness and synthetic users.
3. Fix atomic checkout idempotency and successful-payment duplicate prevention.
4. Align CORS preflight and normal response allow-lists.
5. Add request-size/schema bounds and layered rate limits.
6. Add webhook deduplication, bounded retries and monitoring.
7. Test concurrency, replay, abuse, provider outages, database outages and recovery.
8. Review gateway quotas/limits and publish an honest support/availability policy.
9. Obtain explicit owner approval before production rollout.

## Status
- Read-only static review only.
- No payment endpoint invoked, no webhook replay, no load test, no secret values accessed.
- No SQL write, code change, deployment, payment, billing or infrastructure action.
- Full database/Auth/Storage backup and isolated restore remain incomplete.
- All findings require isolated validation before any production change.
