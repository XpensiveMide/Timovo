# TIMOVO Technical Test Environment and Automation Blueprint

**Status:** Architecture and execution blueprint — not implemented  
**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Companion documents:**
- `TIMOVO-CONTROLLED-PILOT-TEST-PLAN-2026-12-08.md`
- `TIMOVO-PILOT-TEST-EVIDENCE-WORKBOOK-2026-12-08.md`
- `TIMOVO-CITY-BY-CITY-PILOT-READINESS-SCORECARD-2026-12-08.md`
- `TIMOVO-EXISTING-FRONTEND-VISUAL-AUDIT-AND-SCREEN-BY-SCREEN-REDESIGN-PLAN-2026-12-08.md`

---

## 1. Executive recommendation

Build a **strictly isolated test system** before automating tests against TIMOVO's real workflows. The first priority is not a large test framework; it is proving that test builds, credentials, database writes, storage objects, notifications and payment events cannot reach production.

The inspected frontend baseline is a large, single-page `index.html` with embedded CSS/JavaScript, Supabase JS loaded from a CDN, and dynamically inserted role dashboards. No root `package.json`, Playwright config, Vitest config or Supabase CLI config was found at the inspected branch paths. This is a limited path check, not proof that no automation or configuration exists elsewhere in the repository. The first implementation task must inventory the complete repository and current runtime configuration before selecting commands or changing structure.

**Recommended initial tooling, subject to compatibility verification:**
- **Playwright** for browser-based end-to-end and cross-browser regression tests.
- **GitHub Actions** for pull-request and branch automation, once a safe workflow is approved.
- **Supabase CLI and isolated Supabase project** for local/test database lifecycle and migrations, where supported by the current schema.
- **SQL-level/RLS tests** using the database's supported test approach; pgTAP can be evaluated if compatible and available.
- Small, dependency-light JavaScript test utilities for pure functions only after code boundaries are identified.

Do not add tools or refactor the app merely to satisfy a preferred stack. Preserve current IDs, handlers, Supabase calls, role checks, forms and data contracts.

## 2. Safety boundary and non-goals

This blueprint authorises documentation and planning only. It does not authorise:
- production code, schema, RLS, storage, account or data changes;
- production secrets being copied to a test system;
- Cloudflare production configuration changes or deployments;
- live payments, payouts, customer messages or real-world rides;
- merging to `main`, public launch or city expansion.

All first implementation work must be performed in a separately approved development branch and isolated non-production resources. Any production-facing action requires separate explicit approval and release gates.

### Non-negotiable isolation rule

A test is not safe merely because the URL says “preview” or the Git branch is not `main`. A preview frontend can still call a production Supabase project if its endpoint or keys are shared. A sandbox payment button can still be dangerous if it points at live credentials. Every test environment must be verified end-to-end before use.

## 3. Environment topology

Use separate resource boundaries, not just different labels.

| Environment | Purpose | Backend/data | External services | Allowed use |
|---|---|---|---|---|
| Local developer | Fast isolated development | Local mock or local Supabase stack; synthetic data | Local stubs only | Unit/component and developer smoke tests |
| Shared QA | Repeatable integration testing | Dedicated non-production Supabase project | Test email/SMS/push sinks; map test config; payment sandbox only | Integration, RLS, E2E and regression |
| Preview | Review a specific branch/commit | Must use QA backend or a disposable isolated backend; never production | QA-only endpoints and secrets | Product-owner and QA acceptance |
| Production | Real service | Existing production project and data | Live providers | Not a test environment; no automated destructive tests |

### 3.1 Environment identity checks

Before every test run, the harness should display and validate:
- environment name and immutable environment identifier;
- frontend commit/build ID;
- Supabase project reference and API URL host;
- storage bucket names;
- payment mode and provider account identity;
- notification and webhook destinations;
- test fixture namespace;
- test run ID and start time.

A run must fail closed if the environment is unknown, if any destination is not allow-listed, or if a production identifier is detected. Do not rely only on a manually entered environment label.

### 3.2 Supabase isolation

Preferred approach:
1. Preserve the existing production Supabase project untouched.
2. Provision a separate QA Supabase project with its own project reference, anon key, database, storage and auth users.
3. Apply schema changes only through reviewed, version-controlled migrations in the QA project.
4. Populate only synthetic fixtures.
5. Use QA-specific redirect URLs, email settings, storage buckets, Realtime settings and function secrets.
6. Verify that QA credentials cannot access production resources.
7. Restrict dashboard access and credentials to named project contributors.

If budget or plan limitations prevent a second hosted project, use a local Supabase stack for early tests and postpone hosted integration testing until a safe QA project is available. Do not use production as the fallback.

### 3.3 Cloudflare and preview isolation

- Use a feature-branch preview only after confirming the preview build receives QA-only configuration.
- Inspect whether Supabase URLs/keys are hard-coded in `index.html` or injected at build/runtime. Do not assume a Pages environment variable overrides a hard-coded endpoint.
- Do not attach a production custom domain to QA.
- Keep production secrets unavailable to preview builds and forked pull requests.
- Disable live payment and real outbound notification routes in QA.
- Require a named reviewer before preview links are shared outside the project team.

## 4. Repository and application discovery gate

Before installing dependencies or changing the app, perform a read-only inventory of:
- repository tree and branch protection/review conventions;
- current `index.html` and all linked assets/scripts;
- Supabase URL and public key source, auth redirects and storage paths;
- database migration history and schema snapshot availability;
- Edge Functions, triggers, RLS policies, grants and SECURITY DEFINER functions;
- Cloudflare Pages build configuration and preview environment settings;
- current payment, map, email, SMS, push and webhook integrations;
- existing test scripts, workflow files, lockfiles and dependency versions.

Record findings in a versioned environment inventory. Never copy a service-role key into browser code, CI logs or public artifacts. Any uncertainty about a production endpoint blocks test execution until resolved.

## 5. Automation architecture

Use a layered test strategy. Keep fast checks close to code and expensive end-to-end checks on controlled QA.

### Layer 1 — Static and repository checks
Automate:
- HTML validation and basic markup integrity;
- JavaScript syntax checks;
- dependency and secret scanning;
- accidental credential detection;
- formatting/linting only after a compatible toolchain is selected;
- change-scope checks for protected files and release configuration.

The current monolithic HTML file means static validation is especially important. Fixing markup must be a separately reviewed code change, not silently bundled into this blueprint.

### Layer 2 — Unit tests
Test pure functions without network or database access:
- fare formatting and validation;
- service and booking-state mapping;
- form validation;
- time/status formatting;
- permission display helpers;
- retry/idempotency key generation where present.

Do not mock away a security rule and then claim the backend is secure. Unit tests cannot prove RLS or server-side authorization.

### Layer 3 — Database and API integration tests
Against QA only:
- authentication and role claims;
- RLS read/write denial between unrelated users;
- storage path ownership and private-object access;
- permitted trip/booking state transitions;
- driver and vehicle eligibility;
- idempotency and duplicate request behaviour;
- trigger/function side effects and audit records;
- notification event creation;
- payment webhook verification in sandbox.

Use independent synthetic accounts for each role. Exercise both allowed and denied paths. Verify outcomes directly at the database/API boundary as well as through the UI.

### Layer 4 — Browser end-to-end tests
Use Playwright after checking runtime compatibility. Cover:
- passenger registration/login and booking request;
- driver login, availability and fare proposal;
- passenger offer review, acceptance and decline;
- exact vehicle identity before pickup;
- trip start/completion/cancellation;
- support and safety-report entry;
- role-specific dashboard access;
- responsive layouts and error states.

Run a small smoke set on every proposed pull request; run broader regression on the QA branch. Avoid tests that depend on fragile fixed sleeps; wait for authoritative UI state and backend conditions.

### Layer 5 — Operational and resilience exercises
Human-led with automation support:
- backup and storage restore;
- city/service pause and restart;
- provider outage simulation;
- emergency wording and actual support roster validation;
- staff permission and handover review;
- final pilot go/no-go.

These controls cannot be reduced to a green CI badge.

## 6. Suggested browser test approach

Playwright is a candidate, not yet installed or approved. First verify Node/runtime support, repository layout and dependency policy. If compatible, create a dedicated test folder and configuration without reorganising the application.

Potential structure (illustrative only):
```text
tests/
  e2e/
    passenger-booking.spec.ts
    driver-offer.spec.ts
    trip-lifecycle.spec.ts
    role-access.spec.ts
    safety-support.spec.ts
  integration/
    auth-and-rls/
    storage-access/
    booking-state/
    payment-webhooks/
  fixtures/
    synthetic-users.ts
    synthetic-vehicles.ts
    synthetic-trips.ts
  helpers/
    environment-guard.ts
    test-run-id.ts
    evidence-metadata.ts
```

The structure must be adapted to the actual repository; do not create empty scaffolding just for appearance.

### Browser matrix
- Chromium for the primary CI smoke suite.
- WebKit for Safari-like behaviour where supported.
- Firefox for an additional compatibility pass where cost and reliability justify it.
- Real iOS Safari and Android Chrome manual acceptance on the agreed device matrix before pilot recommendation.

A desktop browser emulator is not a substitute for testing real iPhone and Android permission prompts, location behaviour, keyboard layout and network transitions.

## 7. Synthetic test data and fixture management

### 7.1 Test identities
Create unique synthetic identities for:
- passenger A and passenger B;
- eligible driver A and eligible driver B;
- unavailable, suspended and unverified drivers;
- city lead, dispatch, support, verification, safety and finance roles;
- restricted and platform-admin accounts for negative privilege tests.

Use reserved test email domains or controlled mail sinks. Do not use real phone numbers, personal addresses, actual identity documents or reused customer accounts.

### 7.2 Fixture namespace
Every fixture must include a test run ID and a clearly recognisable synthetic marker. Test data should be easy to identify and safe to reset in the isolated environment.

### 7.3 Deterministic setup and cleanup
- Seed only through a controlled test fixture process.
- Use unique IDs per run to prevent collision.
- Make setup repeatable and cleanup idempotent.
- Keep evidence separate from disposable fixture data.
- Never use a broad delete/reset command unless the environment guard has positively verified the isolated QA project reference.
- Prefer disposable test tenants/projects for destructive tests.

## 8. Credentials, secrets and pipeline permissions

- Store QA secrets only in the approved CI secret store or protected environment.
- Use least-privilege, short-lived credentials where supported.
- Do not use a Supabase service-role key in browser tests or client-side bundles.
- Restrict privileged database test credentials to server-side jobs, and only against QA.
- Mask secrets from logs and artifacts.
- Do not expose secrets to untrusted fork pull requests.
- Require protected-branch review and approval for workflow changes that access secrets.
- Rotate any secret suspected of exposure and record the incident.
- Use separate credentials for map, email, SMS, push and payment sandbox integrations.

The preferred test path should use the public/anon client key with real user sessions for RLS checks. A privileged setup helper may seed fixtures in QA, but tests must then reconnect as the individual test roles and prove denied access.

## 9. CI pipeline design

Do not add a workflow until repository discovery and environment isolation are verified. The intended pipeline stages are:

1. **Pull request opened/updated:** static checks, HTML/JS validation, dependency and secret scan.
2. **Fast unit suite:** pure-function tests; no external production calls.
3. **QA integration suite:** only after explicit QA environment approval; validate environment identity before connecting.
4. **Browser smoke suite:** limited passenger/driver flows using synthetic accounts.
5. **Security negative tests:** RLS, storage, role and privileged-action checks in QA.
6. **Evidence publication:** upload redacted run summary, commit, environment ID, test IDs, statuses and artifact references.
7. **Human gate:** required reviewers assess Critical/High failures before merge or release.

### Fail-closed requirements
- Unknown environment = fail.
- Production project reference = fail and stop.
- Live payment mode = fail and stop.
- Unapproved external notification destination = fail and stop.
- Missing synthetic test account = blocked, not a fake pass.
- Test cleanup failure = flag run and quarantine environment.
- Critical test failure = pipeline failure.
- Test evidence missing = no PASS status.

Never run destructive tests automatically on every commit. Never run test suites against `main` production resources.

## 10. Test-run evidence and traceability

Every automation run should generate a machine-readable summary containing:
- run ID and UTC timestamp;
- commit SHA and branch;
- test environment identifier;
- application build and backend migration version;
- test IDs from the Controlled Pilot Test Plan;
- status and duration per test;
- browser/device/runtime version;
- evidence artifact IDs;
- defect IDs and failure summaries;
- cleanup result;
- CI workflow/run reference.

Map automated test names directly to workbook IDs, for example:
- `A-001` environment guard;
- `B-001` passenger request;
- `B-003` driver fare proposal;
- `B-007` vehicle assignment match;
- `G-001` passenger data isolation;
- `G-004` storage access control;
- `H-002` webhook signature validation;
- `I-001` database restore.

The evidence workbook remains the human-reviewed source of truth for pilot sign-off. A CI run can provide evidence, but cannot approve a city launch.

## 11. Observability and diagnostics

In QA, collect:
- client errors and failed network requests;
- API response status and correlation/request IDs;
- database errors and policy denials;
- Edge Function logs where used;
- notification provider sandbox outcomes;
- webhook processing outcomes and idempotency references;
- test runner traces, screenshots and redacted videos.

Logs must not contain access tokens, service keys, full identity documents, payment credentials, full private message bodies or unnecessary precise location data. Use correlation IDs rather than copying sensitive payloads into evidence.

Set retention for QA artifacts and delete them according to the approved policy. Restrict access to raw traces and screenshots because they may contain personal or operational data even in a test system.

## 12. Reliability, performance and low-data checks

Automate controlled, repeatable scenarios for:
- slow network and request timeouts;
- retry and duplicate submission;
- map tile/geocoding outage;
- notification delay/failure;
- browser refresh during booking state transitions;
- stale location and permission denial;
- mobile viewport and form overflow;
- basic page load and interaction timing under a documented test profile.

Do not publish a performance target until product owners define acceptable thresholds and test conditions. Record baseline, device, network profile, sample size and variance. Do not use synthetic load tests against production or third-party live services.

## 13. Payment and notification simulation

### Payments
- Use provider test mode and sandbox credentials only.
- Assert that a client redirect cannot mark a payment successful.
- Test webhook signature rejection, duplicate events, out-of-order events, timeouts and reconciliation.
- Use a fake payment adapter for most unit/E2E cases; reserve provider sandbox tests for integration.
- Block test execution if sandbox identity cannot be independently verified.
- No live payouts or real payment activation under this blueprint.

### Notifications
- Route email/SMS/push to controlled sinks or provider sandboxes.
- Use synthetic recipients only.
- Test delivery failures, duplicate delivery, retry and canonical in-app state.
- Never contact real users during automated testing.

## 14. Mapping the pilot plan to automation

| Pilot test plan area | Automation potential | Human review still required |
|---|---|---|
| A — isolation and identity | Strong: environment guard, auth, session and role checks | Confirm infrastructure boundaries and access roster |
| B — booking/fare/dispatch | Strong for valid/invalid flows, duplicate requests and eligibility | Fare fairness and service policy |
| C — trip lifecycle | Strong for allowed/denied state transitions | Real operational suitability |
| D — verification | Strong for synthetic status and expiry enforcement | Document policy and actual reviewer competence |
| E — notifications/GPS/network | Partial; mock providers and simulated permissions/network | Real device behaviour and location quality |
| F — safety/support | Partial; form, privacy, case-state and wording checks | Actual staffing, response capacity and emergency boundary |
| G — privacy/security | Strong for automated negative access tests | Threat model, legal/privacy review and incident readiness |
| H — payments | Strong in sandbox | Finance controls, provider account verification and live activation decision |
| I — restore/resilience | Partial; scripted restore validation | Recovery objectives, operational pause authority and restart approval |
| J — device/accessibility | Partial automated checks | Manual assistive technology and real device review |

## 15. Rollout phases and exit criteria

### Phase 0 — Read-only discovery
Deliverable: repository/runtime/environment inventory.  
Exit: production endpoints, secrets boundaries, build method and existing test tooling are understood.

### Phase 1 — Isolated QA foundation
Deliverable: dedicated QA backend/project, controlled storage and notification sinks, synthetic identities, environment guard.  
Exit: positive evidence that test writes cannot reach production; QA access list reviewed.

### Phase 2 — Static and browser smoke automation
Deliverable: HTML/JS validation and a small Playwright smoke suite if compatible.  
Exit: repeatable test run with commit/environment metadata and no production calls.

### Phase 3 — Security and integration tests
Deliverable: RLS, storage, role, booking state and idempotency checks.  
Exit: allowed and denied paths proven using individual synthetic accounts.

### Phase 4 — Full controlled pilot regression
Deliverable: mapping of all applicable pilot plan cases to automated/manual evidence.  
Exit: workbook updated from actual results; Critical/High failures resolved and independently retested.

### Phase 5 — Operational rehearsals and sign-off
Deliverable: restore, pause/restart, support, safety and staffing evidence.  
Exit: all accountable owners sign; platform owner makes separate written GO/NO-GO decision.

No phase automatically authorises deployment or public launch.

## 16. Risks and safeguards

| Risk | Safeguard |
|---|---|
| Preview accidentally points at production Supabase | Environment identity guard and separate QA project |
| Production secret appears in frontend/CI | Secret scanning, least privilege and rotation process |
| Tests mutate real user records | Synthetic accounts and QA-only credentials |
| Cleanup deletes wrong data | Project-ref allow-list, run namespace and disposable QA resources |
| UI passes while backend access is insecure | Direct API/RLS negative tests |
| Mock payment mistaken for real readiness | Clear sandbox labels and finance review |
| Automated safety test gives false assurance | Human review of staffing and emergency boundaries |
| Flaky E2E tests create false failures | Deterministic fixtures, state-based waits, trace review |
| Test logs expose sensitive content | Redaction, limited retention and access control |
| Automation changes existing behaviour | Baseline regression tests and separately reviewed incremental changes |

## 17. Decisions required before implementation

1. Confirm whether a separate hosted Supabase QA project can be provisioned; otherwise begin with local-only tests.
2. Confirm Cloudflare preview builds can be isolated from production credentials and endpoints.
3. Confirm supported Node/runtime version and whether Playwright fits repository constraints.
4. Confirm approved CI provider and who may approve workflows with secret access.
5. Assign test environment owner, security reviewer and evidence repository owner.
6. Approve synthetic test identity and data-retention policy.
7. Define mobile device/OS support matrix and performance thresholds.
8. Confirm which payment, map, notification and messaging integrations have genuine sandbox modes.

Until these are resolved, automation implementation remains blocked at the planning/discovery stage.

## 18. Immediate next work package

The next safe implementation sequence is:
1. Read-only repository and runtime inventory.
2. Verify current Supabase endpoint/key source and Cloudflare preview configuration without changing either.
3. Produce an environment separation checklist and confirm the QA project boundary.
4. Only after explicit approval, provision the isolated QA environment.
5. Add environment guard and static checks.
6. Add the first browser smoke tests and link them to workbook IDs A-001, B-001 and B-003.

**Preservation statement:** This document is a blueprint only. It does not add dependencies, test code, CI workflows, environment variables, secrets, Supabase resources, Cloudflare configuration, database changes, production deployments or user-data mutations.
