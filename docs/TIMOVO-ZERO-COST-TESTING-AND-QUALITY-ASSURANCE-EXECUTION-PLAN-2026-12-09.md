# TIMOVO Zero-Cost Testing and Quality-Assurance Execution Plan
**Date:** 9 December 2026  
**Repository:** XpensiveMide/Timovo  
**Target branch:** feature/timovo-live-trip-map  
**Status:** Execution plan only — no tests run and no application or production changes made.

## 1. Purpose and release principle
This plan defines a repeatable, evidence-led QA process for TIMOVO before any controlled pilot. It is designed around a strict ₦0 budget, mobile-first working conditions, and preservation of existing accounts, profiles, bookings, messages, verification records and other live data.

The release principle is simple: **prove safety and correctness in an isolated environment before changing production**. A green checklist is not a substitute for test evidence. A test that has not been executed is marked NOT RUN, not PASS.

TIMOVO's ambition is nationwide reach, but service availability must be enabled and staffed city by city. No screen, AI response or marketing copy may imply a city or service is live unless the operational configuration and real supply support it.

## 2. Objectives
- Protect existing users and records; avoid destructive rewrites.
- Verify passenger, driver, business, operations and admin permissions.
- Prove booking, offer, assignment, vehicle identity, trip, cancellation and payment flows.
- Validate AI-assisted booking without invented prices, drivers, availability or ETAs.
- Test safety reporting, escalation, privacy and operational readiness.
- Establish usable performance, accessibility and resilience on ordinary phones and weak networks.
- Produce reproducible evidence, defect records, retest results and a defensible go/no-go decision.

## 3. Scope and non-goals
**In scope:** static/source checks; unit and contract tests; SQL/RPC/RLS and Storage authorization; integration and end-to-end flows; vehicle assignment and confirmation; payments/webhooks/refunds; AI booking; notifications and messaging; location freshness; safety cases; mobile responsiveness; accessibility; low-data and interrupted-network behaviour; operational readiness.

**Not in scope for this plan:** live-user testing, real payment collection/refunds, production database writes, production deployment, paid testing services, paid AI/maps/voice/KYC tools, or a public launch. This document does not authorize any of those actions.

## 4. Mandatory safety gates before execution
Testing must not begin against production data.

1. **Recovery gate:** obtain a verified logical database backup, an appropriate Auth export, and an archive of Storage file bytes using a documented free method. Record scope, timestamps, checksums and exclusions.
2. **Restore gate:** restore into a separate isolated project/environment and verify that schema, required reference data, policies, functions and representative files are usable. A backup without a successful restore test is not a passed recovery gate.
3. **Secrets gate:** use separate test credentials and test payment credentials only. Never copy production secrets into a public repository, issue, log, screenshot or test fixture.
4. **Isolation gate:** use synthetic users, synthetic vehicles, synthetic bookings and test-only phone/email addresses. Confirm the project URL and environment label before every write-capable test.
5. **Rollback gate:** document how to discard/reset the isolated test environment and how a proposed production change would be reversed. No production change is allowed under this plan.
6. **Owner gate:** record explicit approval for the specific isolated test run and its scope.

**Current known status:** the TIMOVO backup folders exist in Dropbox but are empty; no full database dump, Auth export, Storage archive or isolated restore has been verified. Therefore the recovery gate is BLOCKED and execution of write-capable integration/E2E tests is NOT AUTHORIZED. Read-only planning and source review may continue.

## 5. Test environments and synthetic roles
Use a dedicated isolated Supabase project or a separately restored test environment. Never use real customers, drivers, live trips or real payment methods.

Create distinct synthetic identities for:
- Anonymous visitor
- Passenger A and Passenger B (separate accounts)
- Driver A and Driver B (separate accounts)
- Business owner and business staff member
- City operations operator
- Dispatch operator
- Driver/vehicle verification reviewer
- Trust-and-safety case reviewer
- Finance/payment support operator
- Administrator
- Read-only auditor

Use at least two cities in test fixtures: one active and one inactive. Use at least two service types, two drivers, and a driver with multiple vehicles. Use distinct ownership IDs so cross-account and cross-tenant tests are meaningful. Keep a fixture manifest with synthetic identifiers only; never store passwords or secrets in it.

## 6. Test layers and execution order
### Layer A — static and source checks
- Confirm target branch and commit before testing.
- Check syntax, lint and build using existing free repository tooling where available.
- Search for hard-coded secrets, unsafe debug output, exposed private storage paths and accidental production URLs in test configuration.
- Review changed files and dependency changes; flag new paid services or unexplained packages.
- Verify that no test command defaults to production.

### Layer B — unit and contract tests
- Validate fare and amount calculations, currency formatting, status transitions, validation rules and idempotency-key construction.
- Validate request/response contracts for booking, offers, driver identity, payment attempts, AI booking and safety reports.
- Test invalid, missing, boundary and malformed inputs.
- Verify user-facing errors are understandable and do not leak internal data.

### Layer C — database, RPC, RLS and Storage authorization
Run only in the isolated environment:
- Test table SELECT/INSERT/UPDATE/DELETE access for each role.
- Test each SECURITY DEFINER RPC with allowed caller, unrelated authenticated user, anonymous caller and non-admin caller as applicable.
- Confirm passenger A cannot read or alter passenger B's bookings, messages, payment attempts, reports or private files.
- Confirm driver A cannot access driver B's private records, offers, locations or documents.
- Confirm a business staff member sees only resources permitted by their business role.
- Confirm city operators and reviewers can perform only their assigned functions.
- Confirm admin-only actions reject non-admin callers and all sensitive admin actions create attributable audit evidence.
- Verify private Storage buckets reject anonymous and cross-user reads/writes; signed links expire and do not grant broader access.
- Check that public listing/profile data exposes only intended fields.
- Test inactive city/service rejection and ensure inactive configuration cannot silently create an actionable booking.

### Layer D — integration and end-to-end flows
Execute complete journeys using synthetic accounts:
1. Passenger registration/sign-in and profile completion.
2. Driver application, document submission, review, vehicle registration and approval.
3. Driver availability and service-area selection.
4. Passenger creates a booking; eligible drivers see only appropriate open work.
5. Driver submits a fare offer; passenger sees the correct offer and accepts it.
6. Exact selected vehicle is bound to the accepted trip and shown to the passenger.
7. Passenger confirms vehicle identity before trip start.
8. Driver progresses through accepted, arrived, in-progress and completed states.
9. Participants exchange messages and use permitted contact/location features.
10. Cancellation, complaint, incident and support flows work with correct permissions.
11. Payment state and refund state remain accurate through success, failure, cancellation and reconciliation.
12. Business and parcel/logistics journeys preserve custody, delivery evidence and role boundaries.

### Layer E — mobile, accessibility and resilience
- Test iPhone Safari and at least one Android browser/device available without paid device labs.
- Check narrow viewports around 360–390 CSS pixels and a larger phone viewport.
- Confirm no horizontal overflow, clipped controls, inaccessible modals or hidden critical actions.
- Check keyboard navigation, visible focus, labels, accessible names, contrast, text resizing and screen-reader announcements for key flows.
- Test slow network, intermittent connection, offline transition, reconnect, expired session and repeated taps.
- Ensure retries do not create duplicate bookings, offers, payment attempts, messages or reports.
- Ensure loading, empty, error, retry and success states are distinct and truthful.
- Confirm map/location failures have a usable manual fallback and do not fabricate a location.

## 7. Core authorization and abuse test matrix
Each test must record actor, resource owner, action, expected result, actual result and evidence. Include at minimum:

1. Anonymous user cannot read private passenger profile.
2. Passenger A cannot read Passenger B's booking.
3. Passenger A cannot cancel Passenger B's booking.
4. Passenger A cannot accept an offer on Passenger B's booking.
5. Passenger A cannot read another passenger's payment attempt.
6. Passenger A cannot read another passenger's private safety report.
7. Driver A cannot read Driver B's private documents.
8. Driver A cannot update Driver B's availability.
9. Driver A cannot submit an offer as Driver B.
10. Driver cannot offer on their own booking.
11. Unapproved driver cannot become available.
12. Driver without an approved active vehicle cannot become available.
13. Driver cannot update a trip assigned to another driver.
14. Driver cannot write location for an unassigned or inactive trip.
15. Unrelated user cannot read trip messages.
16. Non-participant cannot send trip messages.
17. Completed-trip participant cannot send new active-trip messages.
18. Non-admin cannot approve or reject a driver.
19. Non-admin cannot change user roles or city activation.
20. Business staff cannot read another business's records.
21. City operator cannot administer a different city unless explicitly assigned.
22. Safety reviewer cannot access finance secrets or unrelated private documents.
23. Finance operator cannot change driver verification.
24. Auditor is read-only and cannot mutate operational records.
25. Anonymous caller cannot execute protected SECURITY DEFINER RPCs.
26. Authenticated but unrelated caller is rejected by owner-scoped RPCs.
27. Invalid status transitions are rejected.
28. Duplicate submission with the same idempotency key returns one logical result.
29. Private Storage objects cannot be fetched by guessing a path.
30. Expired signed URL no longer grants access.
31. Inactive city/service booking is rejected.
32. All privileged actions have actor and timestamp audit evidence.

No permission test may use an actual customer's account or actual trip.

## 8. Vehicle identity and assignment tests
TIMOVO's passenger must be shown the exact vehicle intended for pickup, not merely the driver's newest registered vehicle.

Test:
- Driver with one approved vehicle.
- Driver with multiple approved vehicles.
- Driver with an unapproved, suspended or inactive vehicle.
- Two concurrent offers/acceptance attempts involving different vehicles.
- Vehicle removed or suspended after an offer but before acceptance.
- Vehicle details changed after acceptance.
- Driver attempts to substitute a different vehicle at pickup.
- Passenger rejects or does not confirm the presented vehicle.
- Vehicle type mismatch against booking request.
- Plate number, make/model, type, colour and approved photo display consistently.
- A vehicle change is recorded, requires renewed passenger confirmation and prevents trip start until confirmed.
- Legacy bookings without a vehicle reference remain safe and are not silently assigned an arbitrary vehicle.

Acceptance condition: the vehicle identifier is bound atomically to the offer/booking; passenger display returns that same vehicle; unauthorized substitutions fail; audit history is preserved.

## 9. Booking, dispatch and trip-state tests
- Driver-set fare remains the source of ride offer price; passenger cannot overwrite it through an unsupported client request.
- Reject zero, negative, malformed, out-of-range and wrong-currency fares.
- Reject offers from unapproved, unavailable, out-of-area or wrong-service drivers.
- Verify booking ownership and pending status at acceptance.
- Verify row locking/concurrency prevents two drivers being assigned to one booking.
- Verify status transitions follow the defined state machine and reject skipped or reversed states.
- Test cancellation permissions and cut-off rules for passenger and driver.
- Test repeated taps, network retries and stale screens.
- Ensure notifications match persisted state and do not claim success when a write failed.
- Verify driver availability is recalculated or explicitly managed after cancellation and completion; no stale available state should be assumed.

## 10. Payments, webhook, refunds and reconciliation
Use test-mode credentials and provider test events only in the isolated environment. Never use real funds.

- Checkout requires authenticated booking owner, accepted booking, assigned driver and correct server-calculated amount/currency.
- Client-supplied amount changes are ignored or rejected.
- Concurrent checkout calls do not create duplicate payable attempts.
- Stable idempotency key maps retries to one logical attempt.
- Invalid signatures, stale timestamps, wrong reference, wrong amount and wrong currency are rejected.
- Valid success webhook is processed once; duplicate webhook is idempotent.
- Out-of-order, delayed and failed events do not corrupt final state.
- Browser return/redirect alone never proves payment success.
- A successful payment cannot be hidden by a later failed attempt.
- Cancellation after payment follows explicit refund policy and creates a traceable refund state; no silent cancellation with money left unresolved.
- Partial and full refund bounds are enforced.
- Refund failure, timeout and provider disagreement enter a reconciliation queue.
- Finance roles can inspect/reconcile but cannot forge provider success.
- Booking operational status and financial status remain separately represented.
- All test references and provider responses are synthetic/test-mode only.

Release blocker: until a tested refund path and reconciliation process exist, do not advertise paid bookings as fully supported or launch payment collection.

## 11. AI-assisted booking tests
AI is an assistant to the real booking workflow, not a source of invented operational facts.

Test across Ride, Bike/Express, Parcel, Logistics, Executive and Business services where each service is configured:
- Understand natural-language and voice-derived requests with spelling, slang and incomplete details.
- Ask one essential missing question at a time.
- Confirm pickup, destination, date/time, service type, load/passenger details and other required constraints.
- Query actual active service coverage and actual eligible supply before representing availability.
- Never invent a driver, vehicle, fare, quote, ETA, service area or completed booking.
- Preserve driver-set fares for ride offers; only use approved server tariffs/operator quotes for fixed-price services.
- Present a complete booking summary and obtain explicit passenger confirmation before creating a booking.
- Use idempotency to prevent duplicate booking creation after retries or voice interruption.
- Clearly distinguish request received, searching, offer received, accepted and confirmed.
- Offer a manual booking fallback if AI, voice, network or location services fail.
- Escalate to a human only where a staffed route exists; never imply 24/7 support unless staffed.
- Minimize retained voice/transcript data and never expose another user's conversation.
- Resist prompt injection in addresses, parcel descriptions and user-supplied text; treat content as data, not instructions.
- Reject prohibited/restricted parcel items according to a reviewed policy.
- Do not use a paid model/API or spend funds under this ₦0 plan.

## 12. Location, communications and notifications
- Verify location belongs to the assigned driver and active trip.
- Test stale, missing, inaccurate and permission-denied location states.
- Show last-updated time and an honest unavailable state; do not present stale coordinates as live.
- Stop passenger access when trip ends according to the approved retention policy.
- Test message participant checks, notification privacy on lock screens and duplicate delivery.
- Test call/video links only in an isolated test context; confirm permissions and fallback behaviour.
- Emergency action must state accurately what it does. If it only opens the phone dialler, do not imply TIMOVO has contacted emergency services or dispatched help.

## 13. Safety, complaints and operations
- Passenger and assigned driver can report the other participant with validated category and description.
- Unrelated users cannot read or create reports against another trip.
- Admin/reviewer actions are role-restricted and audited.
- Test case assignment, acknowledgement, status changes, evidence handling, resolution and appeal.
- Test urgent threats, harassment, assault allegations, crashes, lost property, fraud and payment disputes as separate categories with appropriate routing.
- Ensure evidence access is least-privilege and retention/deletion rules are defined.
- Test false, duplicate, malicious and retaliatory reports without automatically treating an allegation as proven.
- Confirm a real named case owner and staffed escalation route before claiming a response SLA.
- Confirm city operations can pause a driver, vehicle, service or city when necessary, with audit and appeal safeguards.
- Emergency escalation and 24/7 availability must not be claimed unless actually staffed and tested.

## 14. Business, parcel and logistics tests
- Business owner/staff role boundaries and tenant isolation.
- Quote request, approval, booking and cancellation.
- Parcel sender/recipient identity and notification privacy.
- Pickup handoff, custody events, proof of delivery and dispute evidence.
- Multi-stop, recurring and scheduled jobs.
- Vehicle capacity, goods description and route constraints.
- Restricted/prohibited item screening.
- Delivery status cannot advance without required evidence/authorized actor.
- Business billing and payment records are isolated by tenant and finance role.
- Heavy equipment/truck logistics must not be represented as available in a city without verified operators and capacity.

## 15. Performance and low-data acceptance
Use free browser developer tools and real available phones; no paid device lab is required.
- First usable screen should appear promptly on a typical mobile connection.
- Avoid large decorative images, unnecessary libraries and repeated polling.
- Compress and defer noncritical media; provide image placeholders and retry.
- Limit location update frequency to a justified operational need.
- Verify list pagination and avoid loading all historical messages/trips at once.
- Confirm the core booking journey remains understandable when maps or media fail.
- Record device, browser, network profile, page, measured result and any limitation. Do not invent numeric performance results before measuring them.

## 16. Defect severity and release blocking
- **P0 — Critical:** unauthorized data exposure, account takeover, unsafe dispatch, wrong vehicle pickup risk, payment integrity failure, data loss, or production impact. Stop testing/release; contain and investigate.
- **P1 — High:** core booking/payment/safety journey unusable, incorrect assignment, cross-tenant access, duplicate charge/booking, or inability to cancel/report. Block pilot.
- **P2 — Medium:** important feature degraded with a safe workaround; fix or formally accept before relevant city/service pilot.
- **P3 — Low:** cosmetic or minor usability issue with no material safety, privacy, financial or core-flow impact.

No P0/P1 defects may remain open for a pilot. P2 acceptance requires named owner, rationale, workaround and expiry date. Every fix must be retested and regression-tested.

## 17. Evidence and QA report format
For each test case record:
- Test ID and plan version
- Environment name and project identifier (never secrets)
- Commit SHA and deployed/test build identifier
- Date/time and tester role
- Synthetic actor and resource IDs
- Preconditions and exact steps
- Expected result and actual result
- PASS / FAIL / BLOCKED / NOT RUN
- Screenshot or redacted log reference
- Defect ID, severity, owner and retest result

Redact personal data, tokens, passwords, phone numbers, addresses, private documents and payment credentials. Evidence must not be placed in the public GitHub repository if it contains private or sensitive material.

At the end of each run publish a concise report: scope, environment, commit, tests planned/executed/passed/failed/blocked/not run, open defects by severity, security/privacy findings, evidence location, rollback readiness and recommendation.

## 18. City pilot go/no-go checklist
A city/service is eligible for a controlled pilot only when all are true:
- Recovery backup and isolated restore are verified.
- Authorization and cross-tenant tests pass.
- Driver, vehicle and passenger verification workflows pass.
- Exact vehicle assignment and passenger confirmation pass.
- Booking, cancellation, payment and refund paths pass for the enabled payment model.
- Safety reporting has a staffed owner and tested escalation route.
- Sufficient approved drivers/vehicles and operational coverage are verified for that city and service.
- Support hours and limitations are stated honestly.
- Mobile, accessibility, low-data and network-resilience checks pass.
- P0/P1 defects are zero; P2 exceptions are formally accepted.
- Monitoring, incident response, rollback and data-retention procedures are ready.
- Product owner gives explicit written approval for that city, service and pilot cohort.

Passing one city does not authorize nationwide activation. Expand only after evidence from the preceding controlled stage.

## 19. Zero-cost execution constraints
- Use existing free GitHub repository checks and local browser tools.
- Use a dedicated free-tier test project only if its limits and isolation are understood.
- Use synthetic fixtures and test-mode payment events.
- Use available iPhone/Android devices; do not purchase devices or paid testing services.
- Do not enable paid plans, paid APIs, paid maps, paid AI, paid KYC or new billable infrastructure.
- If a required capability cannot be tested safely for ₦0, mark it BLOCKED and defer release rather than bypassing the control.

## 20. Current status and next action
This is a plan, not an execution report. No tests described here have been run by creating this document. No production application code, database schema/data, accounts, Storage, payment settings, secrets, infrastructure or deployment were changed.

**Current blocker:** the required database/Auth/Storage backup and isolated restore are not complete. The next safe task is to complete and verify the zero-cost recovery process using a method that can actually export the required data and file bytes, then create the isolated test environment. The currently connected tools have not demonstrated the ability to perform the complete database dump, Auth export, Storage byte archive and restore automatically; do not mark this gate passed until those artifacts and restore evidence exist.

---
**Document control:** Design and QA execution guidance. Any implementation or production release requires separate review, explicit approval, verified recovery and the applicable release gates.
