# TIMOVO Technical Reliability and Performance Review

**Date:** 7 December 2026  
**Scope:** Read-only Supabase database/index/publication review, recent service-log aggregate, active Edge Function source, and feature-branch frontend source.  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Production changes:** None. No database schema, index, function, configuration, account, or deployment was changed.

## Executive summary

The database has useful indexes for customer booking history, city/status booking lookups, driver offers, trip messages, notifications, and live locations. The relevant realtime tables are included in the `supabase_realtime` publication. The active payment Edge Functions are deployed with JWT verification enabled for checkout and disabled for the provider webhook, as expected for a signed webhook endpoint.

However, this is not evidence of capacity or resilience under real traffic. The project has very little application data, no meaningful load-test evidence, and the feature-branch frontend does not implement explicit browser online/offline or visibility recovery handlers. The frontend also loads Supabase JS from a floating major-version CDN URL. Payment checkout still has a concurrency/idempotency race identified in the separate payment audit.

## Positive findings

1. **Core lookup indexes exist.** Bookings have indexes for customer history, city/status queues and driver lookup. Driver offers have indexes for booking/status and driver/status. Chat, notifications and driver locations have useful lookup indexes.
2. **Realtime publication is configured.** `bookings`, `driver_offers`, `notifications`, `driver_locations`, `trip_messages`, `driver_verification_documents`, and `trip_safety_reports` are in `supabase_realtime`.
3. **Payment endpoint auth modes are deliberate.** `trip-payment-checkout` is active with `verify_jwt=true`; `paystack-webhook` is active with `verify_jwt=false`, and the webhook source verifies a signature before processing.
4. **Checkout calculates the amount from the server-side accepted fare.** The client submits a booking ID and idempotency key; the function loads the booking and uses `agreed_fare` rather than trusting a client amount.
5. **The recent log aggregate showed no parsed 5xx status counts** across the sampled service sources. This is a limited observation, not a guarantee that requests are succeeding or that logs cover all relevant failures.

## Reliability and performance risks

### 1. No demonstrated load capacity
Current application tables contain only a very small number of rows; most operational tables have no recorded activity in the current snapshot. PostgreSQL query statistics mostly reflect schema/migration or test statements with very few calls. There is no evidence here for concurrent ride volume, peak driver matching, realtime fan-out, or payment throughput. Do not publish capacity claims until controlled load tests have been run.

### 2. Frontend network recovery is incomplete
The feature-branch source has no explicit `online`, `offline`, or `visibilitychange` handlers and no general retry/reconnect strategy. Supabase Realtime can reconnect internally, but the app should still detect stale data, show connection status, refresh authoritative state after reconnect, and avoid blindly repeating non-idempotent writes. A browser tab suspended by iOS or Android may resume with outdated trip data.

### 3. Floating Supabase JS CDN dependency
The frontend loads `@supabase/supabase-js@2` without pinning a tested patch version. Pin a specific reviewed version and upgrade deliberately after regression tests. A floating dependency can change behavior without a repository commit.

### 4. Missing foreign-key index on payment payer
The foreign key `trip_payment_attempts.payer_id` has no supporting index in the inspected index set. Add an index after backup and migration review; this helps payer-specific lookup and parent-row maintenance. This is a small, low-risk performance improvement but still requires migration/testing.

### 5. Payment checkout concurrency remains a release blocker
The deployed checkout function checks for an existing pending attempt and then inserts a new attempt. Concurrent requests with different idempotency keys can both pass the initial check. The unique idempotency-key constraint does not prevent different keys for the same booking. Add a database-enforced one-active-attempt-per-booking rule or a transaction/locking RPC, and make safe retries return the existing attempt. This finding is detailed in the payment security review.

### 6. Payment completion does not yet demonstrate end-to-end trip state
The webhook verifies the provider transaction and marks the payment attempt succeeded. The reviewed code does not update a canonical paid state on the booking. Confirm how the customer and driver UI learn that the trip is paid, prevent duplicate fulfilment, and reconcile a successful provider charge if the database update fails or webhook delivery is delayed.

### 7. Realtime channel lifecycle and stale-state handling
The frontend has a small number of realtime subscriptions and removes trip chat channels when the signed-in user changes. Add explicit tests for component/tab lifecycle, channel cleanup on trip end, reconnect after network switching, stale location timestamps, duplicate events, and missed events followed by a full refresh. Do not treat a realtime event as the sole source of truth for payment or trip state.

### 8. Logs are not a load test
The recent aggregate contained service log entries, but a low observed error count on a low-activity system does not establish successful end-to-end booking or payment completion. Inspect request-level error rates, latency percentiles and function failures during controlled tests, with secrets and personal data excluded from logs.

## Recommended reliability work

1. Pin the Supabase JS client to a tested exact version.
2. Add a visible online/offline/stale-connection indicator and safe reconnect refresh logic.
3. Add idempotency and duplicate-submit protection to booking, vehicle registration, chat and payment actions.
4. Fix payment one-active-attempt concurrency and paid-state reconciliation before enabling live money.
5. Add the missing `trip_payment_attempts(payer_id)` index in a reviewed migration after a database backup is available.
6. Build automated tests for RLS, realtime reconnect, missed events, duplicate requests, network timeouts, and recovery after browser suspension.
7. Run controlled load tests with realistic numbers of passengers, drivers, pending bookings, offers, messages and concurrent realtime subscribers.
8. Measure p50/p95/p99 request latency, database query latency, Edge Function errors, realtime delivery delay and client reconnect recovery.
9. Define graceful degradation: if maps/realtime are unavailable, preserve booking status, chat where possible, cancellation and emergency guidance without displaying stale location as live.
10. Export and restore-test the database and separately back up private Storage objects before any production schema changes.

## Current observations

- Application table sizes and row estimates are very small; these are not capacity measurements.
- Core operational tables are mostly empty in the inspected snapshot.
- The realtime publication includes the principal trip-related tables.
- One missing foreign-key index was confirmed: `trip_payment_attempts.payer_id`.
- The frontend has no explicit online/offline/visibility recovery handlers.
- Two payment Edge Functions are active; checkout requires JWT verification and the webhook verifies provider signatures in its source.

## Limitations and release gate

This review did not run load tests, synthetic monitoring, browser automation, device tests, chaos tests, payment transactions, or realtime reconnect tests. Log aggregates are not proof of zero failures. No production changes were made. Do not merge or deploy on the basis of this review. Complete the payment concurrency fix, backup/restore test, mobile network recovery tests, and a measured load test before release approval.
