# TIMOVO TECHNICAL IMPLEMENTATION ROADMAP
**Date:** 9 December 2026  
**Status:** Engineering plan — proposed sequence, not a completed implementation  
**Repository:** XpensiveMide/Timovo  
**Development branch:** feature/timovo-live-trip-map  
**Production branch:** main — protected; no changes authorised  
**Platform:** TIMOVO — Every Move, Elevated.

## 1. Executive direction

TIMOVO should be built as a dependable transport and logistics platform, not as a collection of impressive screens. The implementation order is deliberately conservative:

1. Preserve existing accounts, bookings, messages, verification records, payment records, and uploaded documents.
2. Establish a repeatable backup, restore, and test process.
3. Close critical safety, payment, access-control, and data-integrity gaps.
4. Make the core booking and driver-dispatch journey reliable.
5. Bind every accepted booking to the exact approved vehicle and obtain passenger confirmation.
6. Build service-specific workflows and truthful city coverage.
7. Add navigation, communications, support tooling, and AI assistance only when their underlying data and operations are ready.
8. Test a controlled pilot in one city before considering expansion.
9. Launch only after explicit technical, legal, financial, and operational approval.

A feature is not complete because its screen exists. It is complete only when the database, server-side rules, user experience, failure handling, monitoring, privacy, and operational owner are all ready.

## 2. Non-negotiable engineering rules

- **Upgrade, do not destroy:** do not replace the existing application, reset the database, or recreate user accounts as a shortcut.
- **Additive migrations first:** prefer new nullable columns, new tables, indexes, constraints, and carefully reviewed functions. Avoid destructive renames/drops until a separately approved migration and verified rollback exist.
- **Preserve identity:** retain existing Auth user IDs and profile relationships.
- **No production writes during development:** work only on the development branch and isolated test data/project until explicitly authorised.
- **No secrets in source control:** keys, service-role credentials, payment secrets, and private documents must never be committed to Git.
- **Server is authoritative:** client-side validation and UI state are not security controls. Enforce ownership, eligibility, fare, payment, vehicle, and booking transitions on the server/database.
- **Least privilege:** review grants, RLS, SECURITY DEFINER functions, storage access, and admin roles for every new feature.
- **No fabricated availability:** a configured city is not proof of active drivers, vehicles, dispatch, or customer support.
- **Cost-aware:** start with deterministic/free test fixtures and open standards where suitable. Do not enable paid AI, maps, messaging, or cloud services without a cost limit and explicit approval.
- **Every migration needs proof:** record what changed, why, tests run, rollback plan, and who approved it.

## 3. Phase 0 — preserve the platform and establish safe development

### Goals
Create a dependable recovery point and a safe place to build without risking real users.

### Work
- Confirm repository, branch, deployment, Supabase project, and environment mapping.
- Create a full logical PostgreSQL backup using an appropriate local tool when available; separately export Auth user data and Storage object files/metadata using supported methods.
- Include database schema, data, policies, triggers, functions, Edge Function source/configuration, bucket configuration, and deployment settings in the recovery inventory.
- Keep backup encryption, access, and retention under owner control.
- Restore the backup into an isolated test project and verify counts, relationships, Auth mapping, Storage paths, and key workflows.
- Create a development/test dataset that contains no unnecessary real personal data.
- Document how to roll back a frontend release and how to restore a database backup.
- Add a change log and migration naming convention.

### Acceptance criteria
- A backup is complete, timestamped, protected, and independently restorable.
- Existing Auth IDs and profile relationships survive a restore test.
- Storage files can be retrieved and mapped to their metadata.
- A test login, listing of bookings, message exchange, driver verification view, and payment-history inspection succeed in the isolated environment.
- No production data or accounts are modified during the exercise.

### Important constraint
A Git repository copy is not a database backup. A schema-only dump is not a complete recovery point. Supabase-managed Auth and Storage need their own export/recovery treatment. Until a proper computer and backup tooling are available, do not claim a full backup is complete or run risky migrations.

## 4. Phase 1 — security, safety, and data integrity blockers

Prioritise these before broad feature development.

### 1A. Payment correctness
- Enforce one active payment attempt per booking with a database-level invariant or atomic server-side claim.
- Prevent checkout after a successful payment already exists.
- Make retries idempotent using a stable server-controlled idempotency key.
- Reconcile stale pending attempts against the payment provider before marking them failed.
- Handle webhook state transitions conditionally and verify affected-row counts.
- Reconcile successful payments against booking cancellation/completion state.
- Implement an authorised refund workflow before promising refunds.
- Add tests for duplicate requests, simultaneous checkout calls, late webhooks, cancellation races, wrong amount/currency, and repeated webhook delivery.

**Exit gate:** no duplicate charge path in tests; every provider event is idempotently reconciled; cancellation/refund states are explicit and support can verify the authoritative status.

### 1B. Booking and dispatch integrity
- Define allowed booking status transitions in server-side functions.
- Validate active city and service coverage on the server at booking creation and dispatch.
- Enforce location freshness and reject stale driver coordinates for dispatch.
- Add offer expiry and clear timeout behaviour.
- Prevent double acceptance and concurrent driver assignment.
- Keep drivers offline after safety, verification, or account restrictions.
- Ensure booking cancellation, driver rejection, and offer expiry return the booking to a consistent state.

**Exit gate:** concurrent offers and status changes cannot create multiple assigned drivers or contradictory booking states.

### 1C. Vehicle identity and passenger approval
- Add a booking-bound vehicle assignment record with an immutable snapshot of the proposed vehicle identity.
- Record approved vehicle ID, make/model, colour, registration/plate, photo reference, driver, proposal time, and confirmation state.
- Require passenger confirmation before trip start.
- If a vehicle changes, create a new proposal and require fresh passenger approval.
- Enforce that the assigned vehicle is approved, current, and eligible for that service.
- Restrict snapshots to the booking participants and authorised staff.
- Add audit events for proposal, confirmation, rejection, substitution, and cancellation.

**Exit gate:** no trip can start with an unconfirmed or ineligible vehicle; passenger sees the same vehicle identity that the server has bound to the booking.

### 1D. Safety reporting and incident integrity
- Separate case creation from notification delivery using a durable outbox/retry process.
- Add durable case reference and status visibility for the reporter.
- Add severity, owner, acknowledgement, escalation, closure reason, and append-only review events.
- Implement access logging and least-privilege evidence access.
- Define retention, legal hold, and deletion rules before changing cascade behaviour.
- Clearly label the emergency control as a phone-dial action unless a real dispatch operation exists.

**Exit gate:** a notification failure cannot silently prevent a report from being saved; sensitive case access is restricted and auditable.

### 1E. Access and data protection
- Review broad table grants, including TRUNCATE and other privileges not governed by RLS.
- Review default privileges for future tables and sequences.
- Review pending-booking row exposure to drivers; expose only necessary fields through a secure view/RPC.
- Add server-side file size and MIME validation for driver documents; do not rely on browser checks.
- Design safe document replacement, orphan cleanup, and deletion lifecycle.
- Review public profile photo exposure and map-provider location disclosure.
- Add admin MFA and staff access review before public launch, using features available on the current plan.
- Establish an account closure and privacy-request workflow after legal retention review.

**Exit gate:** documented permission matrix, negative cross-account tests, storage isolation tests, and approved privacy/retention rules.

## 5. Phase 2 — reliable core passenger and driver journey

Build the minimum complete end-to-end experience before adding advanced services.

### Passenger journey
1. Create or sign into an existing account.
2. Complete only the required profile details.
3. Select a service that is genuinely available in the passenger's city.
4. Enter pickup, destination, passenger/cargo details, and relevant service-specific information.
5. Review booking details and any disclosed price/charge information.
6. Submit the booking and receive a durable reference.
7. Review eligible driver offers with clear fare and driver/vehicle information.
8. Accept one offer explicitly.
9. Review and confirm the exact vehicle identity.
10. Track trip status with clear GPS freshness and network status.
11. Complete the trip and see a receipt/record.
12. Rate, report, or contact support through real available channels.

### Driver journey
1. Register and retain existing account identity.
2. Submit required identity and licence documents through private storage.
3. Register each vehicle separately with colour, make/model, plate, photo, and required documents.
4. Complete human verification and vehicle inspection.
5. Complete training and conduct acknowledgement.
6. Set an approved service area and working availability.
7. Receive only eligible nearby bookings.
8. Submit a fare offer and expiry.
9. Confirm the exact vehicle proposed for the trip.
10. Follow booking status transitions and safety requirements.
11. Complete trip and view transparent earnings/payment state.
12. Access support, complaints, and appeal routes.

### Reliability and usability
- Fix the service-worker/manifest filename mismatch and add service-worker registration only after a safe offline strategy is designed.
- Add clear loading, empty, success, retry, and error states.
- Improve form labels, keyboard focus, contrast, reduced motion, and mobile screen-reader behaviour.
- Pin or deliberately manage external SDK versions and review CDN integrity/security.
- Ensure map and location failure does not silently create false ETAs.
- Add pagination and durable status views instead of relying on a small latest-record window.
- Test on common Android browsers and iPhone Safari at narrow widths and low bandwidth.

**Exit gate:** a passenger and driver can complete the full journey in isolated test data, including rejected offers, expired offers, cancellation, network interruption, and recovery.

## 6. Phase 3 — service-specific product modules

Do not expose every service in every city by default. Each service needs its own availability, eligibility, booking fields, pricing disclosure, operational procedures, and support readiness.

### Ride
- Passenger count and accessibility needs where supported.
- Pickup and destination.
- Vehicle class and service area.
- Driver fare offer, expiry, acceptance, and confirmed vehicle.

### Bike / Express
- Distinguish passenger motorcycle transport from courier delivery if both are ever offered.
- Require the appropriate local legal and safety review.
- For courier: parcel dimensions/weight, content restrictions, sender/recipient, handover, delivery proof, and failed-delivery flow.
- Do not allow prohibited or dangerous goods.

### Logistics / Freight
- Cargo dimensions, weight, loading needs, vehicle class, route, insurance/cover disclosures, and delivery proof.
- Require vehicle and driver eligibility for cargo type.
- Add clear cancellation, waiting, loading, and damage terms.

### Executive
- Vehicle class, service standards, advance scheduling, wait time, and clear quoted fare.
- Do not imply premium vehicles are available until verified.

### Business / Corporate
- Verified company account and authorised employee roles.
- Booking approvals, cost centres, receipts, invoices, and audit history.
- Corporate billing only after credit, tax, reconciliation, and collections controls are approved.

**Exit gate:** each module has a complete schema, server validation, UI, policies, support process, and operational capacity before being activated.

## 7. Phase 4 — navigation, communications, and realtime

### Navigation and tracking
- Select mapping/geocoding/routing providers only after comparing coverage, licensing, privacy, reliability, and cost.
- Keep location collection purpose-limited and visible to the user.
- Track location freshness and accuracy; show stale/offline indicators.
- Use server-validated route/ETA data; never invent an ETA when routing is unavailable.
- Define location retention and access by trip state.
- Add battery, background-location, and low-network testing.

### Communications
- Start with secure booking-bound text messaging and clear participant access.
- Add push notifications only with device-token lifecycle, consent, delivery monitoring, and fallback.
- Add voice notes only with safe upload, size limits, malware checks, access control, and retention.
- Consider masked voice calls through a verified provider.
- Add video only after consent, distraction prevention, abuse reporting, bandwidth and privacy review.
- Never expose personal phone numbers by default.

**Exit gate:** communication and location permissions are tested on real devices; privacy and failure handling are documented; no notification is represented as proof of human response.

## 8. Phase 5 — AI booking and assistance

AI is an assistant to the booking process, not the authority for availability, pricing, dispatch, safety, or payments.

### Recommended architecture
- A server-side intake endpoint validates authenticated user, service, city, required fields, and rate limits.
- A deterministic service catalogue supplies the actual required fields and supported service/city combinations.
- AI may interpret natural language and ask for missing information one question at a time.
- A server-side validator checks all extracted values against allowed schema and real service configuration.
- A quote/booking preview shows pickup, destination, service, details, price source, and known limitations.
- The user must explicitly confirm before a booking is created.
- Booking creation uses server-controlled idempotency and returns a durable booking reference.
- AI must not invent a driver, vehicle, price, service coverage, route, ETA, payment state, or emergency response.
- Provide a manual form fallback whenever AI is unavailable.
- Log minimal operational metrics; avoid sending identity documents, sensitive reports, or unnecessary personal data to an AI provider.
- Apply strict usage quotas, cost ceilings, abuse controls, and an off switch.

### Rollout
1. Deterministic scripted prototype using fake fixtures.
2. Internal test with no live bookings and no paid AI calls.
3. Human-reviewed pilot using real service catalogue and server validation.
4. Limited public availability only after privacy, cost, reliability, and safety sign-off.

**Exit gate:** no booking can be created by an AI-generated guess; explicit user confirmation and server-side validation are mandatory.

## 9. Phase 6 — operations, support, and city readiness

- Recruit and verify drivers before advertising availability.
- Inspect each vehicle and bind approved vehicles to approved drivers.
- Train drivers and assess critical safety topics.
- Establish a real support channel, named owners, escalation coverage, and appeal review.
- Confirm emergency limitations and local referral instructions.
- Verify insurance, permits, transport rules, parcel/cargo obligations, tax, and consumer terms with qualified local advisers.
- Test payment settlement, reconciliation, refund authority, and finance reporting.
- Confirm service-specific capacity and actual driver/vehicle coverage in the city.
- Conduct a limited pilot with explicit user consent and monitored operating hours.
- Expand city by city only after measured performance and signed readiness review.

### City activation rule
A city must not be shown as live merely because a row is marked active in configuration. Activation requires approved drivers and vehicles assigned to that city, tested dispatch, real customer support, valid legal/operational arrangements, and a named local operations owner.

The first candidate for readiness assessment is Akure, followed by Ado-Ekiti only after Akure's pilot criteria are met. This is a proposed sequence, not a claim that either city is currently operating.

## 10. Testing strategy

### Automated tests
- Database migration up/down or documented forward-recovery test.
- RLS positive and negative tests for passenger, driver, admin, and anonymous roles.
- Booking transition and concurrency tests.
- Offer expiry and double-acceptance tests.
- Vehicle approval and passenger confirmation tests.
- Payment idempotency, webhook replay, cancellation race, and refund-state tests.
- Storage path, file type, file size, and cross-user access tests.
- Incident creation with notification failure.
- AI schema validation, prompt injection resistance, and explicit confirmation tests.

### Manual end-to-end tests
- New passenger, returning passenger, and existing account.
- Driver onboarding and rejected documents.
- Approved driver with multiple vehicles.
- Driver unavailable or outside service area.
- Passenger rejects offer; offer expires; another driver accepts.
- Vehicle changes after confirmation.
- GPS permission denied, stale location, low battery, and network loss.
- Cancellation before/after payment.
- Duplicate payment notification and delayed webhook.
- Accident report, harassment report, breakdown, parcel loss, and account recovery.
- iPhone Safari and Android Chrome.

### Release evidence
Each test run should record environment, commit, migration version, test account type, expected result, actual result, defects, and reviewer. Never use real customer accounts as disposable test records.

## 11. Observability and incident readiness

Before pilot, implement:
- Structured server logs with personal data minimised.
- Error monitoring for frontend and Edge Functions.
- Health checks for critical services.
- Payment and webhook reconciliation dashboard.
- Booking/dispatch failure metrics.
- GPS freshness and notification delivery metrics.
- Admin audit trail for sensitive actions.
- Alerts with a named responder and documented runbook.
- A tested rollback and incident communication process.

Monitoring without a person responsible for responding is not operational readiness.

## 12. Suggested delivery order and priority

| Priority | Workstream | Dependency |
|---|---|---|
| P0 | Full backup and restore rehearsal | Proper backup tooling and isolated project |
| P0 | Payment duplicate/race/refund correctness | Backup and test environment |
| P0 | Booking/dispatch state integrity | Database and server-side tests |
| P0 | Vehicle binding and passenger confirmation | Booking model and approved vehicle data |
| P0 | Incident durability and access control | Case workflow and notification outbox |
| P0 | RLS/grants/storage/privacy hardening | Permission inventory and regression tests |
| P1 | Passenger/driver core journey | P0 blockers resolved |
| P1 | Driver academy and vehicle inspection workflow | Support and verification owners |
| P1 | City-specific service activation | Verified driver and vehicle supply |
| P1 | Customer support/admin case tooling | Staff and operating process |
| P2 | Service-specific parcel, freight, executive, business | Core journey stable |
| P2 | Navigation and live tracking improvements | Provider and privacy decision |
| P2 | Chat and notifications | Access/retention and delivery design |
| P3 | AI booking assistant | Validated catalogue, APIs, quotas and manual fallback |
| P3 | Voice/video and advanced features | Consent, provider, moderation and cost readiness |

Priority indicates sequence and risk, not a promise of delivery dates.

## 13. Development workflow for every change

1. Read the relevant existing code, schema, policies, functions, and related audit.
2. State the exact problem and intended outcome.
3. Create a narrowly scoped task on the development branch.
4. Write a migration that is additive and safe for existing rows.
5. Review access policies and grants before UI integration.
6. Implement server-side logic before trusting client controls.
7. Add automated tests and negative access tests.
8. Test with isolated accounts and data.
9. Review diff for unrelated changes and secret exposure.
10. Record migration, rollback/recovery, and test evidence.
11. Obtain explicit approval before any production/main action.
12. Deploy only through an approved release plan and verify health after release.

Do not bundle unrelated schema changes into one large migration. Do not edit production settings or secrets during a feature task.

## 14. Phone-first working constraints

The project owner currently works from an iPhone and plans to obtain a computer later. Therefore:
- Continue documentation, architecture review, small code review, and planning from the phone where practical.
- Avoid destructive database work or complex backup claims from a mobile-only workflow.
- Wait for suitable local tooling before the full database/Auth/Storage backup and restore rehearsal.
- Keep instructions short, exact, and based on visible screens when owner interaction is necessary.
- Do not require borrowing a computer.
- Do not ask the owner to paste secrets or private credentials into chat.
- Where a task can be safely completed through connected repository tools, work directly on the development branch and report exactly what changed.

## 15. What is not approved or implemented by this roadmap

This document does not itself:
- Change application code, database schema, RLS, Auth, Storage, payment configuration, or Edge Functions.
- Activate any city or service.
- Recruit or approve drivers.
- Establish a staffed support centre, emergency dispatch, insurer, or roadside provider.
- Enable AI, maps, SMS, push, voice, video, or paid integrations.
- Authorise a production deployment or modification to the main branch.

## 16. Immediate next engineering tasks

When proper backup tooling and an isolated test environment are available, begin with this sequence:

1. Complete full backup and restore verification.
2. Build automated database/RLS regression tests around existing user and booking flows.
3. Fix payment-attempt uniqueness, idempotency, stale-attempt reconciliation, and refund state handling.
4. Harden booking/offer state transitions and dispatch concurrency.
5. Implement booking-bound vehicle assignment and passenger confirmation.
6. Make safety case creation durable and add case status/history.
7. Re-test the complete passenger and driver journey.
8. Only then select the smallest city/service pilot that has real operational capacity.

## 17. Approval and change control

The founder must approve:
- Any destructive schema change or data migration.
- Any production/main branch change or deployment.
- Any new paid service or recurring cost.
- Any payment, commission, refund, or driver payout policy.
- Any collection or external processing of new categories of personal data.
- Any public statement that a city, service, support channel, emergency capability, or insurance arrangement is live.

For each approved change, record the approver, date, commit, environment, migration, test evidence, and rollback/recovery plan.
