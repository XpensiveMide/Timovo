# TIMOVO — Prioritised Repair Roadmap and Safe Implementation Sequence

**Date:** 7 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Production branch:** `main`  
**Decision:** NO-GO for public ride operations and live payments until release gates below are closed.

## Purpose
This roadmap turns the accumulated security, safety, reliability, payment and operational audits into one ordered implementation programme. It avoids parallel, overlapping fixes and makes dependencies explicit. It is a plan, not proof that any repair has been implemented.

## Non-negotiable operating rules
- Preserve existing user accounts, listings, driver applications, bookings, messages, verification evidence and other valid records. Upgrade, do not destroy.
- No direct production schema changes, data rewrites, secret rotation, Edge Function deployment, payment activation or Cloudflare production deployment during this repair programme.
- Keep all code and SQL drafts on `feature/timovo-live-trip-map`.
- Recover the exact migration history and establish a verified backup/restore path before any live schema change. Never reconstruct missing migrations from filenames or guess at production schema.
- Use free-tier-compatible approaches where possible. Do not add paid services without explicit approval and a cost explanation.
- Each database change must have a reversible migration, preflight checks, post-change verification, least-privilege review and rollback plan.
- Use synthetic accounts and provider test mode in an isolated environment. Never test by charging real passengers or changing real driver availability.
- A written policy is not an enforced safeguard. Every eligibility rule must be enforced server-side and tested against direct API calls and concurrency.

## Priority order

### Phase 0 — Preserve and make changes reproducible (P0 prerequisite)
**Goal:** make it possible to repair TIMOVO without losing existing data or being unable to restore it.

1. Recover exact SQL for all live migrations and reconcile the 39-entry live migration history with repository history.
2. Create and verify a database backup, Storage object backup and separate encrypted offsite copy.
3. Restore into a disposable isolated Supabase project/environment and verify row counts, key relationships, Storage object access and auth-independent application integrity.
4. Establish a migration manifest and reproducible deployment checklist.
5. Inspect GitHub branch protections and require reviewed promotion from feature branch to main.
**Exit evidence:** successful restore rehearsal; checksums; migration history matches; rollback rehearsal; no guessed SQL.

### Phase 1 — Dispatch integrity and physical safety (P0)
**Goal:** prevent unsafe or contradictory assignments before any public ride operation.

1. Enforce exactly one active booking per driver. Make `driver_set_availability(true)` reject drivers with an accepted, arrived or in-progress trip. Enforce this under race-safe database locks/constraints in availability, offer creation and offer acceptance.
2. Prevent duplicate active fare offers for the same driver and booking; define offer revision/replacement history and expiry.
3. Add vehicle-specific approval, reviewer, timestamps, evidence references, expiry/revocation and versioning.
4. Require mandatory vehicle identifiers, including colour, make/model and plate where legally applicable.
5. Bind an approved vehicle ID and immutable identity snapshot to the offer and booking at acceptance. Require passenger approval and audit trail for any substitution.
6. Require a versioned driver standards acceptance and per-shift fitness-for-duty declaration before online status; enforce on server.
7. Add an account safety restriction state, proportionate enforcement and appeals, checked by online, offer, acceptance and trip operations.
8. Define cancellation/safety-exit state transitions and prevent unresolved safety incidents from being automatically reassigned.
**Exit evidence:** database constraints/RPCs reviewed; simultaneous booking/offer/availability tests pass; no unapproved vehicle dispatch; documented fair appeals and safe refusal path.

### Phase 2 — Booking and passenger journey reliability (P0/P1)
**Goal:** ensure one intentional booking, clear pricing and correct service details.

1. Add a stable booking request/idempotency key with a unique database constraint and atomic create-or-return semantics.
2. Add client in-flight protection and canonical reconciliation after uncertain network responses.
3. Standardise normalized country/state/city service-area validation across booking, offer visibility, offer creation and acceptance.
4. Separate ride, express, logistics, executive and business booking schemas; show only compatible vehicle classes and collect required service-specific fields.
5. Add accurate pickup/destination selection and passenger confirmation, including typed landmark fallback and safe pickup instructions.
6. Explain driver-proposed fares, explicit accept/decline, total payable, payment timing and cancellation/refund terms before payment.
7. Minimise passenger/driver personal contact disclosure and establish a clear contact policy.
**Exit evidence:** rapid taps, multiple tabs, timeout/retry and duplicate requests create exactly one booking; service-area and service-type tests pass; passenger can clearly confirm route, fare and vehicle.

### Phase 3 — Payments and financial integrity (P0)
**Goal:** no duplicate charges, no lost funds and no false payment state.

1. Create payment intents atomically with a stable idempotency key and one active attempt per booking/payer.
2. Add one canonical booking payment state and transactional webhook finalisation with durable webhook inbox/replay handling and affected-row checks.
3. Coordinate cancellation and payment finalisation under locks so cancelled bookings cannot be charged or marked paid without a defined resolution.
4. Implement an append-only financial ledger for customer receipts, driver payable, platform commission, refunds, fees and adjustments.
5. Implement provider-confirmed refunds, payout records, chargeback/dispute handling and reconciliation reports.
6. Add duplicate delivery, out-of-order webhook, timeout, refund race and cancellation race tests in Paystack test mode.
**Exit evidence:** complete ledger reconciliation; test-mode evidence; no duplicate intent/charge; provider-verified refund and payout states; finance operations documented. Keep live payments disabled until all evidence is accepted.

### Phase 4 — Safety, support and incident response (P0)
**Goal:** never promise emergency help that is not actually available.

1. Create separate safety exit for passenger and driver, distinct from ordinary cancellation.
2. Show accurate emergency guidance and local emergency number; make clear TIMOVO does not contact emergency services unless an actual integration exists.
3. Establish a real monitored support channel, staffed coverage hours, alert acknowledgement, escalation and case ownership before claiming a team has been notified.
4. Preserve incident evidence, messages, location snapshots and event history with strict access controls, retention rules and legal hold; prevent cascade deletion from silently erasing evidence.
5. Add append-only safety-report review history, mandatory resolution/dismissal reasons, role separation and appeal/review process.
6. Use truthful delivery states: recorded, queued, delivered, acknowledged, assigned. Do not equate a database insert with human notification.
7. Add push/SMS/email only after consent, privacy, delivery and recurring costs are understood. In-app notifications alone do not prove background alerts.
**Exit evidence:** staffed response rehearsal; safety exit and emergency wording reviewed; incident evidence retained and access audited; end-to-end alert acknowledgement test passes.

### Phase 5 — Security, privacy and administrator controls (P1)
1. Enable and verify leaked-password protection and review Auth confirmation, session, rate-limit and recovery settings.
2. Require MFA/step-up authentication for administrators and privileged actions.
3. Add append-only admin action audit records, mandatory reasons and dual approval for high-impact actions.
4. Remove unnecessary table grants (especially broad UPDATE/DELETE/TRUNCATE) using least privilege, after isolated regression testing.
5. Enforce server-side Storage size/type restrictions and validate file content, not only browser filename/MIME.
6. Review SECURITY DEFINER functions individually; preserve legitimate function access while verifying caller, role, search_path and row ownership.
7. Define data retention, user deletion, soft-delete, pseudonymisation and evidence legal-hold rules.
8. Pin tested frontend dependencies to exact versions and use reproducible dependency inventory.
**Exit evidence:** security advisor clean or accepted exceptions; MFA verified; grant matrix reviewed; file validation and admin audit tests pass.

### Phase 6 — Reliability, accessibility and communications (P1)
1. Fix manifest filename mismatch and explicitly register the service worker only after validating cache strategy.
2. Do not promise offline booking or trip actions until durable queue/replay and reconciliation are implemented.
3. Add consistent try/catch/finally and canonical refresh for all state-changing UI actions.
4. Add connection status, reconnect/resubscribe, stale location and Realtime recovery states.
5. Enforce server-side expiry for driver locations and strict trip-bound access to messages and locations.
6. Close chat/realtime channels and stop location sharing on trip end, signout and access loss.
7. Add keyboard focus, associated labels, screen-reader semantics and iOS VoiceOver/Android TalkBack support.
8. Perform real-device testing on iOS Safari and Android Chrome, including app backgrounding, low connectivity and interrupted requests.
**Exit evidence:** repeatable real-device test report; accessibility checklist; reconnect and stale-data tests pass; no false offline/background promises.

### Phase 7 — Controlled pilot and launch decision (P0 final gate)
1. Start only with a small, explicitly approved service area where driver coverage and support are genuinely available.
2. Use verified drivers and individually approved vehicles; run a limited operational rehearsal before passenger invitations.
3. Confirm support staffing, incident escalation, driver onboarding, cancellation policy, insurance/legal requirements and local operating obligations.
4. Monitor dispatch integrity, cancellation rates, safety cases, failed bookings, payment reconciliation and driver availability.
5. Expand cities only after each area's driver supply and support readiness are independently verified.
6. Keep payments disabled until Phase 3 has passed; do not use live customer funds for testing.
**Exit evidence:** signed release checklist, rollback plan, operational owners, pilot results and explicit launch approval.

## Recommended implementation order for the next coding cycle
1. Phase 0 migration provenance and restore readiness.
2. Phase 1 one-active-trip-per-driver invariant and availability guard.
3. Phase 1 vehicle approval and immutable booking vehicle binding.
4. Phase 2 idempotent booking creation and duplicate-offer prevention.
5. Phase 1 versioned driver standards/fitness gate and account restrictions.
6. Phase 4 safety exit and real support response.
7. Phase 3 payment integrity before any live payment.
8. Remaining privacy, accessibility, communications and pilot gates.

This order deliberately puts trip safety and reproducible recovery before visual refinements or feature expansion.

## Explicit launch decision
**NO-GO at present** for public ride dispatch, nationwide availability claims, staffed emergency-response claims, voice/video guarantees, or live payments. The current codebase has useful foundations, but the audited gaps must be closed and evidenced, not merely documented.

## User cost constraint
This plan prioritises code, SQL, documentation and isolated tests that can be prepared without adding paid services. Reliable backups, real SMS/push delivery, masked calling, video relay/TURN infrastructure, staffed support and production-grade monitoring may require resources later. No such paid commitment is authorised by this plan.

## Evidence boundary
This roadmap consolidates prior code/schema audits. It does not claim that any issue has been fixed, that backups/restores have succeeded, that a support team is staffed, or that a production launch is safe.
