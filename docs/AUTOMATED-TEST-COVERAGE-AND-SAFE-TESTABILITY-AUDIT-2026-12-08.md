# TIMOVO automated-test coverage and safe-testability audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Scope:** Read-only inspection of repository tree, front-end entry point, README and service worker.  
**Production safety:** No tests were executed against production, and no database, booking, payment, account, Storage or deployment state was changed.

## 1. Test infrastructure found

The feature branch tree contains 129 paths, but no paths matching conventional test or end-to-end locations such as `tests/`, `__tests__/`, `*.spec.*`, `*.test.*`, `e2e/`, Playwright, Vitest, Jest or Cypress. No package manifest or test-runner configuration is present in the inspected tree.

The main application is a 94,797-character `index.html` with embedded application code and Supabase client integration. This means critical workflows are not currently represented by a discoverable, repeatable automated test suite in this repository.

The checked-in `README.txt` still describes the site as a front-end prototype that does not create real bookings, GPS, payments or driver verification and gives old setup steps for a separate Netlify site and new Supabase project. That description conflicts with the current connected Supabase/Cloudflare implementation and should be treated as stale documentation, not as an accurate statement of live capability.

The current `sw.js` is a minimal cache-first service worker with a fixed cache name `timovo-prototype-v1`. No automated tests were found for cache upgrade, offline recovery or stale application assets.

## 2. Critical workflows that need isolated tests

| Priority | Scenario | Required invariant |
|---|---|---|
| P0 | Two drivers accept the same booking concurrently | Exactly one driver is assigned; no second active trip is created |
| P0 | One driver accepts two bookings concurrently | At most one active trip per driver |
| P0 | Customer double-taps or retries booking creation | One logical request creates at most one booking |
| P0 | Driver changes vehicle after offer/acceptance | Passenger sees the exact approved vehicle bound to that booking; identity cannot silently change |
| P0 | Driver vehicle is unapproved, suspended or expired | Vehicle cannot be offered or assigned |
| P0 | Cancellation races with acceptance or trip start | One valid state transition wins; no contradictory booking/payment state |
| P0 | Payment webhook delivered repeatedly or after cancellation | One idempotent financial result; cancelled booking is not silently revived |
| P1 | Network drops after server commits a mutation | Client reconciles server state without creating a duplicate |
| P1 | Driver GPS pauses, becomes stale or resumes | Passenger sees a clear stale state; expired location is not presented as live |
| P1 | User changes account or trip ends while realtime is connected | Old trip data/channels are no longer accessible |
| P1 | Safety report is submitted and reviewed | Evidence is retained appropriately; reviewer action is auditable |
| P1 | Passenger and driver conduct complaints | Both sides have fair reporting, review and appeal paths |
| P1 | Service worker update/offline restore | New version replaces old cache safely; trip-critical actions never pretend to work offline |

These are proposed test cases, not claims that the tests already exist or pass.

## 3. Safe testing boundary

Tests must run against a dedicated isolated Supabase project or disposable local database with synthetic users, vehicles, bookings and payment-provider mocks. Never point test scripts at the production project or real Paystack credentials.

Before any future test execution:
1. Establish the full database and Storage backup and prove an isolated restore (Phase 0 remains blocked).
2. Create a separate test environment with synthetic data only.
3. Mock payment initialization and webhook delivery; never charge real cards.
4. Make concurrency tests use independent database sessions and explicit barriers so race conditions are reproducible.
5. Assert both database state and user-visible outcomes after each test.
6. Keep test cleanup scoped to synthetic test IDs; never run broad deletes.

## 4. Recommended implementation order

1. Add a small test harness and document a test-only environment contract.
2. Start with database/RPC integration tests for booking idempotency, acceptance concurrency, one-active-trip enforcement and state-transition races.
3. Add vehicle approval and immutable booking-vehicle snapshot tests.
4. Add payment idempotency and webhook/cancellation race tests using mocks.
5. Add browser-level passenger/driver tests for vehicle identity, reconnect/stale GPS, safety reporting and account separation.
6. Add service-worker cache-upgrade and offline-state tests.

Do not add a test dependency or modify application behaviour in this audit. First recover migration provenance and establish a safe isolated database. Any future code change should be a separate reviewed feature-branch commit, followed by test results and a fresh production-safety review.

## 5. Release decision

**NO-GO for public dispatch and live payments remains unchanged.** The repository does not currently provide a verifiable automated test suite for the critical workflows listed above. The absence of test files does not prove that no manual testing has ever occurred; it means that repeatable evidence is not available in the inspected branch.

No production data, users, bookings, driver records, payment settings, secrets or deployments were changed.
