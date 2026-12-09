# TIMOVO Application Failure, Incident Recovery and Data Continuity Assessment
**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Assessment type:** Read-only architecture, recovery and operational design  
**Changes:** This document only. No app code, database, account, payment, Storage, secret, infrastructure or deployment changes.

## 1. Purpose and governing rule

This assessment defines how TIMOVO should behave when a provider, device, network, application component or operational team fails. It focuses on protecting people, preserving booking and payment truth, preventing duplicate actions, and restoring service safely.

**Core rule: never convert uncertainty into a success message.** If TIMOVO cannot verify whether a booking, payment, cancellation, driver assignment, message or safety report was committed, it must show a truthful pending/unknown state, reconcile with the authoritative backend, and avoid blindly repeating a non-idempotent action.

A customer must never be told that a ride is booked, a driver is assigned, a payment is received, a refund is sent or help is on the way unless the corresponding authoritative record or verified operational action confirms it.

## 2. Current architecture and recovery constraints

The inspected system uses:
- Cloudflare Pages to serve a static web front-end.
- One primary `index.html` containing most interface logic.
- Supabase for Auth, Postgres, Storage, Edge Functions and Realtime.
- jsDelivr for the browser Supabase JavaScript SDK.
- OpenStreetMap iframe for map display.
- Paystack for the current server-side trip checkout and payment-verification path.
- Browser geolocation for driver location sharing.

Two active Supabase Edge Functions were inspected previously:
- `trip-payment-checkout` (JWT verification enabled).
- `paystack-webhook` (JWT verification disabled for provider delivery; handler validates signature and verifies the transaction with Paystack).

The service worker is not registered by the active page. Its precache manifest path is inconsistent with the actual manifest filename. The current app must therefore be treated as online-dependent; a reliable offline booking mode has not been demonstrated.

### Recovery constraints that remain unresolved

- Full database backup has not been completed.
- Authentication-user export has not been completed.
- Storage file-byte backup has not been completed.
- An isolated restore has not been demonstrated.
- No verified separate staging environment is established in the reviewed evidence.
- Existing live records must be preserved.
- There is no proven 24/7 safety or dispatch response team.
- Payment cancellation/refund handling has known gaps.
- Booking-specific vehicle binding and passenger vehicle confirmation are not yet implemented in the verified schema/flow.
- Automated service recovery, end-to-end synthetic monitoring and real-device failure tests have not been evidenced.

**Consequence:** This is a recovery design, not proof that recovery is currently possible. Until a restorable backup is proven, high-risk production changes and public launch remain blocked.

## 3. Severity levels and command ownership

| Level | Meaning | Example | Required response |
|---|---|---|---|
| SEV-0 | Immediate danger to a person | Serious crash, assault, credible threat | Prioritise emergency services and human safety; record facts only when safe |
| SEV-1 | Integrity or broad service failure | Wrong driver/vehicle assigned, payment state inconsistent, data exposure, many users unable to book | Stop affected workflow, preserve evidence, incident owner, executive escalation |
| SEV-2 | Major feature degraded | Realtime down, maps unavailable, checkout unavailable | Disable or label affected feature; manual fallback only if safe |
| SEV-3 | Limited inconvenience | Profile photo unavailable, noncritical display issue | Queue for repair; communicate if user-facing |
| SEV-4 | Cosmetic or low-impact defect | Spacing or icon issue | Normal backlog |

A real operating model needs named people and coverage, not only an admin screen:
- **Incident commander:** coordinates high-severity response and decisions.
- **Technical custodian:** assesses platform, database, access and recovery.
- **City operations lead:** confirms actual driver supply and local operating status.
- **Trust and safety case owner:** coordinates reports and welfare follow-up.
- **Payments owner:** reconciles provider records, attempts and refunds.
- **Customer support owner:** communicates verified facts and next steps.

One person may hold multiple roles during a small pilot, but a person must be explicitly on duty. TIMOVO must not advertise 24/7 monitoring or emergency dispatch until those capabilities are staffed and tested.

## 4. Failure-mode and recovery matrix

| Failure scenario | User-visible truth | Immediate containment | Recovery and verification | Launch severity |
|---|---|---|---|---|
| Cloudflare Pages/site unavailable | App cannot load; no booking confirmation | Publish/communicate outage through a separately verified channel if available | Restore last known-good static deployment; verify domain, login, booking read/write and rollback | SEV-1 |
| Supabase platform/database unavailable | Account or booking data cannot be confirmed | Disable booking/payment actions; do not create local fake records | Wait for provider recovery; check database health and consistency; reconcile uncertain operations | SEV-1 |
| Supabase Auth/email delivery fails | Sign-in or recovery may not complete | Do not bypass authentication or create duplicate accounts | Verify Auth status and email configuration; support account recovery without requesting passwords | SEV-2 |
| Realtime disconnected | Live status may be delayed | Display “updates delayed” and last refresh time | Reconnect with bounded backoff; allow manual refresh; reconcile current server state | SEV-2 |
| jsDelivr SDK fails | App cannot initialise its backend client | Show a clear load error; no writes | Retry CDN; later consider a locally bundled exact-version SDK with integrity/release tests | SEV-2 |
| OpenStreetMap embed unavailable | Map is unavailable or stale | Do not imply live map is current | Show last known coordinate/time if available; retain address/phone fallback | SEV-3 |
| GPS permission denied or device location stops | Driver position is not being updated | Mark location unavailable/stale; do not claim live tracking | Ask driver to restore permission/network; operations must decide whether the trip can safely proceed | SEV-1 for trips requiring tracking |
| Mobile network lost mid-booking | Booking result may be unknown | Show “checking booking status”; prevent duplicate submission | Re-query by stable client request ID/idempotency key; show authoritative booking only after confirmation | SEV-1 |
| Driver offer submission times out | Offer may or may not have been saved | Do not tell driver to submit repeatedly without checking | Query by stable offer/request identifier; reconcile before retry | SEV-2 |
| Passenger accepts driver offer but response is lost | Assignment may have committed | Do not accept a second driver or create another booking | Re-read booking and offer state; show assigned driver only if authoritative state confirms | SEV-1 |
| Wrong or changed vehicle details | Passenger may be exposed to an unrecognised vehicle | Do not start trip until exact vehicle is verified | Bind approved vehicle to booking; require passenger reconfirmation after substitution; log audit event | SEV-0/1 |
| Paystack checkout unavailable | Payment has not been confirmed | Keep booking/payment state separate; no “paid” message | Reuse/reconcile existing attempt; retry only with safe idempotency; use provider verification | SEV-1 for financial integrity |
| Paystack redirect/browser closes | Payment result is unknown | Do not infer failure or success from browser return | Webhook/provider verification and attempt reconciliation determine final state | SEV-1 |
| Duplicate webhook or delayed webhook | Payment event may be repeated or arrive late | Do not credit twice or overwrite a terminal state | Verify provider reference, amount and currency; use atomic conditional transition and uniqueness | SEV-1 |
| Cancellation after successful payment | Trip and money states may diverge | Freeze automatic assumptions; flag for payments owner | Reconcile payment and trip; execute approved refund workflow and notify user | SEV-1 |
| Refund provider/action unavailable | Refund is not yet confirmed | Mark refund pending, not refunded | Retry/reconcile using unique refund reference; record provider evidence and final status | SEV-1 |
| Safety report submission fails | Report may not have reached staff | Tell reporter submission is unconfirmed; provide appropriate emergency guidance | Reconcile report by request ID; offer direct contact route; staff must acknowledge cases | SEV-0/1 |
| Staff unavailable or no responder on duty | No human response can be guaranteed | Do not promise help or dispatch | State actual coverage; direct immediate danger to local emergency services; log follow-up for next staffed period | SEV-0 |
| Storage upload fails or is partial | Document/photo is not verified as received | Do not approve driver/vehicle from a failed upload | Check object and metadata consistency; safely retry or replace; quarantine incomplete objects | SEV-2 |
| Accidental data exposure or account compromise | Personal data may be at risk | Revoke affected access/session or disable affected route when authorised; preserve evidence | Assess scope, contain, investigate, notify under applicable law and restore safe access | SEV-1 |
| Bad deployment or frontend regression | New version may break key journeys | Stop further rollout; revert to last verified deployment if rollback is authorised | Smoke-test auth, booking, offer, assignment, chat, location, payment state and mobile layout | SEV-1/2 |

## 5. Critical transaction rules

### 5.1 Booking creation

Every booking submission should carry a stable client-generated request identifier. The backend should enforce uniqueness for that identifier per authenticated customer. A retry with the same identifier must return the original booking, not create a second one.

Recommended states:
- `draft`: entered locally, not submitted.
- `submitting`: request sent; result not yet known.
- `pending_confirmation`: backend result must be reconciled.
- `pending`: authoritative booking exists and awaits driver offer.
- `accepted`: a driver offer has been accepted and assignment is authoritative.
- `cancelled`, `completed`: terminal operational states subject to controlled rules.

Do not add these states blindly to the existing database. First map them to existing columns/statuses and design a backward-compatible migration after backup/restore.

### 5.2 Driver offer and assignment

- Offer creation must be idempotent and bound to the authenticated driver and booking.
- Acceptance must be atomic: only one eligible offer can win a pending booking.
- On timeout, re-read the booking before retrying.
- Assignment must include the exact approved vehicle, not merely the driver's latest registered vehicle.
- Passenger must see and acknowledge the exact vehicle before pickup; a substitution requires fresh confirmation.
- A driver must not start the trip if the assigned vehicle is unverified, changed without acknowledgement or does not match the passenger-visible details.

The current reviewed flow does not yet bind a specific vehicle to an offer/booking. This is a release blocker for a service that promises the passenger can verify the actual vehicle.

### 5.3 Payment and refund

Maintain distinct operational and financial states. A trip can be cancelled while money remains paid/refund-pending; these must never be collapsed into one status.

Minimum rules:
- A browser redirect is not proof of payment.
- Only a verified provider event/transaction can mark an attempt successful.
- A stable idempotency key and unique provider reference must prevent duplicate attempts.
- Concurrent checkout requests must not create multiple payable attempts for one booking.
- Cancellation after successful payment must invoke a defined payment-aware workflow.
- Refunds require their own states, provider reference, amount, evidence, reconciliation and customer communication.
- Never show “refunded” until provider evidence confirms the refund.

Current payment reviews identified unresolved cancellation/refund and checkout-idempotency issues. Do not enable public live payments until they are fixed and tested in isolation.

### 5.4 Safety reports and emergency calls

- A safety report must return a durable case/reference ID only after server confirmation.
- If submission times out, show that receipt is unconfirmed; reconcile before asking the user to resubmit.
- Staff acknowledgement and case ownership must be visible internally.
- Immediate danger requires guidance to contact local emergency services. The current emergency button opens the phone dialler; it does not contact an emergency service or dispatch TIMOVO responders.
- Never advertise emergency response, 24-hour monitoring or guaranteed human assistance until staffed, tested and operational.

## 6. Data protection and recovery strategy

### 6.1 Recovery objectives must be honest

Before launch, TIMOVO must approve two measurable targets:
- **Recovery Point Objective (RPO):** maximum acceptable amount of data loss, measured in time.
- **Recovery Time Objective (RTO):** maximum acceptable time to restore a service.

Do not publish an RPO/RTO until backup frequency, restore procedure, staff availability and a real restore exercise prove it. A backup file that has never been restored is not a proven recovery capability.

### 6.2 Backup scope

A complete recovery set must account for:
1. PostgreSQL schema, data, constraints, indexes, functions, triggers, policies, grants and migration history.
2. Authentication users and configuration using supported, secure export/restore procedures; never export plaintext passwords or expose tokens.
3. Storage object bytes plus bucket settings and object metadata.
4. Edge Function source and deployment/configuration inventory.
5. Required secrets/configuration names and a secure method to re-enter values (never put secret values in GitHub or ordinary backup documents).
6. Front-end source, exact deployed commit, branch and deployment metadata.
7. A restore checklist and evidence of a successful isolated restore.

The existing Dropbox backup folders are only prepared folders; they are empty in the last verified evidence. No full database, Auth or Storage backup or isolated restore has been proven. This remains the top recovery blocker.

### 6.3 Backup handling

- Encrypt sensitive exports before storage.
- Restrict access to named custodians; use least privilege and MFA where available.
- Keep at least one logically separate copy if a free and secure method is available.
- Record backup timestamp, source project, branch/commit, size, checksum, custodian and restore-test result.
- Never place service-role keys, Paystack secrets, access tokens, user passwords or private driver documents in a public repository.
- Do not delete or overwrite the last known-good backup until a newer backup has been restored successfully.

### 6.4 Restore sequence

A controlled restore should occur in an isolated project, not over the live project:
1. Provision an isolated restore target within an approved free allowance.
2. Restore schema and database data, then verify constraints, indexes, RLS, grants, functions, triggers and migration state.
3. Restore Auth configuration/users using supported methods and verify identity linkage without exposing credentials.
4. Restore Storage buckets, policies, metadata and file bytes; verify private access boundaries.
5. Reconfigure secrets securely and deploy reviewed Edge Function source.
6. Point a test front-end to the isolated target.
7. Run synthetic tests for passenger, driver, admin and anonymous roles; booking, offers, assignment, chat, location, payments, refunds, reports and account closure.
8. Reconcile row counts, key relationships, object counts and sampled checksums.
9. Record pass/fail evidence and obtain technical owner approval.
10. Keep production untouched until a separate approved cutover plan exists.

## 7. Recovery runbooks

### Runbook A — booking result unknown
1. Show “We are checking your booking. Do not submit again yet.”
2. Retain the request identifier on the device for safe reconciliation.
3. Query the authenticated user's booking by that identifier.
4. If found, show the authoritative current status.
5. If absent and the backend is healthy, retry with the same idempotency key.
6. If still uncertain, escalate to support; never create a second booking with a new key just to clear the screen.

### Runbook B — payment result unknown
1. Show “Payment status is being checked” and preserve the booking/payment reference.
2. Do not ask the customer to pay again immediately.
3. Query the existing payment attempt and reconcile the Paystack reference through the server.
4. Verify amount, currency, reference and provider status.
5. If success is confirmed, update once; if pending, continue reconciliation; if failed, show the verified failure.
6. If the provider and local record disagree, freeze automatic retry and assign to the payments owner.
7. For a cancelled paid trip, use the approved refund workflow; do not improvise a manual promise.

### Runbook C — location/realtime unavailable
1. Mark the last location with its timestamp and “may be out of date”.
2. Do not display a stale marker as live.
3. Try bounded reconnect; allow manual refresh.
4. If driver GPS remains unavailable, tell both parties and follow a documented safe-trip policy.
5. Do not mark trip completed or driver arrived based solely on stale coordinates.

### Runbook D — suspected account/data compromise
1. Record time, affected system, symptoms and reporter without copying unnecessary personal data.
2. Restrict affected access using an authorised administrator.
3. Preserve audit and provider evidence.
4. Identify affected users, records and exposure window.
5. Rotate affected credentials/secrets through the approved secure process.
6. Review legal notification obligations and communicate verified facts.
7. Restore only from a known-good point after scope and integrity are understood.

### Runbook E — bad application release
1. Stop further release activity.
2. Identify exact deployed commit and affected user journeys.
3. Roll back to a known-good deployment only under the release owner's authority.
4. Verify authentication, booking, driver offer, assignment, passenger vehicle identity, chat, location, payment state and mobile rendering.
5. Record incident cause, affected window, mitigation and follow-up tests.

## 8. Monitoring and operational checks

A minimum no-cost pilot dashboard/checklist should track:
- Site availability and last successful synthetic page load.
- Supabase Auth and database API availability.
- Booking submission success/failure/unknown counts.
- Driver offer and acceptance latency.
- Number of bookings stuck in pending states.
- Realtime connection errors and last refresh age.
- Location freshness and GPS permission errors.
- Payment attempts by state, provider verification mismatches and duplicate references.
- Refunds pending beyond the approved internal target.
- Safety reports awaiting acknowledgement and assigned owner.
- Storage upload failures and incomplete document reviews.
- Backup age, last successful restore test and custodian.

Monitoring must avoid collecting unnecessary location or personal information. Alerting is only useful if a named person receives it and has an agreed response process. Do not claim monitoring exists merely because a dashboard has been designed.

## 9. Safe degradation policy

When a dependency fails, TIMOVO should degrade by feature rather than pretend the whole service remains normal.

- **Maps fail:** show address and last coordinate/time; don't promise route navigation.
- **Realtime fails:** show delayed status and manual refresh; don't promise live updates.
- **AI fails or is unavailable:** use the manual booking flow; do not invent service coverage, fares, drivers or ETAs.
- **Payment fails:** disclose payment unavailable; don't claim paid or accept unverified screenshots.
- **Email fails:** provide a truthful recovery path; never weaken authentication.
- **Storage fails:** stop verification approval until required evidence is securely received.
- **Safety operations fail:** disclose actual human coverage and point users in immediate danger to local emergency services.
- **Supabase fails:** block critical writes and show an outage state. Do not run an independent shadow booking database in the browser.

## 10. Prioritised recovery gates

### Gate 0 — evidence and backups
- Complete database, Auth and Storage backups.
- Verify checksums and access restrictions.
- Restore to an isolated target and prove relationships and policies.
- Record a real RPO/RTO based on evidence.

### Gate 1 — integrity and transaction safety
- Booking creation idempotency.
- Atomic driver-offer acceptance and duplicate prevention.
- Booking-bound approved vehicle assignment and passenger confirmation.
- Payment idempotency, webhook replay protection and reconciliation.
- Payment-aware cancellation and refund lifecycle.

### Gate 2 — safe degraded operation
- Clear online/offline/backend status.
- Unknown-result handling for every critical write.
- Realtime stale-state indicators and safe refresh.
- GPS freshness and permission handling.
- Service-worker correction or explicit online-only positioning.

### Gate 3 — human operations
- Named on-duty owner for each pilot city and each incident class.
- Safety report acknowledgement and escalation process.
- Payments reconciliation owner.
- Support contact and realistic hours.
- No unsupported 24/7 or nationwide availability promises.

### Gate 4 — isolated testing and controlled pilot
- Synthetic role and abuse tests.
- Provider outage and weak-network drills.
- iPhone and Android real-device tests.
- Restore and rollback rehearsal.
- City-specific service supply and staffing proof.
- Explicit owner approval before any public launch.

## 11. Decisions still required

These product/operations decisions cannot be inferred safely:
1. Which services are allowed to continue when GPS is unavailable, and which must stop?
2. What is the staffed support schedule for the first pilot city?
3. What RPO and RTO are acceptable after a successful restore exercise?
4. Which payment methods are required at pilot launch, and is online payment mandatory or optional?
5. How long should trip messages, precise location history, safety evidence and payment records be retained, subject to applicable law?
6. Who is authorised to approve a vehicle substitution, refund, safety restriction and production rollback?

Do not turn these open decisions into assumptions in code.

## 12. Scope and verification statement

This report is a design and evidence synthesis. It does not prove the runbooks have been executed.

No live customer data was exported or changed. No booking, driver offer, cancellation, payment, refund, webhook, safety report, location update, Storage upload, Auth setting, database schema, Edge Function, secret, hosting configuration, billing setting or deployment was changed. No outage simulation, penetration test, restore, load test or device test was performed.

**Current status:** recovery readiness is not proven. Backup/Auth/Storage export and isolated restore remain incomplete; payment/refund, exact vehicle assignment and staffed safety operations remain release blockers. Continue development on the feature branch only and preserve all existing accounts and records.
