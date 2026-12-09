# TIMOVO Service-Specific Booking Security and Regression Test Package

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Review-ready test specification. No tests in a live database have been executed.

## 1. Purpose and boundaries

This package translates the service-specific booking contract into release-blocking tests. It is designed for an isolated Supabase project/branch and a non-production preview only.

It does not create test users, insert bookings, change RLS, apply migrations, call payment providers, or deploy code. Do not point destructive or fixture-writing tests at production.

Related design contract: `docs/TIMOVO-SERVICE-SPECIFIC-BOOKING-DETAILS-DATA-MODEL-AND-SECURE-IMPLEMENTATION-CONTRACT-2026-12-09.md`.

## 2. Required isolated test identities

Create disposable identities only in the isolated environment:

| Identity | Purpose |
|---|---|
| Customer A | Owns test bookings A |
| Customer B | Attempts cross-customer access |
| Driver A | Eligible for the test city/service |
| Driver B | Authenticated but unrelated/ineligible |
| Assigned Driver | Assigned to one accepted test booking |
| Admin A | Member of the existing admin allow-list |
| Non-admin | Attempts administrative access |
| Anonymous | No authenticated session |

Use synthetic names, phone numbers and addresses. Never copy production customer, driver, recipient or identity-document data into fixtures.

## 3. Test layers

1. **Static/unit:** service field visibility, conditional validation, value reset rules, payload construction, idempotency key reuse, and pending-state copy.
2. **Database constraints:** valid and invalid service payloads, numeric bounds, field/service combinations, collection windows and schema version.
3. **Atomicity:** parent and child rows commit together or neither commits.
4. **Authorization/RLS:** own-row access, cross-customer denial, eligible-driver visibility, recipient-contact disclosure, admin checks and anonymous denial.
5. **Concurrency:** duplicate submits, simultaneous offer creation/acceptance, edits racing with driver offers, and repeated retries.
6. **End-to-end:** create booking → driver sees minimum quote details → driver proposes fare → customer accepts/declines → assigned driver fulfils request.
7. **Regression:** existing ride booking, driver offer, payment checkout/webhook, cancellation, chat, live location, safety reports, reviews, notifications and historical bookings.

## 4. Service validation matrix

| Service | Valid minimum | Must reject |
|---|---|---|
| Ride | Pickup, destination, city, vehicle category, passenger count in configured range | Zero/negative/non-integer passenger count; unrelated cargo fields |
| Express | Parcel description; positive weight if supplied; recipient details where delivery requires them | Empty/oversized description; negative/NaN/infinite weight; malformed dimensions; unrelated passenger-only fields |
| Logistics | Cargo description; positive dimensions/weight when supplied; loading/unloading flags | Negative or non-finite values; end window before start; parcel-only fields where prohibited |
| Executive | Requested service standard, common route | Claim that requested standard proves a verified vehicle exists; unrelated cargo fields |
| Business | Collection/delivery requirements; optional recipient, time window and proof-of-delivery | Invalid time window; unbounded text; unauthorized recipient disclosure |

Set explicit maximum text lengths, maximum dimensions/weights, passenger-count limits and allowed enum values in the implementation before enabling the form. These values are product/operational decisions and must not be invented by the test harness.

## 5. Database and atomicity tests

| ID | Scenario | Expected result |
|---|---|---|
| DB-01 | Create each of the five supported service types with valid details | One parent booking and exactly one matching detail row |
| DB-02 | Unsupported service type | Database rejects request |
| DB-03 | Details service_type differs from parent | Database rejects request |
| DB-04 | Child row references nonexistent booking | FK rejects request |
| DB-05 | Insert parent succeeds but child validation fails | Entire transaction rolls back; no orphan parent |
| DB-06 | Duplicate detail row for same booking | Unique/PK constraint rejects second row |
| DB-07 | Historical booking has no child row | Existing read, offer, cancellation and payment flows continue |
| DB-08 | Invalid schema version | Database rejects request |
| DB-09 | Customer ID in browser payload differs from auth.uid() | RPC ignores supplied ID or rejects; cannot impersonate |
| DB-10 | Service-only columns populated for wrong service | CHECK constraint rejects request |
| DB-11 | Invalid dimensions, weight, text size or time range | Database rejects even if browser validation is bypassed |
| DB-13 | Invalid recipient phone format or blank recipient name | Database rejects the contact |
| DB-14 | Loading, unloading or proof-of-delivery flag omitted | Stored value remains NULL/unspecified, not silently converted to false |
| DB-12 | Timestamp fields supplied by client | Server-controlled timestamps remain authoritative |

## 6. RLS and privacy tests

Run each case with the actual test JWT for each role. Do not simulate RLS by running as postgres.

| ID | Actor | Action | Expected |
|---|---|---|---|
| ACL-01 | Customer A | Read A's details | Allowed |
| ACL-02 | Customer A | Read B's details | Denied / zero rows |
| ACL-03 | Customer A | Update own pending details before offers | Allowed only for permitted fields |
| ACL-04 | Customer A | Update after driver offer exists | Denied |
| ACL-05 | Customer A | Update after booking accepted | Denied |
| ACL-06 | Driver A eligible | Read quote-eligible job details | Minimum necessary fields only |
| ACL-07 | Driver B unrelated | Read A's details | Denied |
| ACL-08 | Driver A | Read recipient phone before assignment | Denied / redacted |
| ACL-09 | Assigned Driver | Read fulfilment contact only when assigned and booking status is in_progress (proposed default disclosure stage) | Allowed only for that booking |
| ACL-10 | Non-admin | Read administrative details | Denied |
| ACL-11 | Admin A | Access through approved admin workflow | Allowed and auditable |
| ACL-12 | Anonymous | Read or create service details | Denied |
| ACL-13 | Customer A | Reassign booking_id/customer_id in update | Denied |
| ACL-14 | Driver A | Change service details or customer ownership | Denied |
| ACL-15 | Any customer | Enumerate all child records | Denied |

Verify both USING and WITH CHECK semantics for UPDATE policies. Verify table privileges independently from row policies. Avoid granting broad table privileges just to make a test pass.

## 7. Idempotency and race-condition tests

- Submit the same request twice with the same idempotency key: one booking only; second response resolves to the same result.
- Submit with a new idempotency key: a distinct intentional booking may be created.
- Retry after a simulated network timeout where the server committed but the client did not receive the response: no duplicate booking.
- Direct Data API access to the private idempotency ledger is unavailable; its schema must remain unexposed. Confirm this against the project's API exposed-schema configuration before testing.
- Reusing the same customer-scoped idempotency UUID with changed request content is rejected.
- Attempt two driver offers concurrently for the same driver/booking: enforce the intended uniqueness and prevent duplicate offers.
- Customer edits details while a driver offer is inserted: one transaction wins; final state obeys the pending/no-offer edit rule.
- Two drivers attempt acceptance concurrently: only one assignment succeeds.
- Customer cancels while driver acceptance is in progress: state transition is serialized and no contradictory accepted/cancelled state is produced.
- Repeat a completed RPC request: no second booking, payment attempt or notification side effect.

Capture SQLSTATE and application error mapping. Never treat an ambiguous timeout as proof that the transaction failed.

## 8. End-to-end scenarios

**E2E-01 Ride**
1. Customer A creates a ride booking.
2. Eligible driver sees route and permitted ride details.
3. Driver submits a proposed fare.
4. Customer A sees the fare and accepts it explicitly.
5. Assigned driver and booking state are bound correctly.
6. Historical and existing trip lifecycle behaviour remains intact.

**E2E-02 Express**
1. Customer creates parcel delivery with synthetic recipient.
2. Driver can price parcel size/weight/handling without seeing recipient phone prematurely.
3. Customer accepts a proposed fare.
4. Only assigned driver receives recipient contact at the authorized stage.
5. Delivery completion/proof requirement is preserved.

**E2E-03 Logistics**
1. Customer enters cargo, weight/dimensions and loading needs.
2. Driver quote card displays necessary handling information.
3. Ineligible vehicle/service is not offered or accepted.
4. Driver fare is proposed; customer acceptance remains mandatory.

**E2E-04 Executive**
1. Customer requests a service standard.
2. UI clearly distinguishes requested standard from verified availability.
3. No unverified vehicle is described as executive-approved.
4. Passenger receives the actual assigned vehicle identity and existing vehicle-approval gates remain mandatory.

**E2E-05 Business**
1. Customer sets collection window, recipient and proof-of-delivery requirement.
2. Invalid windows are rejected.
3. Recipient contact remains protected.
4. Booking, fare, assignment and delivery instructions remain linked to one booking ID.

## 9. Existing-system regression gates

All must pass before release:

- Auth signup/login/session refresh.
- Existing ride booking creation.
- Driver pending-booking visibility and city filtering.
- Driver-proposed fare creation and passenger accept/decline.
- Driver availability and service-area restrictions.
- Driver vehicle eligibility and passenger vehicle confirmation workstream.
- Payment checkout ownership, amount/currency validation and Paystack webhook verification.
- Customer/driver cancellation and lifecycle status transitions.
- Trip chat participant authorization.
- Live location write/read/stop and stale-location cleanup.
- Safety report submission and admin review.
- Reviews and rating summaries.
- Notifications and realtime subscriptions.
- Existing bookings without service detail rows.
- PWA shell and offline notice; do not claim booking submission works offline.

## 10. Test evidence required for sign-off

For each run, record:
- isolated project/branch identifier (never secret keys);
- migration commit and schema version;
- test runner commit and workflow run URL;
- synthetic identity role used;
- test ID, expected result, actual result and pass/fail;
- sanitized error/SQLSTATE;
- RLS role/JWT context;
- timestamp and reviewer;
- cleanup confirmation.

Never store JWTs, passwords, Paystack keys, service-role keys, real phone numbers, recipient details or identity documents in test logs or GitHub artifacts.

## 11. Release-blocking conditions

Do not release if any of these occur:
- A customer can read or alter another customer's details.
- An unrelated driver can access a job's protected details.
- Recipient phone is disclosed before the approved assignment stage.
- A booking can exist without its required details after an RPC reports success.
- Retry can create duplicate bookings.
- Service details can be edited after the edit cutoff.
- Driver fare proposal or explicit passenger acceptance is bypassed.
- An existing payment, cancellation, safety, chat or trip lifecycle regression fails.
- A historical booking without details becomes inaccessible.
- Test evidence is missing or the environment is not isolated.

## 12. Execution status

**Not executed.** This is a test design package only. No test identities were created, no data was inserted, no migrations were applied, no RLS policies were changed, and no deployment was made.

Execution remains blocked until the project has a verified full backup and restore, and an isolated environment is explicitly approved. The Supabase Free plan's quoted development-branch hourly cost must be disclosed and approved before creating one.
