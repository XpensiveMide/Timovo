# TIMOVO Master Build and Test Register

This is the source-of-truth checklist for the TIMOVO product. Every item must remain tracked until it is implemented, tested, and verified. A screen or database object alone does not count as complete.

## Release rules

- Preserve existing users, profiles, driver records, vehicles, bookings, messages, verification records, ratings, and payment history.
- Build on feature branches and isolated test environments first.
- Never apply a production database migration, merge to main, enable live payments, or launch without explicit owner approval.
- Never weaken an authorization, privacy, fraud, fare-floor, or safety test simply to obtain a green build.
- Test passenger-only, driver-only, dual passenger/driver, pending driver, approved driver, and admin accounts separately.
- Record test evidence and unresolved defects. Do not mark untested behaviour complete.

## Product identity and principles

- [ ] TIMOVO identity, design system, accessible mobile-first interface, and “Every Move, Elevated.”
- [ ] Nigeria-first operation: local landmarks, clear address guidance, cash-aware flows, weak-network resilience, and transparent service-area availability.
- [ ] Distinct product strategy: learn from competitors without copying their workflows or branding.
- [ ] Fairness and accountability for both passengers and drivers.
- [ ] One customer account with separate passenger and driver workspaces; admin remains isolated.

## Accounts, profiles, access, and onboarding

- [ ] Sign-up, login, logout, email verification, password reset, session restoration.
- [ ] Profile name, phone, avatar upload, persistence after refresh/re-login, and safe fallback.
- [ ] Passenger workspace available to every eligible non-admin account, including accounts with driver records.
- [ ] Driver application, document upload, review, approval, rejection, expiry, and resubmission.
- [ ] Workspace switching, default workspace, persisted selection, and race-safe data loading.
- [ ] Admin access isolation, MFA enforcement, role/permission boundaries.
- [ ] Account deletion/export and privacy/consent flows where legally required.

## Passenger journeys

- [ ] Local ride booking and service/vehicle selection.
- [ ] Driver-first single final fare quote; passenger accepts or declines only; no counteroffers.
- [ ] Fair-fare guidance with minimum sample thresholds and privacy protection.
- [ ] Pickup and destination landmarks, map pin correction, and address confirmation.
- [ ] Immediate and scheduled bookings, dispatch window, edits, cancellations, and clear rules.
- [ ] Offer comparison with verified driver and vehicle information.
- [ ] Assigned driver name, contact method, vehicle make/model/type/color/plate, and verification indicators.
- [ ] Pickup PIN/code, trip status, trip completion, receipts, ratings, and issue reporting.
- [ ] Booking history, cancellations, refunds, and support case status.

## Driver journeys and operations

- [ ] Driver profile, vehicle registration, licence, required documents, verification, and expiry handling.
- [ ] Availability, service city/area, GPS freshness, online/offline state, and active-trip locking.
- [ ] Driver receives relevant offers and can quote a fare with a private minimum.
- [ ] Passenger can accept or decline a driver's final quote; acceptance assigns the original quoted fare server-side.
- [ ] Offer expiry, duplicate submission protection, concurrency/locking, and stale-state recovery.
- [ ] Arrived, pickup confirmation, in-progress, completed, cancellation, and dispute states.
- [ ] Earnings ledger, commissions/fees, payout eligibility, payout history, and reconciliation.
- [ ] Driver reliability, punctuality, cancellations, service quality, and fair incentives.

## Safety, trust, and conduct

- [ ] Identity and document verification; clear distinction between verified person and verified vehicle.
- [ ] Pickup PIN and vehicle/driver identity matching instructions.
- [ ] Live trip location, safe trip sharing, token expiry/revocation, and privacy limits.
- [ ] Emergency contacts, SOS workflow, incident reporting, escalation, and human support.
- [ ] Clear Nigeria emergency guidance; do not imply TIMOVO dispatches emergency services unless actually integrated and tested.
- [ ] Two-sided ratings and conduct standards, anti-harassment, respectful communication, and appeal process.
- [ ] Women-focused safety controls designed and reviewed without making unsupported safety guarantees.
- [ ] Location minimisation, access control, retention, abuse monitoring, and audit trail.

## Communication and notifications

- [ ] In-app passenger/driver text chat with participant-only access.
- [ ] Voice notes, file/type/size limits, safe playback, and retention.
- [ ] Voice calling and video calling, consent, privacy, and fallback.
- [ ] In-app notifications, realtime updates, polling fallback, unread state, and delivery diagnostics.
- [ ] Browser/mobile push notifications and permission handling; disclose limits when app is closed.
- [ ] No private phone/location exposure through public APIs or logs.

## Mobility and delivery services

- [ ] Motorcycle rides and bike delivery.
- [ ] Parcel/courier booking, recipient details, proof of pickup/delivery, and prohibited-item policy.
- [ ] Business transport and scheduled multi-trip workflows.
- [ ] Intercity rides with origin/destination city/state, fare logic, and driver eligibility.
- [ ] Freight/logistics and truck services with vehicle/cargo suitability and delivery tracking.
- [ ] Service-city coverage is explicit; an enabled city must not be presented as having available drivers without live supply.

## Payments, refunds, and finance

- [ ] Cash flow and payment-method clarity.
- [ ] Paystack test-mode end-to-end checkout and webhook signature validation.
- [ ] Server-derived amount, idempotency, payment verification, webhook replay protection.
- [ ] Payment state reconciliation, failed/abandoned checkout, duplicate payment prevention.
- [ ] Refund request, approval, provider refund, partial refund, and reconciliation.
- [ ] Driver earnings and payouts tested separately from passenger payments.
- [ ] Live payment keys and live transactions remain disabled until owner approval and full test evidence.

## AI, intelligence, and differentiation

- [ ] AI-assisted booking with user confirmation before committing.
- [ ] Route/demand intelligence and transparent driver opportunity insights.
- [ ] Fare guidance that avoids collusion, price manipulation, and disclosure of private driver floors.
- [ ] Fraud/abuse signals with human review and appeal; no opaque automatic punishment.
- [ ] Nigeria-specific reliability features for weak network, landmarks, cash, and service availability.
- [ ] Business accounts, multiple authorised riders, receipts, and expense controls.

## Admin, support, and compliance

- [ ] Admin dashboard, MFA, least privilege, and audit logs.
- [ ] Driver/document/listing verification queues and moderation.
- [ ] Complaints, incident handling, refunds, disputes, and escalation SLAs.
- [ ] Service-area configuration and accurate availability reporting.
- [ ] Terms, privacy notice, consent, data retention, and regulatory review before launch.
- [ ] Backups and tested restore procedure, including Storage objects and policies.

## Engineering, quality, and operations

- [ ] Responsive iPhone-first UI and Android/desktop checks.
- [ ] Accessibility, loading/empty/error states, input validation, and offline/retry states.
- [ ] Database migrations replay from a verified schema-only baseline in disposable Supabase.
- [ ] RLS, grants, RPC authorization, MFA/admin boundaries, and private Storage tests.
- [ ] Unit, integration, end-to-end, concurrency, abuse, and regression tests.
- [ ] No secrets in client code, logs, commits, or public artifacts.
- [ ] Observability: actionable logs, error reporting, uptime, and operational alerts.
- [ ] Deployment preview smoke tests; rollback procedure; production release approval.

## Test account matrix

- [ ] Passenger-only account.
- [ ] Driver applicant (pending).
- [ ] Approved driver with approved vehicle and current documents.
- [ ] Driver with expired/rejected document.
- [ ] Dual passenger/driver account.
- [ ] Admin account with MFA.
- [ ] Unauthenticated/anonymous visitor.
- [ ] Two passengers competing for the same offer/booking.
- [ ] Two drivers competing for a booking.
- [ ] Weak-network, stale GPS, denied location, and interrupted session cases.

## Current verified checkpoint (16 December 2026)

- Dual-workspace feature branch: `feature/dual-workspace-account-foundation`.
- Draft PR: https://github.com/XpensiveMide/Timovo/pull/29.
- Schema-only live export and Storage settings capture succeeded in the disposable replay workflow.
- Dual-workspace migration replay succeeded in the disposable database.
- Dual-workspace passenger/driver boundary checks passed.
- Driver location privacy and RPC permission checks passed.
- Private fare-terms ACL test exposed a difference in disposable test database grants; live read-only inspection confirms the intended live ACL is RLS enabled, authenticated SELECT only, no anon access, and no authenticated write access.
- A workflow-only disposable ACL normalisation step has been added to reproduce that verified live ACL before testing. It does not modify production.
- Fare negotiation state-transition, local Auth/TOTP, and private Storage tests have not yet passed; they must run after the ACL check is green.
- Profile-photo persistence after a real iPhone refresh still requires user-device verification.
- Do not treat this register as evidence that unchecked features are implemented.

## Superseding checkpoint (17 December 2026)

- Current pricing policy is strict driver-set pricing, not fare negotiation: one final driver quote; passenger accepts or declines only. The 16 December fare-negotiation checklist and replay notes below are historical and are superseded by migrations `20261216042651`, `20261216043026`, `20261216043206`, and `20261216043506`.
- Updated checklist items above to match the current product rules. Legacy negotiation columns/RPCs remain for compatibility but are forced inert and revoked for authenticated clients.
- The strict-fare schema replay assertions now verify the final quote, passenger acceptance/decline, and disabled legacy RPC permissions.
- Inline JavaScript syntax checks passed on the latest relevant page commits. This does not prove end-to-end functionality.
- A previous disposable replay reached the local Auth/Storage integration step, then failed because the synthetic legacy-offer test fired unrelated driver-eligibility triggers. The test has been changed to disable only those two validation triggers while keeping the strict-fare trigger enabled. This is a test-fixture correction, not a relaxation of production authorization.
- Added a disposable profile-photo integration test: verify the public 5 MB profile-photo bucket, owner-folder upload restriction, public image retrieval, and persistence of `profiles.avatar_url` after a fresh profile read. The test also checks that another user cannot upload into the driver's folder.
- Read-only inspection of live TIMOVO confirmed the `profile-photos` bucket is public with a 5 MB limit and JPEG/PNG/WebP types; authenticated uploads are restricted to the caller's own folder. The live `profiles` table has owner-only update RLS, and the Auth signup trigger creates each profile row.
- Latest feature-branch test commit: `1a565c7a349bf50f2e06fba303fcd7cd34e57754`. Latest schema replay: `49968392110`, queued at the time of this update. Do not mark the new strict-fare/Auth/profile-photo checks passed until the latest replay completes.
- Profile photo persistence still requires a real iPhone refresh/re-login check after CI passes.
- No production migration, production deployment, PR merge, live payment activation, or launch has occurred.

## Latest replay result (16 December 2026)

- Workflow run `49897145470` completed with **failure** at “Verify fare negotiation state transitions and privacy invariants”.
- Passed: live schema-only export, Storage settings/policy capture, disposable Supabase startup, schema restore, migration replay, expected feature objects, dual-workspace passenger/driver boundaries, driver-location privacy/RPC permissions, and private fare-terms ACL/permissions.
- Skipped: local Auth/TOTP MFA and private Storage runtime tests, because the preceding fare-state assertion failed.
- Read-only comparison of live RPC definitions shows the live `customer_accept_driver_offer` currently uses the original `offered_fare` only and does not complete a `driver_countered` offer using `driver_counter_fare`. The feature migration's replacement acceptance function also currently lacks that negotiated-fare branch. This is a real incomplete workflow, not merely a test regex issue.
- The passenger counteroffer function in the feature migration also needs to remain compatible with dual-role accounts; the live version checks `profiles.role='customer'`, which would block a dual-role account if not replaced by the migration.
- Next required fix: implement and test the full acceptance state transition (original offer OR mutually accepted driver counteroffer), retain ownership/admin checks, ensure only the driver reads their private minimum, and confirm fare-floor enforcement. Then rerun schema replay and proceed to Auth/TOTP and private Storage tests.
- Production database, live deployment, and PR merge remain untouched. Do not mark fare negotiation or release readiness complete.

- Follow-up development fix committed as `d577c5fad50f9b8d2a8207c7967137f17d7eb4d9`: passenger acceptance now selects the original driver fare when negotiation status is `none`, or the mutually offered `driver_counter_fare` when status is `driver_countered`; other negotiation states are rejected. The accepted revised counter is marked `accepted`. This is a feature-branch change only and is awaiting replay verification.
- New schema replay run: `49897862983` (queued at the time of this update). Do not claim the fix passed until this run completes.


## Latest replay result (16 December 2026, run 49900257609)

- Passed: schema-only live export, Storage configuration/policy capture, disposable Supabase startup, schema restore, feature migration replay, expected feature objects, dual-workspace boundaries, driver-location privacy/RPC permissions, private fare-terms permissions, and fare-negotiation state-transition/privacy assertions.
- Local Auth created synthetic users; password sign-in succeeded; profile owner read/update and cross-user denial passed; driver application ownership and cross-user denial passed.
- Failed at vehicle registration before PostgREST: a direct SQL INSERT under `authenticated` role returned RLS violation. The diagnostic confirmed `auth.uid()` matched the synthetic driver, the driver's own row was visible, and the user was not an admin. This means the three apparent policy predicates pass independently but the actual row check still fails.
- TOTP/MFA and private Storage runtime tests were not reached. Do not mark Auth/TOTP or Storage complete.
- Follow-up diagnostic commit `2567c111ed62c449e983842e176ebde247b86545` adds exact policy-expression, local policy catalog, RLS flag, and trigger diagnostics before the disposable vehicle insert. Replay run `49901016774` is queued.
- No production schema, existing accounts, live Storage objects, deployment, payment keys, or PR merge were changed.


## Strict fare permission correction (17 December 2026)

- Diagnostic replay run `49968875476` completed and confirmed the precise regression: the dual-workspace migration `20261216190000_dual_workspace_passenger_capabilities.sql` re-granted authenticated EXECUTE on all four legacy counter-offer RPCs after the strict-fare migration had revoked them.
- The diagnostic output showed all four legacy functions directly granted to `authenticated`; `anon` had no execute grant. This was a real migration-order/security regression, not a CI false positive.
- Added feature migration `20261217010000_revoke_legacy_counteroffer_rpc_grants.sql`, commit `e1e4fcfbd0f57db150d74eeef1cf9c0487143ba3`. It revokes all privileges from PUBLIC, anon, authenticated and service_role on the four obsolete negotiation RPCs. Driver final-fare submission and passenger accept/decline RPC permissions are not changed by this corrective migration.
- New disposable schema replay: `49969314136`, running at the time of this register update. It has completed schema export, Storage configuration capture, disposable Supabase startup, schema restore and feature-migration replay; it has not yet completed the strict fare ACL assertion or Auth/Storage integration tests. Do not mark these checks passed until the run concludes successfully.
- The inline JavaScript syntax workflow remains green on the preceding feature-branch revision; the new SQL migration is being validated by the schema replay.
- The profile-photo runtime test is present in `scripts/test_local_supabase_auth_storage.py`: it exercises own-folder upload, blocks another user's upload, checks public image retrieval, persists `profiles.avatar_url`, and reads the profile again to simulate refresh. It has not yet been confirmed passing.
- Driver-set fare rule remains: one final driver quote; passenger accepts or declines. No counter-offers.
- No production migration, deployment, PR merge, live payment activation, or launch has occurred. PR #29 remains open and draft.


## Migration-order correction (17 December 2026)

- Disposable replay run `49970832636` completed with failure at the strict-fare function-definition assertion. The root cause was confirmed in `20261216190000_dual_workspace_passenger_capabilities.sql`: it redefined both driver fare submission and passenger offer acceptance using the retired counteroffer implementation after the strict-fare migrations.
- Added `20261217020000_reapply_strict_driver_set_fares_after_workspace_migration.sql` after the workspace migration. It restores the final driver-set fare RPC, requires the legacy minimum-fare argument to equal the offered fare, writes no private minimum terms, and revokes all four legacy counteroffer RPCs again.
- The same corrective migration replaces passenger acceptance: only offers with `negotiation_status='none'` and `negotiation_enabled=false` can be accepted; the original driver quote is assigned server-side. Legacy driver counteroffer fields are not read.
- The replay workflow now applies the corrective migration after the workspace migration and asserts that passenger acceptance contains no driver-counterfare path.
- Latest correction commits: `42af7e21a8e742ebe4b0b81e1d8e46e002e3ec84` and workflow assertion `8f00f4886e307635323daeb7ec309ee62315984b`. The latest disposable replay and inline syntax workflow are pending/in progress. Do not mark strict fare tests, Auth/TOTP, Storage, or release readiness complete until the newest replay finishes.
- Production database and Cloudflare deployment remain unchanged.
