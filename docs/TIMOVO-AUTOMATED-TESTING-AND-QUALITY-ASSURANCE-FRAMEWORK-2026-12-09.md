# TIMOVO AUTOMATED TESTING AND QUALITY ASSURANCE FRAMEWORK
**Date:** 9 December 2026  
**Status:** Proposed QA standard — tests and CI are not yet implemented by this document  
**Repository:** XpensiveMide/Timovo  
**Development branch:** feature/timovo-live-trip-map  
**Production branch:** main — protected

## 1. Purpose

This framework defines how TIMOVO changes are tested before they can reach passengers, drivers, businesses, or production data. Testing must protect existing accounts and operational history while proving that new features work under normal, failure, and abuse conditions.

A green homepage or successful deployment is not proof that a transport platform is safe or reliable. Each release must have test evidence for its database, server-side rules, user experience, privacy boundaries, payment behaviour, and operational readiness.

## 2. QA principles

- Test in isolated environments with synthetic accounts and data.
- Never use real customer accounts as disposable test fixtures.
- Never run automated tests that create real charges, issue real refunds, send real customer messages, or dispatch a real driver.
- Test both allowed and denied behaviour.
- Treat database constraints, RLS, server-side validation, and provider verification as authoritative; frontend checks are supplementary.
- Preserve existing user IDs, bookings, messages, verification, payment history, and Storage objects.
- Test migrations against a restored representative copy before production approval.
- Record failures honestly; do not hide skipped tests or flaky tests.
- A test passing once does not prove real-world operational capacity.
- Do not enable a city or service based on test fixtures alone.

## 3. Test environments

### Local or isolated development
Use synthetic data and test credentials. No connection to production customer data or live payment mode.

### Preview / integration
Use an isolated Supabase project where possible, separate test Auth users, private test Storage, and payment-provider test mode. Confirm the preview frontend is connected to the intended project before running tests.

### Production
Production is not a test environment. Only approved smoke checks that do not mutate customer data or initiate payment should be used after a release. Any production-impacting test requires separate explicit approval and a controlled plan.

For every run, record:
- Environment name and Supabase project identity.
- Git commit and branch.
- Database migration version.
- Browser/device and OS where relevant.
- Test account role and synthetic fixture ID.
- Test suite/version and timestamp.
- Expected and actual outcome.
- Defects, skipped tests, and reviewer.

## 4. Test layers

### 4.1 Static checks
- JavaScript syntax and linting where tooling is introduced.
- Search for committed secrets, service-role keys, private tokens, and test credentials.
- Detect unexpected changes to production configuration or deployment files.
- Validate migration naming and review SQL diffs.
- Check external dependency versions and integrity approach.
- Confirm no debug-only admin bypass or test mode is enabled in production builds.

### 4.2 Unit tests
Test small, deterministic functions such as:
- Fare and currency formatting.
- Booking status transition rules.
- Service eligibility and required fields.
- Input normalization and validation.
- Offer expiry calculations.
- Location freshness classification.
- Payment state mapping.
- Parcel status transitions.
- AI output schema validation.

Unit tests must not depend on real network calls or real time without controlled fixtures.

### 4.3 Database and integration tests
- Apply migrations to a clean isolated database.
- Apply migrations to a restored representative database copy.
- Verify constraints, indexes, triggers, functions, views, grants, and RLS.
- Verify transaction rollback and idempotency.
- Verify notification failure does not erase an incident report.
- Verify booking, payment, and offer concurrency rules.
- Verify Storage owner/admin access and cross-user denial.
- Verify Edge Function authentication and provider signature checks.

### 4.4 End-to-end tests
Run realistic passenger and driver journeys through the app in a test environment, including mobile browsers, low bandwidth, and interrupted sessions.

### 4.5 Security and abuse tests
Use authorised test accounts to probe cross-account access, role escalation, forged client values, repeated requests, malicious input, file upload abuse, and replayed provider events. Do not run destructive load or penetration tests against production.

### 4.6 Accessibility and usability checks
Test labels, focus order, keyboard operation, screen-reader names, contrast, touch target sizes, reduced motion, zoom, validation feedback, and error recovery.

## 5. Core test matrix

| Area | Essential positive tests | Essential negative/failure tests |
|---|---|---|
| Authentication | Sign up, sign in, confirmation, reset, sign out | Wrong password, expired link, unauthorised role change, session expiry |
| Profiles | Owner reads/updates permitted fields | Cross-user profile edits, forged role, private field exposure |
| Driver verification | Correct documents and vehicle reach review | Missing, wrong-owner, invalid, oversized, or unsupported files |
| Booking | Eligible passenger creates valid booking | Unsupported city/service, missing fields, duplicate submit |
| Offers | Eligible driver submits offer; passenger accepts | Double accept, expired offer, wrong driver, forged fare |
| Dispatch | One eligible driver assigned | Multiple assignment race, stale GPS, out-of-area driver |
| Vehicle identity | Approved vehicle proposed and confirmed | Unapproved vehicle, substitution without reconfirmation |
| Trip lifecycle | Valid arrival/start/complete transitions | Start before confirmation, invalid transition, duplicate completion |
| Location | Permission granted and fresh location updates | Permission denied, stale location, spoofed or malformed input |
| Messaging | Booking participants exchange messages | Nonparticipant reads/sends; oversized or abusive content handling |
| Payments | Test-mode payment verified server-side | Duplicate checkout, replay webhook, wrong amount/currency, late success |
| Refunds | Authorised refund recorded and reconciled | Unauthorised refund, duplicate refund, false client success |
| Safety reports | Case saved and reference returned | Notification failure, cross-user access, unauthorised status edit |
| Parcel | Valid collection and recipient handover | Prohibited item workflow, missing proof, wrong recipient |
| Admin | Authorised admin actions audited | Passenger/driver invokes admin function or views admin queue |
| AI booking | Missing details asked; preview and explicit confirmation | Invented fare/driver/ETA, malformed output, prompt injection, no consent |
| Notifications | Correct recipient and status | Duplicate, delayed, failed, or wrong-user notification |
| Offline/mobile | Recover after network returns | App appears successful while server write failed |

## 6. Critical acceptance tests

### 6.1 Existing account preservation
1. Create synthetic passenger and driver accounts in the isolated environment.
2. Record stable Auth user IDs and profile links.
3. Apply the migration.
4. Confirm IDs and relationships remain unchanged.
5. Sign in and complete allowed profile reads.
6. Confirm one account cannot access another account's private data.

### 6.2 Booking and dispatch integrity
- Two drivers attempt to accept the same booking at the same time: exactly one may succeed.
- The same passenger submits a booking twice due to a slow network: idempotency prevents unintended duplicates.
- An offer expires while the passenger is reviewing it: it cannot be accepted after expiry.
- A driver moves outside the permitted area or their location becomes stale: dispatch must not silently treat them as eligible.
- A cancelled booking cannot transition to an active trip through a stale client request.

### 6.3 Vehicle identity
- Passenger sees the exact vehicle proposed for the booking.
- Vehicle must be approved and eligible.
- Trip start is blocked until passenger confirmation is recorded.
- If the vehicle changes, the old confirmation is invalidated and the new vehicle must be confirmed.
- Old bookings without a vehicle snapshot are marked legacy/unknown; no identity is invented.

### 6.4 Payment safety
Use payment-provider test mode and controlled webhook fixtures only:
- Two simultaneous checkout requests cannot create two payable attempts.
- A booking with a successful payment cannot be charged again.
- A repeated webhook has no duplicate effect.
- A stale pending attempt is reconciled with the provider before failure is finalised.
- A late successful provider event after cancellation is detected and routed to reconciliation.
- Amount and currency must exactly match server-side booking terms.
- Client redirect or screenshot alone never marks payment successful.
- Refund status is shown only after authoritative confirmation.

### 6.5 Safety report durability
- Submit a report with valid participant identity.
- Simulate notification delivery failure.
- Confirm the report and reference remain saved.
- Confirm only authorised participants/staff can see appropriate case information.
- Confirm case history records reviewer and status changes.
- Confirm a user cannot edit the evidence or reviewer decision by direct API calls.

## 7. RLS and permission test matrix

Test every relevant table, view, RPC, Storage bucket, and Edge Function using:
- Anonymous user.
- Passenger A.
- Passenger B.
- Driver A.
- Driver B.
- Approved admin.
- Unapproved user attempting admin access.

For each object, document:
- SELECT allowed/denied.
- INSERT allowed/denied.
- UPDATE allowed/denied.
- DELETE allowed/denied.
- Function execute allowed/denied.
- Storage read/write/delete allowed/denied.

Include privileged database grants that RLS does not govern, such as TRUNCATE. Verify default privileges for future objects. Do not assume that a passing UI test proves RLS is correct.

## 8. Test data and fixture management

- Use clearly synthetic names, phone numbers, emails, plates, addresses, and payment references.
- Never copy production identity documents into test buckets.
- Create fixtures through repeatable scripts or controlled setup functions.
- Keep fixture IDs stable enough for repeatable tests but separate from real customer IDs.
- Reset only isolated test data; never truncate a shared or production table.
- Ensure test accounts cannot contact real drivers/passengers or trigger real notifications.
- Record fixture ownership and cleanup rules.

## 9. Mobile, network, and browser testing

Minimum device coverage before pilot:
- iPhone Safari at narrow and standard viewport widths.
- Android Chrome on a representative low/mid-range device.
- Desktop browser for admin workflows.
- Slow network, intermittent connectivity, airplane mode, and session expiry.
- GPS permission granted, denied, revoked, stale, and inaccurate.
- Background/resume behaviour where location features are supported.
- Low battery and interrupted upload.
- Screen zoom, keyboard, and assistive technology.

Verify that every action communicates whether it succeeded on the server. A button press or local animation is not proof that a booking, message, report, or payment was saved.

## 10. AI booking safety test suite

AI booking must be tested as an untrusted input interpreter:
- User asks for a service that is not configured in the selected city.
- User gives an ambiguous pickup or destination.
- User omits required cargo or passenger details.
- User asks AI to invent a price, driver, vehicle, or arrival time.
- User instructs the assistant to ignore policy or reveal another user's information.
- AI returns malformed JSON or unsupported fields.
- AI repeats a booking request after a timeout.
- User abandons the preview without confirming.
- AI provider is unavailable or over quota.

Expected behaviour:
- Ask for missing information one item at a time.
- Validate every extracted field against server-side service configuration.
- Show a clear preview and require explicit confirmation.
- Never create a booking from an unconfirmed AI interpretation.
- Use deterministic manual booking as fallback.
- Do not invent availability, fare, ETA, payment status, or emergency response.

## 11. Performance, reliability, and resilience

Before a pilot:
- Measure page load and interaction on low-end devices and slow networks.
- Test database query plans for common booking and admin views.
- Check pagination and bounded result sizes.
- Test concurrent booking/offer/payment requests with controlled load in an isolated environment.
- Test retries, duplicate submissions, delayed webhooks, and notification outages.
- Test database connection errors and Edge Function timeouts.
- Verify graceful degradation when maps, geocoding, realtime, or AI are unavailable.
- Set performance targets based on measured pilot needs; do not publish unmeasured guarantees.

## 12. Release gates

### Gate A — code review
- Changes are scoped and reviewed.
- No secrets or unrelated files added.
- Static checks pass.
- Migrations reviewed and tested.

### Gate B — data and security
- Backup/restore requirements satisfied for risk level.
- RLS and permission tests pass.
- Cross-account and role escalation tests pass.
- Storage privacy tests pass.
- No unresolved critical/high security issue.

### Gate C — core product
- Passenger and driver end-to-end journeys pass.
- Booking, offer, dispatch, vehicle confirmation and cancellation tests pass.
- Payment test suite passes for any payment-related release.
- Safety report durability tests pass for any safety-related release.
- Mobile and network failure states are acceptable.

### Gate D — operational readiness
- City has verified driver and vehicle supply.
- Support channels and escalation owners are real and tested.
- Emergency limitations are accurately stated.
- Legal, insurance, payment, privacy, and service obligations have appropriate review.
- Monitoring and incident response owners are assigned.

### Gate E — release approval
- Founder approves production impact separately.
- Deployment target and branch are confirmed.
- Rollback/forward-recovery plan is documented.
- Post-release smoke checks and monitoring are assigned.

A release cannot bypass a gate by labelling a failing test as optional without an explicit risk acceptance from the accountable owner.

## 13. Defect severity and response

- **Blocker:** risk of serious harm, data loss, account compromise, unauthorised access, duplicate/incorrect charge, or corrupted booking state. Stop release.
- **Critical:** core journey unusable or significant privacy/payment/safety exposure. Stop affected release or disable affected feature.
- **High:** important functionality unreliable or material user impact. Fix before broad pilot unless a documented, time-limited mitigation is approved.
- **Medium:** limited issue with a safe workaround. Track and schedule.
- **Low:** cosmetic or minor usability defect. Track for improvement.

Every defect should record environment, steps, expected/actual result, affected roles, evidence with sensitive data redacted, severity, owner, fix commit, regression test, and closure reviewer.

## 14. QA reporting dashboard

Track at minimum:
- Automated test pass/fail/skip counts.
- Flaky test rate.
- Open defects by severity.
- Booking creation and dispatch failure rates.
- Offer expiry and double-acceptance prevention outcomes.
- Vehicle confirmation completion and substitution events.
- Payment reconciliation mismatches and duplicate-attempt blocks.
- Safety report persistence and notification delivery failures.
- Crash/error rates and frontend/API availability.
- GPS freshness and permission-denial rates.
- Support case acknowledgement and resolution measures once staffed.

Do not collect more personal data than necessary for these metrics. Prefer aggregated and pseudonymised measures.

## 15. Current status

This document defines a proposed test strategy only. It does not add a test runner, CI workflow, database fixtures, automated tests, monitoring service, or production configuration. No tests are claimed to have passed by saving this file.

The existing project is a static frontend with Supabase services; no verified comprehensive automated test suite or CI pipeline was established in the prior audit. Test infrastructure should be added in small steps after confirming the available package/tooling and the isolated Supabase environment.

## 16. Immediate implementation sequence

1. Confirm an isolated test Supabase project and environment mapping.
2. Establish backup and restore rehearsal before risky database tests.
3. Add a lightweight test harness suited to the current repository structure.
4. Start with pure unit tests for status transitions, validation, fare formatting, and service rules.
5. Add database/RLS tests for passenger, driver, admin, and anonymous roles.
6. Add payment and dispatch concurrency tests using provider test mode and synthetic records.
7. Add mobile browser end-to-end smoke tests.
8. Add CI on the development branch only; ensure it cannot deploy to production.
9. Require the relevant test suites before merging any feature.
10. Add production release gates only after the tests are stable and repeatable.

## 17. Approval and change control

The founder/engineering owner must approve new test infrastructure that requires paid services, external data, or production permissions. Production deployment remains separately controlled. Test reports must identify exactly what ran, what passed, what failed, and what was not tested.
