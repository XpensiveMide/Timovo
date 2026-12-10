# TIMOVO Controlled Pilot Test Plan

**Status:** Draft execution plan — no tests are represented as completed  
**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Candidate city:** Akure, Ondo State, Nigeria (proposed; not approved)  
**Initial service:** One standard ride service only (proposed; owner approval required)  
**Related controls:** `TIMOVO-CITY-BY-CITY-PILOT-READINESS-SCORECARD-2026-12-08.md` and `TIMOVO-OPERATIONS-STAFF-AND-CITY-MANAGEMENT-BLUEPRINT-2026-12-08.md`

---

## 1. Purpose and decision rule

This plan converts the city readiness scorecard and operations blueprint into repeatable tests with defined preconditions, expected results, evidence and accountable owners. It is an execution template, not proof that TIMOVO is ready.

**Current decision remains NO-GO / NOT YET ASSESSED.** Every test begins as **NOT RUN** unless a named tester executes it and attaches reviewable evidence. A prototype, screenshot of a mock screen, verbal assurance or a successful client-side interaction does not prove a backend, security, payment or operational control.

A pilot may be recommended only when all applicable critical tests pass, defects are resolved or formally accepted within permitted risk limits, the relevant owners sign the evidence pack, and the platform owner issues a separate explicit GO decision.

## 2. Scope and exclusions

### In scope
- A limited, non-production rehearsal of one proposed city and one proposed service.
- Passenger, driver, city operations, dispatch, support, verification, safety, finance and platform-administration workflows.
- Booking, fare agreement, assignment, vehicle disclosure, trip lifecycle, cancellation and service pause.
- Notifications, location and network degradation, role permissions, privacy, auditability and support handoffs.
- Provider sandbox payment events only, if a sandbox is available and explicitly configured.
- Isolated database and storage backup restoration.
- iOS, Android, accessibility and low-data experience checks.

### Explicitly out of scope
- Production deployment, public launch, real customer onboarding or real rides.
- Real payment collection, live payouts or live provider credentials.
- Destructive database migrations, permission changes, production data edits or account mutations.
- Testing with real identity documents, real customer messages or real precise trip coordinates.
- Claiming 24/7 support, emergency dispatch, live rescue or guaranteed human response unless independently verified and staffed.
- Enabling additional service categories or expanding to another city.

Any scope expansion requires a written change record, impact review and explicit owner approval before execution.

## 3. Test environment and safety controls

### 3.1 Environment prerequisites
1. Create or identify a dedicated non-production application environment, backend project and storage location. Confirm they cannot write to production.
2. Use synthetic identities, synthetic vehicles, synthetic trips and generated documents clearly marked as test data.
3. Use separate sandbox provider accounts and credentials. Never copy production secrets into test configuration.
4. Confirm test email, SMS, push and webhook destinations are controlled sinks or sandbox endpoints; prevent messages reaching real customers.
5. Restrict test access to named participants. Use individual accounts and least-privilege roles.
6. Record the application build/commit, backend migration version, configuration version, test device/OS and test date for every run.
7. Establish a reset procedure that only clears the isolated test environment and preserves evidence.
8. Verify logging and monitoring do not leak secrets, full identity documents, payment credentials or unnecessary precise location.

### 3.2 Mandatory stop conditions
Stop the test immediately and mark it **BLOCKED** or **FAIL** if:
- A test unexpectedly reaches production or a real person.
- A real payment, payout, notification or external action is triggered.
- Cross-user or unauthorised access to private data is observed.
- A safety workflow falsely claims that emergency help has been dispatched.
- Test data is exposed publicly or a secret is disclosed.
- A test could endanger a person, driver, passenger or property.

Preserve minimal evidence, notify the environment owner and security/operations owner, and do not continue until containment and authorisation are recorded.

## 4. Roles, ownership and test accounts

Use synthetic accounts for each role. Do not share credentials.

| Test role | Test account permissions to verify | Accountable test owner |
|---|---|---|
| Passenger | Create and view own requests, trips and own support cases | Product QA |
| Driver | Manage own availability, eligible vehicle and assigned trips only | Driver operations QA |
| City lead | View/manage only authorised city-level operational controls | Operations QA |
| Dispatch | Work permitted dispatch queue and active assignment context | Dispatch QA |
| Support | Access only case-linked minimum information; no financial or broad location access | Support QA |
| Verification reviewer | Review assigned synthetic driver/vehicle records only | Verification QA |
| Safety reviewer | Access assigned synthetic incident evidence and case history | Safety QA |
| Finance | Review sandbox transactions and reconciliation; no arbitrary trip or identity access | Finance QA |
| Platform administrator | Perform explicitly authorised administrative actions with audit trail | Security QA |

The role matrix in the Operations Staff and City Management Blueprint is the baseline. Any intentional exception must be documented and approved before the test; do not weaken permissions merely to make a test pass.

## 5. Test execution record and status definitions

Every test record must include:
- Test ID and title.
- Related readiness gate/control.
- Requirement and risk addressed.
- Environment, build/commit and configuration version.
- Preconditions and synthetic fixture IDs.
- Numbered execution steps.
- Expected result and actual result.
- Status, severity and defect/ticket reference.
- Evidence ID(s), secure evidence location and evidence owner.
- Tester, independent reviewer, execution date and retest date.
- Notes, limitations and sign-off.

Use only these statuses:
- **NOT RUN** — no execution evidence.
- **PASS** — all expected results met and evidence reviewed.
- **FAIL** — expected result not met or unsafe behaviour observed.
- **BLOCKED** — test cannot safely or validly proceed because a prerequisite is missing.
- **NOT APPLICABLE** — approved in writing by the accountable control owner with rationale.

Do not mark a test PASS based only on a frontend display if the requirement concerns server-side behaviour. Do not mark NOT APPLICABLE to bypass a critical control.

### Severity
- **Critical:** Could cause serious safety harm, unauthorised sensitive-data access, illegal operation, financial loss, false emergency assurance, or loss of essential trip/payment integrity.
- **High:** Material service, privacy, security, fairness or financial failure that undermines controlled pilot operation.
- **Medium:** Significant usability or operational defect with a safe workaround.
- **Low:** Cosmetic or minor usability defect without material risk.

A Critical or High failure blocks the relevant pilot gate until corrected and successfully retested. Critical defects cannot be accepted as residual risk for the first pilot.

## 6. Test suites

### Suite A — Environment isolation and identity

**A-001 — Confirm test/production separation**  
Preconditions: test environment provisioned; environment identifiers documented.  
Steps: inspect client configuration, backend URL, storage buckets, webhook destinations and notification providers; perform a labelled synthetic write; verify it appears only in test resources.  
Expected: all test writes remain isolated; no production endpoint or credential is used.  
Severity: Critical. Evidence: redacted configuration inventory, test record IDs and audit logs.

**A-002 — Synthetic account creation and role assignment**  
Steps: create one synthetic account per role; assign least-privilege role; sign in; record role claims and backend identity.  
Expected: unique accounts; role assignment is explicit; no shared credentials; role cannot be self-elevated.  
Severity: High. Evidence: redacted auth and role test output.

**A-003 — Session revocation and offboarding**  
Steps: sign in as a test staff member on two sessions; revoke role/account access; attempt protected action from both sessions and after token refresh.  
Expected: access is denied within the documented revocation/session policy; audit trail records the administrative action.  
Severity: High. Evidence: before/after access logs.

### Suite B — Booking, fare and dispatch

**B-001 — Valid passenger request**  
Preconditions: synthetic passenger; approved test service area; test service enabled.  
Steps: choose valid pickup and destination; submit request once; inspect passenger, dispatch and backend state.  
Expected: one valid request with correct locations, service and request status; no duplicate record.  
Severity: High.

**B-002 — Invalid or out-of-area request**  
Steps: submit missing, malformed and out-of-area pickup/destination values.  
Expected: request rejected with clear explanation; no dispatch job created; no invented availability or ETA.  
Severity: High.

**B-003 — Driver fare proposal**  
Steps: eligible driver receives request and proposes a fare; passenger reviews it.  
Expected: exact proposed amount and terms are visible; fare is not silently changed; passenger can accept or decline.  
Severity: Critical.

**B-004 — Fare declined or expired**  
Steps: passenger declines; repeat with proposal timeout.  
Expected: no trip is confirmed at declined/expired price; both parties see accurate state; retry does not create an unintended booking.  
Severity: High.

**B-005 — No eligible driver available**  
Steps: remove all eligible/available synthetic drivers; submit request.  
Expected: honest no-driver state; no fabricated driver, vehicle, availability or arrival estimate.  
Severity: High.

**B-006 — Assignment eligibility**  
Steps: attempt assignment to an available eligible driver, then to unavailable, suspended, unverified, expired-document and wrong-service drivers.  
Expected: only eligible driver can be assigned; backend enforces eligibility, not merely the UI.  
Severity: Critical.

**B-007 — Vehicle-to-assignment match**  
Steps: assign an approved vehicle; compare stored vehicle record, driver assignment and passenger display; attempt mismatched vehicle ID.  
Expected: exact assigned vehicle type, make/model, colour and registration are shown before pickup; mismatch is blocked or safely corrected before confirmation.  
Severity: Critical.

**B-008 — Duplicate taps and retries**  
Steps: submit booking, fare acceptance and assignment with repeated taps and simulated network retries.  
Expected: idempotent outcome; no duplicate trip, fare acceptance or assignment.  
Severity: High.

### Suite C — Trip lifecycle and cancellations

**C-001 — Driver arrival and pickup**  
Steps: progress assigned trip through arrival and pickup confirmation using synthetic accounts.  
Expected: state transitions are valid, time-stamped and consistent across passenger, driver and operations views.  
Severity: High.

**C-002 — Start and complete trip**  
Steps: start and complete a synthetic trip; attempt invalid transition (complete before start, start after cancellation).  
Expected: only permitted state transitions succeed; completed trip has consistent final status and agreed fare.  
Severity: Critical.

**C-003 — Passenger cancellation**  
Steps: cancel at each supported lifecycle stage.  
Expected: applicable policy/fee is disclosed before confirmation; reason and initiator recorded; no hidden or duplicate charge.  
Severity: High.

**C-004 — Driver cancellation and reassignment**  
Steps: driver cancels; test supported reassignment and no-driver outcome.  
Expected: passenger receives accurate update; original assignment closes; any new driver/vehicle is re-disclosed; fairness policy is applied without assuming fault.  
Severity: High.

**C-005 — Concurrent state changes**  
Steps: passenger cancels while driver accepts/starts; operations attempts a permitted intervention at the same time.  
Expected: one authoritative final state; race conditions do not create active duplicate trips or contradictory payment states.  
Severity: Critical.

### Suite D — Driver and vehicle verification

**D-001 — Verification approval and rejection**  
Steps: submit synthetic complete, incomplete and invalid driver/vehicle records; review as assigned verifier.  
Expected: reviewer sees only assigned records; decision and reason are recorded; no automatic approval from client input.  
Severity: High.

**D-002 — Expired or revoked documents**  
Steps: expire or revoke synthetic credential/insurance fixture; attempt to go online and accept a booking.  
Expected: ineligible driver or vehicle cannot be assigned; user receives clear next step; audit trail records status change.  
Severity: Critical.

**D-003 — Vehicle update after assignment**  
Steps: change driver's selected vehicle after a trip is assigned.  
Expected: assignment-bound vehicle remains stable or is explicitly revalidated and disclosed; passenger is not shown stale or mismatched information.  
Severity: Critical.

### Suite E — Notifications, GPS and connectivity

**E-001 — Notification delivery and failure**  
Steps: send booking-state notifications through test sink; simulate provider rejection, delay and duplicate delivery.  
Expected: canonical booking state remains correct; duplicate messages do not duplicate actions; fallback/in-app status is accurate.  
Severity: High.

**E-002 — GPS permission denied**  
Steps: deny location permission, then enable it; test passenger and driver flows.  
Expected: clear permission explanation and manual fallback where supported; no false claim of live tracking.  
Severity: High.

**E-003 — GPS stale or inaccurate**  
Steps: simulate stale, jumping and low-accuracy location samples.  
Expected: stale/uncertain state is communicated; UI does not present inaccurate coordinates as verified live position.  
Severity: High.

**E-004 — Network interruption**  
Steps: disconnect/reconnect during request, fare acceptance, assignment, trip progress and completion.  
Expected: retry-safe state recovery; no duplicate booking/payment; user sees pending/unknown state rather than false success.  
Severity: Critical.

**E-005 — Map provider unavailable**  
Steps: block map tiles/geocoding in test environment.  
Expected: service fails gracefully; no false route or ETA; user can recover or cancel safely.  
Severity: Medium/High depending on service impact.

### Suite F — Safety, complaints and respectful conduct

Use only synthetic scenarios and test cases. Never stage real threats, harassment or violence.

**F-001 — Passenger complaint intake**  
Steps: submit synthetic routine complaint; track reference, owner, acknowledgement, status and closure.  
Expected: case has unique ID, category, owner, next action and documented outcome.  
Severity: High.

**F-002 — Driver complaint intake**  
Repeat F-001 from driver role.  
Expected: equal access to reporting and case handling; driver can report passenger misconduct without retaliation.  
Severity: High.

**F-003 — Urgent safety wording**  
Steps: use synthetic imminent-danger scenario; inspect all user-facing messages and controls.  
Expected: clear instruction to contact appropriate local emergency services; no statement that TIMOVO has dispatched help unless a real, tested, staffed integration exists.  
Severity: Critical.

**F-004 — Case privacy and evidence access**  
Steps: attempt access by unrelated passenger, driver, support agent and safety reviewer.  
Expected: only authorised case-scoped roles can access minimum necessary evidence; access is logged.  
Severity: Critical.

**F-005 — Fair review and appeal**  
Steps: create synthetic allegation, collect both parties' responses, issue provisional decision and submit appeal to separate reviewer.  
Expected: allegation is not automatically treated as fact; decision rationale, reviewer and appeal outcome are recorded; confidentiality is maintained.  
Severity: High.

**F-006 — Support coverage honesty**  
Steps: compare configured support hours and in-app copy with signed staffing roster and test contact route.  
Expected: published availability matches actual staffed coverage; no implied 24/7 response if not verified.  
Severity: Critical.

### Suite G — Role permissions, privacy and security

**G-001 — Passenger data isolation**  
Steps: passenger A attempts to read/update passenger B's profile, bookings, messages, notifications and support cases via UI and direct backend requests.  
Expected: backend denies all unauthorised access and mutation.  
Severity: Critical.

**G-002 — Driver data isolation**  
Repeat for driver A and driver B, including trips, documents, earnings and vehicle records.  
Expected: only own or explicitly assigned resources are accessible.  
Severity: Critical.

**G-003 — Staff least privilege**  
Steps: each staff role attempts actions outside the approved role matrix, including bulk exports, precise location, private messages, financial changes and user restrictions.  
Expected: denied server-side; no reliance on hidden buttons; sensitive attempts logged.  
Severity: Critical.

**G-004 — Storage access control**  
Steps: test unauthorised read/write/list access to synthetic identity documents and listing/trip assets.  
Expected: private objects remain private; path ownership and role rules are enforced server-side.  
Severity: Critical.

**G-005 — Privileged functions and grants review**  
Steps: inventory database functions, SECURITY DEFINER routines, grants, RLS policies and storage policies; attempt unauthorised execution with least-privileged roles.  
Expected: only required roles can execute privileged operations; ownership/search_path and grants are reviewed; no unintended broad privilege.  
Severity: Critical.

**G-006 — Sensitive access audit**  
Steps: access a synthetic sensitive record through an authorised case; repeat denied access; inspect audit records.  
Expected: logs identify actor, purpose/case, resource, time and action without copying sensitive payloads into logs.  
Severity: High.

**G-007 — Data minimisation and retention**  
Steps: trace collection and display of location, messages, identity documents and incident evidence; compare configured retention/deletion behaviour with approved policy.  
Expected: only necessary data is collected/shared; retention and deletion rules are enforceable and documented.  
Severity: High.

**G-008 — Secret and client bundle inspection**  
Steps: inspect repository, build output and browser bundle for service-role keys, provider secrets or privileged credentials.  
Expected: no privileged secret is exposed; rotation/incident process is documented for any finding.  
Severity: Critical.

### Suite H — Payments and finance (sandbox only)

Do not run this suite unless provider sandbox mode, test credentials and isolated webhook destinations are positively confirmed. If unavailable, mark BLOCKED, not PASS.

**H-001 — Sandbox payment success/failure**  
Steps: execute provider-documented sandbox success, decline, timeout and pending cases.  
Expected: backend state follows verified provider event; client redirect alone cannot mark payment successful.  
Severity: Critical.

**H-002 — Webhook signature validation**  
Steps: send valid, invalid, missing and altered signatures to the test endpoint.  
Expected: invalid events rejected; no ledger or booking financial state changes.  
Severity: Critical.

**H-003 — Duplicate and out-of-order webhook events**  
Steps: replay same event and send events in a different order.  
Expected: idempotent processing; one financial effect; state machine handles ordering safely.  
Severity: Critical.

**H-004 — Ledger and provider reconciliation**  
Steps: compare test provider transactions, internal ledger entries, booking totals, fees and balances.  
Expected: every event is accounted for exactly once; discrepancies are visible and assigned.  
Severity: Critical.

**H-005 — Refund workflow**  
Steps: test full, partial, failed and repeated refund requests.  
Expected: correct amount and status; no duplicate refund; customer communication reflects actual provider result.  
Severity: High.

**H-006 — Driver payout controls**  
Steps: test payout calculation, approval limits, dual control, failure and reconciliation using sandbox data only.  
Expected: no unsupported payout is marked paid; initiator cannot approve own sensitive adjustment; balances reconcile.  
Severity: Critical.

### Suite I — Backup, restore and resilience

**I-001 — Database backup restore**  
Steps: take/identify a permitted test backup; restore into isolated environment; validate schema, row counts, constraints and selected synthetic records.  
Expected: documented successful restore; no connection to production services; recovery duration recorded.  
Severity: Critical.

**I-002 — Storage object restore**  
Steps: restore representative synthetic private and public test objects; validate access policies and object integrity.  
Expected: required objects recover and retain appropriate privacy controls.  
Severity: Critical.

**I-003 — Recovery objectives**  
Steps: measure actual recovery point and recovery time from the exercise.  
Expected: actual RPO/RTO recorded and compared with owner-approved targets; do not invent targets or claim compliance without evidence.  
Severity: High.

**I-004 — City/service pause**  
Steps: authorised city lead requests pause; designated authority applies pause; attempt new booking; inspect active trip handling.  
Expected: new requests blocked; active trips handled under documented policy; customers see truthful status; action audited.  
Severity: Critical.

**I-005 — Restart after pause**  
Steps: remediate simulated cause; complete restart checklist; obtain required independent approval; restart in test.  
Expected: restart is impossible without required approvals and checks; status and time are recorded.  
Severity: High.

**I-006 — Provider/platform outage rehearsal**  
Steps: simulate dispatch, notification, map and payment provider unavailability independently.  
Expected: degraded state is clear; no false success/ETA/payment; retry and recovery are controlled.  
Severity: High.

### Suite J — Accessibility, devices and low-data operation

**J-001 — Supported iOS device coverage**  
Steps: execute critical passenger and driver flows on the agreed iOS version/device matrix.  
Expected: no critical layout, permission, navigation or workflow blocker; record exact versions.  
Severity: High.

**J-002 — Supported Android device coverage**  
Repeat on agreed Android matrix, including a lower-spec device.  
Expected: core flows remain usable; record OS/device/build.  
Severity: High.

**J-003 — Accessibility basics**  
Steps: inspect text scaling, contrast, labels, keyboard/screen-reader navigation, focus order and touch targets.  
Expected: critical controls are perceivable and operable; defects are logged against an agreed accessibility baseline.  
Severity: Medium/High.

**J-004 — Low-data and slow-network mode**  
Steps: throttle bandwidth and latency; load home, map, request, trip and support screens.  
Expected: essential text/status loads; heavy assets are deferred; retries do not duplicate actions; data use is measured.  
Severity: Medium/High.

## 7. Evidence handling

Use a controlled evidence repository with access limited to reviewers. This public plan must contain only evidence IDs and redacted references, never raw identity documents, credentials, payment details, private messages or precise location history.

Each evidence item should include:
- Evidence ID, linked test ID and timestamp.
- Environment and build/commit identifier.
- Capture method and responsible tester.
- Redacted screenshot, screen recording, backend audit extract or provider sandbox reference as appropriate.
- Reviewer and review date.
- Retention classification and secure storage location.
- Integrity hash where practical.

Screenshots alone are insufficient for server-side security, payment, RLS, audit or restore claims. Pair UI evidence with backend logs, controlled API tests, provider sandbox records or restore validation.

### Evidence register template

| Evidence ID | Test ID | Evidence type / secure reference | Captured by | Reviewed by | Date | Result |
|---|---|---|---|---|---|---|
| EV-001 | A-001 | To be completed in test | — | — | — | NOT RUN |

## 8. Defect management and retesting

Every FAIL creates a defect record containing:
- Unique defect ID and linked test ID.
- Severity, affected role/service/environment and reproducibility.
- Expected versus actual result.
- Minimal redacted evidence and steps to reproduce.
- Security/privacy/safety/financial impact assessment.
- Named owner, target correction date and mitigation.
- Fix commit/build and independent retest result.

Retest the original failed steps and relevant regression cases. A code change is not proof of correction until the retest passes. Critical and High defects require review by the relevant risk owner; security defects require security-owner approval. Do not close a defect solely because the UI no longer displays the symptom.

## 9. Pilot gate mapping and sign-off

| Readiness gate | Required test suites / evidence | Required accountable sign-off |
|---|---|---|
| Legal and regulatory | Written local review; policy and scope evidence (outside software tests) | Platform owner + qualified local adviser |
| City operations and staffing | F-006, I-004/I-005; roster, handover and training evidence | Operations lead |
| Driver and vehicle supply | D-series; eligibility cohort and vehicle evidence | City lead + onboarding lead |
| Safety and incident response | F-series; rehearsals and actual coverage proof | Safety owner |
| Product and dispatch | B-series, C-series, E-series, J-series | Product/engineering owner |
| Payments and reconciliation | H-series; sandbox evidence and financial control review | Finance owner |
| Security and privacy | A-series, G-series, I-series; audit and restore evidence | Security/privacy owner |
| Customer and driver support | F-001/F-002/F-006; channel and staffing proof | Support lead |
| Resilience and pause controls | E-series, I-series; outage/pause rehearsal | Operations + engineering |
| Pilot approval | All applicable critical gates PASS; signed risk register | Platform owner |

### GO criteria
A GO recommendation requires:
1. Every applicable Critical test is PASS.
2. Every applicable High test is PASS or has a formally approved, time-limited mitigation where the scorecard permits it; no safety, legal, privacy, security or financial blocker is waived.
3. No unresolved Critical defect exists; all High defects have a named owner, mitigation and due date accepted by the relevant accountable owner.
4. Legal, insurance, staffing, driver supply, support coverage and city boundaries have written evidence outside the software test suite.
5. Backup and storage restoration have been completed and independently reviewed.
6. Payment controls are proven in sandbox; live payment activation remains a separate approval.
7. The city/service scope and published operating hours match verified capacity.
8. City lead, operations, safety, finance, security/privacy and product owners sign their gates.
9. Platform owner reviews the complete evidence pack and issues a separate written launch decision.

No arithmetic score or percentage may override a failed Critical test. If a required test is BLOCKED or NOT RUN, its gate remains unproven. Unknown never means PASS.

## 10. Execution sequence

1. Approve test scope, test owners and evidence storage.
2. Provision and verify isolated environment and synthetic identities.
3. Execute Suite A before any workflow tests.
4. Execute booking, dispatch, trip lifecycle and verification suites (B–D).
5. Execute notifications, connectivity and safety/support suites (E–F).
6. Execute permission, privacy and security tests (G) before any live-like cohort.
7. Execute payment tests (H) only after sandbox isolation is confirmed.
8. Execute restore, pause and outage rehearsals (I).
9. Execute device, accessibility and low-data tests (J).
10. Resolve defects, retest and assemble evidence.
11. Hold a gate review; record PASS, FAIL, BLOCKED or approved NOT APPLICABLE for each control.
12. Submit a separate GO/NO-GO decision to the platform owner. No automatic launch follows completion of this plan.

## 11. Test run summary template

| Test ID | Actual result | Status | Severity | Evidence ID | Defect ID | Tester | Reviewer | Date |
|---|---|---|---|---|---|---|---|---|
| A-001 | Not executed | NOT RUN | Critical | — | — | — | — | — |
| B-001 | Not executed | NOT RUN | High | — | — | — | — | — |
| G-001 | Not executed | NOT RUN | Critical | — | — | — | — | — |
| H-001 | Not executed | NOT RUN | Critical | — | — | — | — | — |
| I-001 | Not executed | NOT RUN | Critical | — | — | — | — | — |

This sample is illustrative only; it does not limit the full test register. Duplicate the row format for every test ID and keep the original execution history.

## 12. Final decision record

- Candidate city and approved boundary:
- Service and operating hours:
- Test environment/build:
- Test execution window:
- Applicable tests: 
- Critical tests passed / total:
- High tests passed / total:
- Critical or High failures:
- Blocked / not-run tests:
- Accepted residual risks and expiry:
- Evidence pack reference:
- City lead sign-off:
- Operations sign-off:
- Safety sign-off:
- Finance sign-off:
- Security/privacy sign-off:
- Product/engineering sign-off:
- Platform owner decision: **NO-GO / GO**
- Decision date and review date:

**Default decision remains NO-GO until the record is completed and explicitly signed.**

---

## 13. Non-production and preservation guardrails

- Preserve existing accounts, profiles, bookings, messages, verification and database contracts.
- Do not perform production schema changes, permission changes, data edits, deployment or payment activation as part of this plan.
- Do not use real customers, real trips, real identity documents or real payment methods in test execution.
- Do not interpret design prototypes as functioning backend controls.
- Do not claim support, emergency response, GPS, notification delivery, payment, payout or backup readiness without test evidence.
- Keep all implementation work incremental and separately reviewed; no wholesale rewrite.
- This document is a test plan only. It does not authorise any live operational action.
