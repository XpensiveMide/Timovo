**Migration reconciliation:** [31 December 2026 read-only inventory](./MIGRATION_RECONCILIATION_20261231.md). This is an audit record, not approval to replay or apply migrations to production.

> **Canonical specification:** [TIMOVO Master Product Blueprint](./TIMOVO_MASTER_PRODUCT_BLUEPRINT.md). This tracker is the delivery checklist; the blueprint defines the full product contract. Build every domain without treating documentation or navigation as feature completion.

# TIMOVO Product Build Tracker

This is the working completion checklist for the unified TIMOVO platform. It supplements the product blueprint and completion standard. It is deliberately explicit so that features are not forgotten or advertised as complete before they work.

**Current development lane:** `product/complete-workspace-structure`  
**Production:** `https://timovo.pages.dev/` on Cloudflare Pages  
**Safety rule:** no production deploy, merge, destructive migration, live dispatch, live payment or payout activation from this branch without the required review and approval.

## Status meanings

- **Existing — verify:** code or backend foundations already exist; must be tested end to end on real supported devices.
- **Specified — build:** included in the product design but not yet proven complete in the app.
- **Gated:** must remain disabled or clearly marked unavailable until legal, operational, provider or security prerequisites are met.
- **Complete:** only use after implementation, automated checks and the required manual journey have passed.

No feature is considered complete because a button, database column, mock-up or documentation entry exists.

## 1. Public website and acquisition

- [ ] Public landing page and service explanations.
- [ ] Book-a-ride path with honest service-area availability.
- [ ] Driver recruitment, requirements and application entry.
- [ ] Driver application intent survives account creation and opens the correct application.
- [ ] Coverage map/list distinguishes active, onboarding and coming-soon areas.
- [ ] Safety centre, help/contact, terms, privacy and accessibility information.
- [ ] Public pages responsive on iPhone Safari and Android Chrome.
- [ ] Every CTA has a working action, visible progress and useful error recovery.

## 2. Identity, authentication and account

- [ ] Signup, email verification, sign-in, sign-out, password reset and expired-session recovery.
- [ ] One Supabase client and one canonical auth-state listener.
- [ ] Local sign-out clears the current device's account state without deleting unrelated storage or signing out other devices.
- [ ] No stale dashboard reappears after logout or account switching.
- [ ] Existing accounts retain their profiles, roles, bookings, messages and verification.
- [ ] Role grants and role switching are server-authorised.
- [ ] Profile update persists after a fresh read and page refresh, including avatar upload.
- [ ] Phone/email verification and account recovery are understandable.
- [ ] Session lifecycle verified in Safari, Android Chrome and Capacitor WebView.

## 3. Passenger workspace

- [ ] Home, service selector and real service-area availability.
- [ ] Pickup and destination search, map pin, landmarks, saved places and pickup notes.
- [ ] Location permission denied, inaccurate GPS and poor-network recovery.
- [ ] Ride now and scheduled booking where supported.
- [ ] Driver offers and transparent driver-set fare comparison.
- [ ] Fare breakdown, vehicle/service details, cancellation terms and payment status before confirmation.
- [ ] Booking request, matching, accepted, arriving, arrived, pickup verification, in-trip and completion states.
- [ ] Driver photo, make/model, colour, plate and rating from verified current records.
- [ ] Trip history, receipts, ratings, cancellation, refund/dispute and rebooking.
- [ ] Notifications, trip chat, safety, support and account settings.
- [ ] No fake driver, ETA, route, availability or completed booking is ever displayed.

## 4. Driver workspace and recruitment

- [ ] Recruitment information and vehicle/service eligibility.
- [ ] One-account driver application entry and resumable application.
- [ ] Identity, contact, operating area, service type, licence and vehicle information.
- [ ] Private document upload, access control, file validation and upload recovery.
- [ ] Application status: draft, submitted, under review, needs information, approved, rejected, appealed, expired or suspended.
- [ ] Reviewer decision, reason, timestamp and audit record.
- [ ] Resubmission and appeal path where permitted.
- [ ] No-vehicle pathway only where a real approved vehicle-arrangement process exists.
- [ ] Driver home: service-area eligibility, verification, availability and today's activity.
- [ ] Server-confirmed online/offline state; stale connection cannot falsely show online.
- [ ] Request inbox, request details, route, fare, accept/decline and duplicate-accept protection.
- [ ] Arrived, pickup PIN, active trip, complete, cancellation and no-show states.
- [ ] Trip history, transparent earnings ledger, fees, adjustments and payout status.
- [ ] Ratings, quality, safety, passenger conduct reports and driver appeals.
- [ ] Driver preferences, vehicles, documents, notifications and support.

## 5. Pricing, dispatch and maps

- [ ] Preserve TIMOVO's driver-set fare model; do not add passenger bidding/counteroffers.
- [ ] Fare offer includes currency, expiry, included items and disclosed extras.
- [ ] Accepted fare and policy snapshots cannot be retroactively changed.
- [ ] Dispatch only uses approved, eligible, available drivers.
- [ ] Atomic assignment prevents two drivers accepting the same request.
- [ ] Matching expiry, no-driver, driver decline, passenger cancellation and driver cancellation have separate states.
- [ ] Pickup/drop-off pins, route and live location are genuine backend data.
- [ ] Stale location is clearly labelled; no decorative moving markers.
- [ ] Demand maps and driver insights use actual aggregated activity, not fabricated demand.
- [ ] City/service-area controls determine what can actually be booked.

## 6. Safety, trust and identity

- [ ] Identity and contact checks appropriate to service and local law.
- [ ] Driver licence, vehicle registration, roadworthiness and insurance checks where applicable.
- [ ] Pickup PIN/OTP and driver/vehicle confirmation.
- [ ] Trusted contacts and trip sharing.
- [ ] Emergency assistance routes to a real, maintained contact or service.
- [ ] Incident reporting, lost property, block/report and unsafe-conduct escalation.
- [ ] Passenger and driver ratings, moderation, appeals and audit.
- [ ] Restricted access to sensitive incident and identity documents.
- [ ] Do not claim insurance, regulatory approval, vetting or 24/7 response without evidence.

## 7. Messaging, notifications and support

- [ ] Trip-linked passenger/driver messaging with real sent/delivered/read states.
- [ ] Phone privacy/masking where supported.
- [ ] Voice notes, voice calls or video calls only after real provider, permission and privacy integration.
- [ ] Push, email and SMS delivery states and user preferences.
- [ ] Support cases have ID, owner, priority, status, event history and escalation.
- [ ] Human support availability and response commitments match actual staffing.
- [ ] Support case updates and attachments are permission-protected.

## 8. Payments, refunds and driver payouts

- [ ] Payment methods and provider onboarding complete.
- [ ] Test and live credentials fully separated.
- [ ] Payment intent, provider confirmation, charge, refund and payout are separate states.
- [ ] Signed webhooks, idempotency, replay protection and provider reconciliation.
- [ ] No browser redirect alone can mark a payment successful.
- [ ] Refund review and execution are separately authorised and audited.
- [ ] Driver ledger, fees, adjustments, payout account verification and payout reconciliation.
- [ ] Receipts and transparent fee disclosures.
- [ ] Live payments/payouts remain gated until provider activation, legal/operational readiness and end-to-end tests pass.

## 9. Service catalogue and future modules

- [ ] Ride / car services.
- [ ] Motorcycle ride and courier, only where permitted and operationally supported.
- [ ] Parcel delivery with parcel rules, recipient OTP and proof of handover.
- [ ] Van, bus, truck and logistics services where vehicle supply and operating rules exist.
- [ ] Executive and business transport.
- [ ] Intercity journeys, scheduling, luggage/capacity and pickup points.
- [ ] Each service is feature-flagged by approved area; unavailable services are not bookable.
- [ ] Prohibited goods and parcel safety policy.

## 10. Operations and administration

- [ ] Admin MFA and role/permission checks.
- [ ] Control tower and operational health.
- [ ] Live trip board and dispatch exceptions.
- [ ] Driver application and verification review.
- [ ] Passenger account support and moderation.
- [ ] Service-area setup, evidence, owner, hours, permitted services and approval.
- [ ] Safety incident queue and restricted audit.
- [ ] Support queue, ownership, priority and escalation.
- [ ] Payment/refund review and reconciliation.
- [ ] Reports, announcements, content and notification controls.
- [ ] Admin audit log, access reviews, feature flags and rollback.
- [ ] Sensitive actions require confirmation, reason and audit event.

## 11. Nigeria-first readiness and global expansion

- [ ] Nigeria phone and Naira formatting, local landmarks and connectivity resilience.
- [ ] City-by-city operational owner, driver supply, support routing and approved services.
- [ ] Existing city directory is not mistaken for an active operating area.
- [ ] Recruitment may be open in inactive areas with honest messaging; ride dispatch remains gated.
- [ ] Multi-currency, multi-country and time-zone-safe data model.
- [ ] Local regulatory, insurance, tax, privacy and transport requirements reviewed before each market opens.
- [ ] Global expansion is enabled market by market, not merely by changing a country dropdown.

## 12. Reliability, accessibility, analytics and release

- [ ] Loading, empty, error, offline, denied, pending, success and retry states on every screen.
- [ ] 44px minimum touch targets, keyboard/focus support, contrast, text scaling and reduced motion.
- [ ] Responsive layouts for small iPhones, large phones, tablets and desktop.
- [ ] Idempotent requests, rate limits, secure uploads, RLS and least privilege.
- [ ] Analytics distinguish live, delayed, estimated, test and unavailable data.
- [ ] Automated unit, integration, security and end-to-end regression tests.
- [ ] Manual passenger and driver journeys on iPhone Safari, Android Chrome and Android WebView.
- [ ] Preview review before merge; production rollback plan and backup before schema changes.
- [ ] Android signed release and Play Store review only after release checks.
- [ ] iOS signing/App Store release after Apple Developer membership and device validation are available.
- [ ] Public launch only after real driver supply, approved areas, support and safety operations are ready.

## Immediate implementation sequence

1. Auth/session/logout and profile persistence; reproduce and fix the reported dead-tap behaviour.
2. Public driver registration and passenger entry; verify all CTA paths.
3. Shared navigation and responsive workspace shell.
4. Passenger booking and trip lifecycle.
5. Driver application, verification, activation and trip lifecycle.
6. Safety, messaging and support end to end.
7. Admin operations and service-area approvals.
8. Test-mode money flows, reconciliation and ledger.
9. Delivery/intercity modules and market feature flags.
10. Device testing, release packaging and staged public rollout.

## Current branch delivery notes

- Product blueprint and completion standard are written.
- Responsive role-aware passenger/driver navigation is implemented.
- Desktop admin sidebar is implemented; mobile admin remains compact.
- Existing auth, profile, driver review, support security, AI booking context and session checks passed on the prior tested branch revision.
- Refund-recovery workflow dependency resolution was corrected with the repository Deno configuration; the latest pull-request run completed successfully. Real provider and end-to-end payment testing remain outstanding.
- Full screen-by-screen redesign and hands-on iPhone/Android interaction testing are still outstanding.


## Latest implementation notes — 27 December 2026
- Driver-application handoff now retains the user's session intent until the dedicated application panel is actually present; a temporary missing panel no longer silently consumes the intent. Preview verification remains outstanding.
- Corrected account-section navigation so tapping an already-open destination keeps it open instead of hiding it; navigation now behaves as an idempotent "open destination" action. Preview verification remains outstanding.
- Sign-out button now uses delegated capture-phase handling so the action remains bound across mobile taps and account-workspace re-renders. Device verification remains outstanding.
- Fixed the signed-in passenger driver-recruitment path: it now reveals the dedicated driver application entry panel before loading the application, rather than revealing the full driver dashboard while the application form itself remains hidden.
- Driver application submission, admin review, role transition, and post-review driver workspace still require end-to-end preview testing.
- No production deployment, production database mutation, or live payment activation was performed.

## Permanent product-structure lock and source audit — 27 December 2026

This tracker and the master blueprint are the single product contract for TIMOVO. Do not create a competing architecture or restart the product. New implementation work must map to the existing public, passenger, driver, operations, and shared-platform domains above. Preserve existing accounts, records, and integrations; extend them safely.

Source audit on `product/complete-workspace-structure`:
- `index.html` contains 18,281 lines and 553 unique element IDs at this revision.
- All 28 statically configured passenger, driver, and admin navigation target references resolve to existing element IDs.
- The current role navigation exposes passenger Home/Trips/Activity/Safety/Account plus secondary support, benefits, preferences and privacy destinations; driver Home/Requests/Earnings/Safety/Account plus application, vehicles/documents, trip history, support, notifications and privacy; admin Overview/Trips/Drivers/Safety/Support plus refunds, service areas, launch readiness, driver protection, disputes and security.
- This is a static source audit only. It does not prove every panel is visible in every role, that backend actions succeed, or that mobile/device journeys pass.
- No GitHub Actions push workflow run was returned for head commit `e190ca56089c7b770484a63c40c999438aa44543`. Do not report the latest navigation/auth changes as CI-verified.
- Full end-to-end passenger and driver workflows, admin permission checks, responsive/device testing, payment reconciliation and operational launch gates remain open until evidence is recorded here.

Implementation rule: finish each existing domain against its acceptance criteria, record the exact tests and evidence, and keep unavailable or unapproved services visibly gated. A directory entry, mock panel, or documented feature is not a completed working feature.

## Admin navigation implementation — 27 December 2026
- Expanded the admin workspace More menu to expose driver applications, driver documents, vehicle verification, safety reports, refunds, service areas, area compliance, FairFare/fuel, launch readiness, driver protection, payment disputes, and access/security.
- Rechecked all 12 configured admin destinations against the current HTML element IDs; no missing target IDs were found.
- This verifies navigation target wiring in source only. It does not verify panel permissions, data loading, or admin workflows in a browser/device.
- Commit: `a42701f8dcddfc8b09d387e8f70c941a03e3af36`.

## Workspace navigation accessibility refinement — 27 December 2026
- The More trigger now declares the ID of its controlled menu.
- Secondary navigation selections now receive the same `aria-current="page"` state as primary destinations.
- Escape closes the open More menu and returns keyboard focus to its trigger.
- Source recheck: menuHasStableId=true; triggerControlsMenu=true; secondaryButtonsTrackCurrent=true; escapeRestoresFocus=true.
- This remains source-level validation; screen-reader and physical-device verification are still required.
- Commit: `fce7e3079a23e2f328f4b28d5d4fe50eaa140e5e`.

## Sign-out refresh race guard — 27 December 2026
- Added a single-flight guard so repeated sign-out taps cannot start concurrent logout operations.
- The Supabase `SIGNED_OUT` listener now skips its deferred account refresh while the logout operation is active; `logout()` performs the authoritative refresh once after the sign-out result.
- Source checks confirmed the guard, listener race check, and finally-block reset are present.
- This is source-level validation only. Real Supabase sign-out, browser session persistence, and iPhone/Android tap behaviour still require preview/device testing.
- Commit: `90d7d45f6cc0fe52de062c5c7ec0bcdf49b7d76a`.

## Profile persistence verification refinement — 27 December 2026
- Profile details now require a fresh read of the canonical `profiles` row after the update response.
- The save flow compares the persisted user ID, name, phone and avatar URL with the confirmed update result before displaying success.
- If the fresh read fails or differs, the UI reports that persistence could not be verified rather than claiming the profile was saved.
- Commit: `707d92b8839cce790b17cb21b3052c593273df87`.
- This is a source-level safeguard; real Supabase policy behaviour and iPhone/Android refresh persistence still require preview/device testing.

- Profile regression harness models the post-update `profiles` read and includes stale-read and read-failure cases. The test-double gap was corrected in commit `874383a365811c3628d0f6ff36b52296293ec68a`; the latest pull-request profile regression workflow passed.


## CI confirmation — 27 December 2026
- Pull-request head `2744e3f26d32098b0a304ef799ab0d32209523c0` completed all 10 configured pull-request workflows successfully.
- Passing checks: unified account regression; profile-save refresh regression; driver application review feedback; driver application rejection reasons; AI booking context regression; Admin Control Tower recovery visibility; inline JavaScript syntax; single-session validation; refund submission reconciliation recovery; support case triage security regression.
- This confirms those automated checks only. It does not replace live Supabase, browser, iPhone/Android, operational, payment-provider or end-to-end dispatch verification.
- PR #136 remains open and draft. No production deployment, production database mutation, or live payment/payout activation was performed.


## Latest branch-head CI confirmation — 27 December 2026
- Commit `d633f3bf62d4ff8809919ede1202409a5b82d126` completed all 10 configured pull-request workflows successfully.
- Passing: profile-save refresh regression; AI booking context regression; single-session validation; driver application rejection reason checks; unified account regression; refund submission reconciliation recovery; driver application review feedback; Admin Control Tower recovery visibility; support case triage security regression; inline JavaScript syntax.
- This is automated regression evidence only. It does not establish live dispatch, real driver supply, service-area compliance approval, provider payment activation, or manual iPhone/Android journey completion.
- PR #136 remains open and draft; production remains unchanged.


## Workspace accessibility and CI confirmation — 28 December 2026
- Commit `d729447d01f363bd9ef3e33cd7b20411994cb892` adds 44px disclosure touch targets, visible keyboard focus, compact expanded-summary spacing, and reduced-motion handling for passenger/driver workspace disclosures.
- Source audit confirmed the disclosure selectors exist in the workspace and the new rules remain inside the stylesheet.
- All 11 pull-request workflows and the trip-lifecycle push workflow completed successfully for this commit. The 11 PR workflows cover account, profile persistence, driver review/rejection, AI booking context, admin visibility, support security, session validation, refund reconciliation, trip lifecycle, and inline JavaScript syntax.
- These are automated checks, not a substitute for real iPhone Safari, Android Chrome/WebView, screen-reader, low-bandwidth, or end-to-end user journey testing.
- PR #136 remains open and draft. No production merge, Cloudflare deployment, production database mutation, or live payment/payout activation was performed.


## Passenger/driver payment-history separation and branch CI — 28 December 2026

- Passenger booking history now presents online payment status, amount, refund amount and relevant timestamp as a distinct payment record; refund-request progress is shown separately.
- The passenger history explicitly states that an online payment record does not confirm driver payout. When no online attempt exists, it does not imply that cash was collected or verified.
- Driver completed-trip history keeps passenger online-payment status separate from the driver earnings statement. Only Paystack-verified successful transfers count as paid earnings; gross agreed fares remain an activity metric, not take-home income.
- Added regression assertions for passenger payment states, refund-request separation, cash-payment uncertainty, driver payout separation, and the use of the verified earnings statement.
- Commit: `ca44c09c5c98730e73d261fb03fb63d2dca2fddb`.
- CI confirmation: all 18 workflow runs associated with this PR head completed successfully, including passenger payment recovery, refund reconciliation SQL, driver payout settlement, passenger-to-driver trip lifecycle, driver activation readiness, driver application, single-session validation, inline JavaScript syntax, profile persistence, AI booking context, support triage and admin recovery visibility.
- Automated CI is not a substitute for real Paystack test transactions, Supabase policy verification, physical-device testing or complete passenger/driver journeys.
- PR #136 remains open and draft. No production deployment, production database mutation, live dispatch or live payment/payout activation was performed.


## Driver payout transparency and payment-dispute handling — 28 December 2026
- Driver earnings now displays reversed payout amounts separately from confirmed net payouts; reversed transfers are not counted as money paid to the driver.
- Completed-trip payment issue handling now retains the newest dispute per booking, displays existing dispute state, and disables a second report while a case is open, under investigation, or awaiting information. The server-side dispute RPC remains the authoritative duplicate guard.
- Added a dedicated driver payment-dispute history regression workflow and assertions for newest-case selection, active-state detection, duplicate-report prevention, and status visibility.
- Commits: `9ccbd22fe2f4efaf90a66a6a18a0253d2997875f` (earnings UI), `c2f815c545e64c04cb531462ca1b89a3619c4b67` (payout checks), `82551364fef2c983cb19e2d34d16682a58653f1b` (dispute UI), `d913980019ee53e2751ee8948a9151cf43c7aa39` (syntax correction), `90a6ae31c6e94e15ae0caa601025906052785fbc` (dispute test), `b200ff9049415ae612ecc9a7119c36aacfa71979` (test assertion correction).
- Confirmed on latest head at time of update: driver payment-dispute history regression passed; driver payout settlement regression passed. Inline JavaScript syntax and Paystack refund reconciliation SQL checks were still running.
- A prior dispute-history run exposed a stale test assertion; the assertion was corrected and the rerun passed. An earlier syntax run exposed a duplicate local variable; the duplicate UI block was removed and the corrected revision is under syntax validation.
- This is source/CI evidence only. Real driver account testing, live support operations, Paystack test transactions and physical-device verification remain outstanding. PR #136 remains open/draft; production remains untouched.


## Driver cancellation compensation accuracy and latest CI — 28 December 2026
- Confirmed the existing compensation migration allows a declined decision to have a null amount and records the decline with `amount = null`; this avoids representing a declined case as a fictional ₦1 payment.
- Strengthened the driver protection regression to assert the decline path stores null, rejects the old placeholder pattern, and permits null amounts only for declined decisions. The dispute-history workflow now also runs when the compensation migration changes.
- Commits: `cc8467024191ae63b5586e81f6cc016167033cfb` (regression assertions), `58fdf90c9b91cada8156beb4ed42ebf1d7a14a98` (workflow path coverage).
- All 18 configured pull-request workflows passed on the preceding head `9806b683769d909922bd93a4c13d333e58755fdf`, including inline JavaScript syntax, Paystack refund reconciliation SQL, driver dispute history, driver payout settlement and trip lifecycle.
- All 18 configured pull-request workflows then completed successfully on head `58fdf90c9b91cada8156beb4ed42ebf1d7a14a98`, including the strengthened driver cancellation-compensation assertion, inline JavaScript syntax, Paystack refund reconciliation SQL, and the disposable PostgreSQL trip-lifecycle/dispatch integration tests.
- This remains source/CI evidence only. Real Paystack test transfers, hosted Supabase behaviour and physical-device passenger/driver journeys remain outstanding. PR #136 remains open and draft; production is unchanged.


## Paystack initiation ambiguity handling — 28 December 2026
- Found that the initiation endpoint attempted to record the unsupported transfer status `rejected`, while the verified transfer-event RPC only accepts `pending`, `otp`, `success`, `failed`, and `reversed`.
- Corrected the uncertain/mismatched provider-response path: it now leaves the claimed reference in `initiating` for manual reconciliation, does not claim a payout failed or succeeded, and avoids retrying a possibly-created transfer.
- Added a driver-payout regression assertion that rejects the unsupported status and requires the locked reconciliation response.
- Commits: `047f8418ce89187c5be23d8dcde9be029dd3dae5` (endpoint correction), `048b5486adf84c5930f9296a443440d5dfb80ea2` (regression assertion).
- Full PR workflow suite has started on `048b5486adf84c5930f9296a443440d5dfb80ea2`; results are pending.
- This is code-level and CI validation only. No real Paystack transfer was initiated, no database migration was applied to hosted Supabase, and no production deployment or merge occurred.


## Read-only recovery for uncertain driver payouts — 28 December 2026
- Added `admin-reconcile-driver-payout`, an administrator-MFA and active-session-gated Edge Function that verifies the existing Paystack transfer reference using the provider's read-only GET verification endpoint.
- The reconciliation path checks exact transfer reference, NGN amount/currency, recipient and environment. It records only an independently verified Paystack state through the service-role-only event RPC.
- It never calls Paystack's transfer-creation endpoint and never automatically retries an uncertain transfer. Unknown/mismatched responses remain locked for manual review.
- Added an admin queue action for `initiating` and `pending` transfers: **Check Paystack status (no new transfer)**.
- Added regression checks for admin/MFA gates, read-only provider access, exact match checks, no automatic retry, and admin UI wiring.
- Commits: `0627d96eb5e0f290dc25eef24cddcb2c10b8afd9` (reconciliation endpoint), `d6dde69eb96f5fa52834b2a98f1dccaf37d40205` (admin UI), `8134f20949d3ed91589206764c7dbec1a336e259` (regression), `bdc40d0d844ee660d10a3aa62af9d9d3e854b104` (workflow path), `a5555af0d96aafb71e3828b1cc4fc89d49738995` (test-source separation correction).
- CI: all 18 configured pull-request workflows passed on head `a5555af0d96aafb71e3828b1cc4fc89d49738995`, including driver payout safety, inline JavaScript/Edge Function syntax, Paystack refund reconciliation SQL, refund recovery, single-session security and trip-lifecycle PostgreSQL integration.
- CI is automated source and disposable-database evidence only. Hosted Supabase deployment, Paystack test-account verification and real device workflows remain outstanding. No real transfer was sent; no production database, Cloudflare Pages deployment or live Paystack configuration was changed. PR #136 remains open and unmerged.


## Per-market operational readiness visibility — 28 December 2026
- Extended the MFA-protected launch-readiness snapshot with separate per-city fields for driver/vehicle/FairFare/payout setup and a combined operational-data gate for car rides and motorcycle parcels.
- A market's combined data gate is true only when its service-directory entry is active, its city/service-mode compliance evidence is complete, and its own city-specific approved driver/vehicle/FairFare/payout setup is ready.
- Kept the four-market rollout sequential: Ado-Ekiti first, then Akure, Abuja and Lagos. This enhancement does not activate service areas, mark regulatory approval, or override external launch gates.
- Updated the admin Control Tower to show compliance evidence separately from driver/vehicle/FairFare/payout readiness for each service mode and market.
- Added a dedicated launch-readiness regression workflow and disposable PostgreSQL integration fixture covering four distinct outcomes: Ado-Ekiti ready in the fixture, Akure missing its own driver/vehicle setup, Abuja inactive, and Lagos missing compliance evidence.
- The PostgreSQL integration test exposed a brittle whitespace assumption in the migration's guarded function-definition patch. The migration anchor was corrected to avoid indentation dependence, then the migration was successfully applied and verified against disposable PostgreSQL.
- Commits: `f723e129742925ec0e7381b46b36ab357ae1f237` (migration), `cf83af778c69b40713e32382cd5e5fe22a752e2e` (admin UI), `0f394a9ef2e53768113ef56eae4847c48058195a` (static regression), `a6058358463e0d6749977e44dc7a7ae91233c18b` (PostgreSQL fixture), `339632e472386850a2e74309f65fa273d20000a4` and `670e388677f34f002a035628bf9177369b8b0ff4` (workflow), `e0b82b29320c035f607810bc66e9e0704e21e092` (migration anchor correction).
- CI: all 20 configured pull-request workflows passed on code head `e0b82b29320c035f607810bc66e9e0704e21e092`, including the new per-market PostgreSQL integration test, existing driver activation and payout safeguards, trip lifecycle, refund reconciliation, session security and inline JavaScript syntax.
- This validates source and disposable test database behavior only. No hosted Supabase migration was applied, no production records or service-area flags were changed, and no Cloudflare Pages deployment or live payment action occurred. PR #136 remains open and unmerged.


## Ado-Ekiti motorcycle pilot readiness scope — 28 December 2026
- Corrected the top-level `pilot_motorcycle_parcel_ready` snapshot so it also requires a motorcycle driver/vehicle/FairFare/payout setup specifically in Ado-Ekiti, not merely an approved motorcycle elsewhere.
- Dispatch gates were already city-specific; this closes the mismatch in the admin launch-readiness summary.
- Added a disposable PostgreSQL regression fixture proving an otherwise ready Abuja motorcycle driver cannot make the Ado-Ekiti pilot appear ready.
- Initial test-fixture formatting mismatch was corrected; the final per-market launch-readiness workflow passed on the current PR head.
- No production Supabase migration was applied and no service was activated. PR #136 remains open and unmerged.


## Non-waivable city/service safety controls — 28 December 2026
- Tightened the city/service compliance register: only `legal_authority` and `local_permits` may be recorded as `not_required`, and only with a documented reason.
- Insurance/liability, driver verification, vehicle roadworthiness, safety plan, emergency response and customer support require an `approved` status with evidence; administrators cannot waive these through the compliance RPC.
- The readiness snapshot independently rejects legacy/directly inserted `not_required` values for core controls, so old records cannot bypass dispatch gating.
- The admin form disables the not-required choice for core controls and explains the mandatory evidence rule. Server-side enforcement remains authoritative.
- Added disposable PostgreSQL integration coverage for allowed legal/permit exceptions, rejected insurance waiver attempts, and legacy snapshot rejection; added UI/source regression checks and a dedicated workflow.
- Commits: `36d5167222e20de772a51eddb7107dbbca3dfd40` (migration), `ca0e955bbbc55ae753407e463cf8e7f0de55d29c` (admin UI), `9e54c7389ce03d0f877f4c3f8bd062d0a60ee5de` / `e89eb7373852a3058f472af7f0aeaad8571ee032` / `0ca72bfa6aa36a4ec251fc0c1c09e62a061b27f6` (integration fixture), `3a5767d3cb48c2caf34c36210a5f81d362add240` (source regression), `6c0172e86722f419a3ebee085bf2cd42b3b8defb` (workflow).
- No production database change or deployment was performed. The migration remains pending review and explicit approval.


## Consolidated launch regression coverage — 29 December 2026
- Expanded `.github/workflows/core-service-controls-regression.yml` to run the existing driver activation, driver application, payout safety, passenger/driver trip lifecycle, profile persistence, payment dispute, market readiness, passenger payment recovery, trip lifecycle contract, admin compliance, non-waivable control PostgreSQL and evidence-expiry PostgreSQL checks in one branch regression job.
- The consolidated job completed successfully on commit `43750e4e27abd600e427af2abcb094597e6f7eeb`, run [52451631485](https://github.com/XpensiveMide/Timovo/actions/runs/52451631485). All 16 named test/check steps succeeded, including both disposable PostgreSQL test steps.
- The check scripts include static source-contract checks and synthetic handler tests; passing them does not establish real browser/device journeys, hosted Supabase behavior, live Paystack processing, driver supply, insurance, permits or operational support readiness.
- No production Cloudflare Pages deployment, hosted Supabase migration, live payment/payout, or PR merge was performed. PR #136 remains open and unmerged.

## Passenger, driver and admin row-visibility regression — 29 December 2026

- Added `supabase/tests/booking_rls_visibility_integration.sql`, an isolated PostgreSQL integration fixture applying the real booking/vehicle/driver-offer visibility migration.
- The fixture verifies passenger-owned booking history, offer and vehicle visibility; isolation from unrelated passenger accounts; assigned-driver visibility; pending-dispatch visibility only for a verified, eligible local driver; and MFA-gated administrator booking visibility.
- The first run exposed a test-fixture flaw: an overly broad permissive fixture policy bypassed the policy being tested. Removed that fixture policy so the migration's actual visibility rules are the only permissive read policies.
- Final CI run passed: [run 52453814070](https://github.com/XpensiveMide/Timovo/actions/runs/52453814070). All 17 checks passed, including the new passenger/driver/admin PostgreSQL row-visibility test and the two compliance-control PostgreSQL suites.
- This is isolated-schema regression coverage, not proof of hosted Supabase production configuration, real-user/device journeys, live payment processing, or operational readiness.
- No production deployment, hosted migration, live payment activation, or PR merge was performed.

## Payout-ledger row visibility and MFA regression — 29 December 2026

- Added `supabase/tests/payout_ledger_rls_integration.sql`, an isolated PostgreSQL test applying the payout-ledger read-policy migration.
- Verified a driver sees only their own payout ledger rows.
- Verified an unrelated account cannot read payout ledger rows.
- Verified an administrator without aal2 cannot read payout ledger rows.
- Verified an administrator with aal2 but a revoked TIMOVO session cannot read payout ledger rows.
- Verified an active administrator with aal2 can read the fixture ledger.
- Added the integration test to the consolidated core-service regression workflow.
- The complete workflow passed all 18 checks in run [52454361846](https://github.com/XpensiveMide/Timovo/actions/runs/52454361846).
- This is an isolated PostgreSQL integration fixture. It does not prove hosted Supabase production configuration, real-user/device journeys, provider payout execution, or operational readiness.
- No production deployment, hosted migration, live payment/payout, or PR merge was performed.

## Payout-transfer row visibility and MFA regression — 29 December 2026

- Added `supabase/migrations/20261229080000_require_mfa_for_direct_payout_transfer_reads.sql`.
- Driver transfer activity is now restricted to the driver's own rows and an active TIMOVO session.
- Direct administrator transfer visibility requires an active TIMOVO session, administrator membership and MFA level `aal2`.
- Expanded `supabase/tests/payout_ledger_rls_integration.sql` to apply both payout read-policy migrations and enable row-level security on both fixture tables.
- The integration test verifies owner-only driver visibility, unrelated-account isolation, no administrator visibility without MFA, no visibility after session revocation, and full visibility for an active MFA administrator across both ledger and transfer records.
- The consolidated workflow passed all 18 checks in run [52454716687](https://github.com/XpensiveMide/Timovo/actions/runs/52454716687).
- The first expanded fixture run exposed a test setup omission (RLS was not enabled on the transfer fixture and its migration was not included); both were corrected before the successful run.
- This remains an isolated PostgreSQL integration test, not proof of hosted Supabase configuration, production user journeys, or live payout execution.
- No production deployment, hosted migration, live payment/payout, or PR merge was performed.

## Payment-dispute direct-access MFA regression — 29 December 2026

- Added `supabase/migrations/20261229090000_require_mfa_for_direct_payment_dispute_reads.sql`.
- Driver dispute reads require an active TIMOVO session and are restricted to the driver's own records.
- Administrator direct dispute reads and writes require an active TIMOVO session, administrator membership and MFA level `aal2`.
- Added `supabase/tests/payment_dispute_rls_integration.sql`, which verifies driver ownership, unrelated-account isolation, no admin read/update without MFA, no access after session revocation, and permitted admin review with active MFA.
- The consolidated workflow passed the dispute integration step in run [52454904126](https://github.com/XpensiveMide/Timovo/actions/runs/52454904126).
- This is isolated PostgreSQL integration coverage, not proof of hosted Supabase production configuration or live support operations.
- No production deployment, hosted migration, live payment/payout, or PR merge was performed.

## Driver cancellation-compensation read isolation — 29 December 2026

- Added `supabase/migrations/20261229100000_require_active_session_for_compensation_reads.sql`.
- Driver direct reads of cancellation-compensation records now require an active TIMOVO session and remain restricted to the driver's own records.
- Administrator access remains through the existing MFA-protected compensation review RPC rather than a broad direct table policy.
- Extended `supabase/tests/payout_ledger_rls_integration.sql` to verify driver ownership, unrelated-account isolation, revoked-session denial, and no direct administrator bypass for compensation records.
- The consolidated PostgreSQL integration run passed in [run 52454999463](https://github.com/XpensiveMide/Timovo/actions/runs/52454999463); the source-contract check also passed in [run 52455019480](https://github.com/XpensiveMide/Timovo/actions/runs/52455019480).
- This is isolated database regression coverage, not hosted Supabase production verification or live payout evidence.
- No production deployment, hosted migration, live payment/payout, or PR merge was performed.

## Refund request privacy and append-only financial audit — 29 December 2026

- Added `supabase/migrations/20261229110000_secure_refund_request_reads_and_audit.sql`.
- Direct refund-request reads now require an active TIMOVO session; passenger access remains owner-only, and administrator reads require both administrator membership and MFA level `aal2`.
- Added private `trip_refund_request_audit_events` history for request creation, approval/rejection, submission claims and provider-state changes.
- Audit records are append-only: database triggers reject updates and deletes. Client roles receive no direct access to the private audit table.
- Added `supabase/tests/refund_request_rls_audit_integration.sql` to verify passenger ownership, inactive-session denial, unrelated-account isolation, admin MFA/session requirements, automatic creation/decision audit events, and audit immutability.
- Extended `scripts/check-driver-payout-safety.py` with source-contract checks for refund access and audit protections.
- The complete disposable PostgreSQL workflow, including the new refund integration test, passed in [run 52455498523](https://github.com/XpensiveMide/Timovo/actions/runs/52455498523).
- The initial fixture run exposed a missing `service_role` role in the synthetic database setup. The fixture was corrected to create that Supabase role before rerunning; no production change was involved.
- This test does not prove hosted Supabase production configuration, live Paystack refunds, or real passenger/admin journeys.
- No production deployment, hosted migration, live refund/payment/payout, or PR merge was performed.


## Paystack ambiguous refund/payout submission and webhook terminal-state regression — 29 December 2026

- Refund submission claims permit a new provider POST only from the approved state. Processing and needs-attention claims use lookup-only reconciliation; an ambiguous POST or timeout does not automatically submit a second refund.
- Refund reconciliation requires one uniquely matching provider refund and exact transaction identity. A processed request is not downgraded when Paystack lookup does not confirm that same processed refund.
- Payout initiation remains locked to its original transfer reference after an ambiguous provider result. Reconciliation uses Paystack verification only and does not issue a replacement transfer.
- The webhook verifies its signature before processing and independently verifies transfer details. Refund state transitions treat processed as terminal and ignore stale or invalid transitions; duplicate processed events cannot roll the request backwards.
- The consolidated workflow passed all 20 steps, including the expanded 49 payout/refund source-contract checks and the disposable PostgreSQL access/audit tests, in [run 52456729144](https://github.com/XpensiveMide/Timovo/actions/runs/52456729144).
- After that successful run, the static assertion was strengthened to explicitly inspect the terminal refund transition map. The follow-up commit is [80b3b87](https://github.com/XpensiveMide/Timovo/commit/80b3b87f47f1ca852096c5907c8ac075bb4d4939); its own CI result is pending and must not be inferred from the earlier run.
- These are code and isolated regression checks only. They do not prove hosted Supabase settings, live Paystack behavior, or a real admin/passenger/driver journey.
- No production deployment, hosted migration, live payment/refund/payout, or PR merge was performed.


## Driver payout transfer terminal-state protection — 29 December 2026

- Added `supabase/migrations/20261229120000_guard_payout_transfer_status_transitions.sql` with a database trigger enforcing the transfer state machine, including a one-way transition from successful to reversed.
- Failed transfers are terminal. Delayed pending, OTP or success events cannot reopen a failed transfer; reversed transfers cannot return to a payable state. Same-state duplicate events remain idempotent.
- Added `supabase/tests/payout_transfer_state_machine_test.sql` to exercise valid progression, failed/reversed terminal states, rejected stale updates and duplicate same-state delivery.
- Added the test to the consolidated PostgreSQL regression workflow and extended the payout source-contract checker.
- The initial migration check passed in [run 52457279891](https://github.com/XpensiveMide/Timovo/actions/runs/52457279891). The expanded disposable PostgreSQL state-machine test, including failed, reversed and rejected terminal-state behavior, passed in [run 52458133129](https://github.com/XpensiveMide/Timovo/actions/runs/52458133129); all 21 consolidated workflow steps passed.
- The state machine permits a provider rejection only from `initiating`, then treats `rejected` as terminal. Same-state duplicate delivery remains safe.
- A separate ledger review found that the trip-earnings settlement function attempted to insert into `driver_net`, a generated column. Corrected both `20261223062000_reconcile_trip_earnings_payouts.sql` and `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql` to omit the generated field and let PostgreSQL calculate it from gross fare minus platform fee. Added a source-contract regression assertion; it passed in the same consolidated run.
- This is a database migration and disposable PostgreSQL/source-contract verification, not a hosted Supabase migration or live Paystack transfer test.
- The payout event recorder now consults the database state machine before applying a provider event. Stale pending/OTP/success events after failed, rejected or reversed states are safely ignored rather than causing webhook retries. Added an integration case for a delayed pending event after a failed transfer.
- The expanded consolidated workflow passed all 22 steps in [run 52459743208](https://github.com/XpensiveMide/Timovo/actions/runs/52459743208), including source-contract checks, the payout state-machine PostgreSQL test, and the trip-earnings ledger idempotency/reversal integration test.
- No production deployment, hosted migration, live payment/refund/payout, or PR merge was performed.


## Payout recipient identity snapshot — 29 December 2026

- Added `supabase/migrations/20261229130000_snapshot_payout_recipient_for_transfer_reconciliation.sql`. The atomic, row-locked admin claim now captures the exact Paystack recipient code on the transfer record at the same time it changes the transfer from prepared to initiating.
- The initiation endpoint uses the claimed recipient snapshot, rather than trusting a recipient lookup made before the claim.
- Signed Paystack transfer webhooks, read-only reconciliation, and OTP finalization now compare Paystack's verified recipient against the original transfer snapshot. Later changes to a driver's bank recipient therefore cannot make an older transfer appear to belong to a different destination.
- Older unresolved transfers without a saved snapshot fail closed for manual reconciliation; TIMOVO does not guess which recipient was originally used or initiate a replacement transfer.
- Added source-contract regression checks for the migration and all three payout paths, plus an expanded PostgreSQL integration test that applies the real snapshot migration and calls the actual claim function. It verifies the claim records the original recipient and that a later bank-recipient update does not change the transfer's saved destination.
- The complete consolidated workflow passed all 22 steps in [run 52459552806](https://github.com/XpensiveMide/Timovo/actions/runs/52459552806), including the recipient snapshot claim test, transfer state machine, trip-earnings exactly-once ledger/reversal integration, refund audit and RLS/MFA tests. Source-contract checks for initiation, webhook, read-only reconciliation and OTP finalization all passed.
- Earlier payout-ledger integration coverage also passed in [run 52458567580](https://github.com/XpensiveMide/Timovo/actions/runs/52458567580), including exactly-once success, generated net earnings, duplicate success events and reversal replay.
- These changes are on the development branch only. No hosted Supabase migration, live Paystack transfer, production deployment, or PR merge was performed.


## Earnings statement reversal and payout response consistency — 29 December 2026

- Extended the real trip-earnings PostgreSQL integration test to apply the driver's earnings statement read model and call `driver_get_my_earnings_statement` after a verified reversal.
- The test verifies reversed driver net is reported separately from currently verified net paid, and the reversal is counted once. This covers the driver-facing financial summary, not only the underlying ledger row.
- Payout initiation, manual reconciliation and OTP finalization now re-read the stored transfer status after recording Paystack's verified result. If the provider status was safely ignored because it conflicts with the database's terminal state, the endpoint returns a manual-review conflict rather than reporting an unpersisted status as final.
- The migration-order fixture applies the trip-earnings recorder before the later transfer-state-machine migration, matching the actual chronological migration sequence, then verifies stale provider events are ignored after terminal states.
- The complete consolidated workflow passed all 22 checks in [run 52460141726](https://github.com/XpensiveMide/Timovo/actions/runs/52460141726), including payout source-contract checks, transfer state-machine tests, exactly-once trip-earnings ledger/reversal tests, and the driver earnings statement assertion.
- This is disposable PostgreSQL and source-contract verification only. No hosted Supabase migration, live Paystack operation, production deployment, or PR merge was performed.


## Integer-safe trip payout validation — 29 December 2026

- The payout initiation edge function now compares driver net and gross/fee/net snapshots in integer kobo using `Math.round`, avoiding floating-point edge cases such as a decimal fare multiplying to a value infinitesimally below an integer.
- Added a source-contract regression for both amount checks. The consolidated workflow passed all 22 checks in [run 52460318703](https://github.com/XpensiveMide/Timovo/actions/runs/52460318703), including the new integer-kobo assertions and the PostgreSQL earnings-statement/reversal test.
- This remains development-branch verification only; no hosted migration, live payout, production deployment or PR merge was performed.


## Complete trip-payout snapshot constraints — 29 December 2026

- Tightened the database check for `trip_earnings` transfers so required fare, fee, driver net, payment attempt, FairFare quote and commission-rate fields cannot be null.
- The database now independently verifies that the platform fee equals the rounded gross fare multiplied by the saved commission rate, that gross fare equals fee plus driver net, and that the transfer amount equals driver net in kobo.
- Extended the disposable PostgreSQL payout integration test to apply the actual preparation and constraint migrations and prove that a null commission rate and a fee inconsistent with the saved commission rate are rejected. The same test still verifies generated driver net, duplicate success/reversal events, stale events, and the driver earnings statement after reversal.
- The full 22-step consolidated workflow passed in [run 52460945795](https://github.com/XpensiveMide/Timovo/actions/runs/52460945795).
- This verifies migrations and logic in disposable PostgreSQL only. No hosted Supabase migration, live Paystack payout, production deployment or PR merge was performed.


## Admin payout candidate eligibility — 29 December 2026

- Tightened the MFA-protected trip-earnings candidate query to list only trips with exactly one successful Paystack passenger payment, matching the preparation function's rule. Duplicate successful charges are no longer shown as payout-ready candidates.
- Candidate rows also require a non-null FairFare commission rate within the approved 0–25% range, avoiding entries that preparation would reject.
- Added source-contract coverage. The core-service-controls workflow passed all 22 checks in [run 52461079220](https://github.com/XpensiveMide/Timovo/actions/runs/52461079220); the passenger payment recovery regression also passed in [run 52461079178](https://github.com/XpensiveMide/Timovo/actions/runs/52461079178).
- These checks ran against repository code and disposable PostgreSQL. No hosted Supabase migration, live Paystack operation, production deployment or PR merge was performed.


## Payout recipient data access — 29 December 2026

- Closed a direct-read access gap in the payout recipient table. Drivers can read only their own payout-recipient record while their TIMOVO session is active; administrators need both an active session and aal2 MFA to read recipient records.
- Replaced the earlier broad owner/admin SELECT policies. Added disposable PostgreSQL RLS coverage for driver ownership, unrelated-account isolation, admin without MFA, revoked admin session, and active MFA admin access.
- The consolidated core-service-controls workflow passed all 22 checks in [run 52461373711](https://github.com/XpensiveMide/Timovo/actions/runs/52461373711), including the payout-recipient RLS test. No hosted Supabase migration or production deployment was performed.


- Follow-up test added explicit proof that a driver's own payout-recipient row also disappears when their TIMOVO session is revoked. The complete 22-step workflow passed again in [run 52461514630](https://github.com/XpensiveMide/Timovo/actions/runs/52461514630).


## Driver payout read-session revocation coverage — 29 December 2026

- Extended the disposable PostgreSQL RLS integration test to verify that revoking a driver's active TIMOVO session removes direct access to all four payout data surfaces: payout ledger, payout transfers, cancellation compensation records and payout recipient details.
- This complements the existing ownership isolation, administrator MFA and revoked-admin-session checks.
- The full 22-step core-service-controls workflow passed in [run 52461894015](https://github.com/XpensiveMide/Timovo/actions/runs/52461894015).
- This is a disposable PostgreSQL verification; no hosted Supabase migration, live Paystack payout or production deployment was performed.


## Atomic payout claim revalidation — 29 December 2026

- Added a database-side revalidation step to `admin_claim_driver_payout_transfer`. The claim now rechecks trip completion, driver/vehicle/fare, the accepted offer, the consumed FairFare quote and commission calculation, and the exact passenger Paystack payment before the transfer can move from prepared to initiating.
- The claim locks the booking, existing payment attempts, selected payment, offer, quote, payout recipient and (for cancellation compensation) compensation record. This closes the gap where eligibility could change after the Edge Function's preflight checks but before a Paystack transfer was claimed.
- The database claim also independently requires an active TIMOVO session and administrator aal2 MFA. The disposable PostgreSQL test verifies that missing MFA, a revoked session, a refunded passenger payment and invalid state cannot claim the transfer; it then verifies the valid claim snapshots the recipient and proceeds through successful payout-ledger recording.
- The full 22-step core-service-controls workflow passed in [run 52462963156](https://github.com/XpensiveMide/Timovo/actions/runs/52462963156).
- This is a disposable PostgreSQL and repository regression only. No hosted Supabase migration, live Paystack transfer, production deployment or PR merge was performed.


## Refund-to-payout race protection — 29 December 2026

- Audited the driver earnings statement and passenger refund lifecycle together. The refund flow marks a request as open/processing before Paystack's cumulative refund webhook necessarily updates the payment attempt; the earlier payout claim only checked the payment row, leaving a window where a driver transfer could be claimed while a passenger refund was already underway.
- Extended the atomic trip-payout claim to reject any matching refund request in requested, approved, processing, pending or needs-attention states. It checks the refund request after locking the booking and payment attempt. The check intentionally does not lock the refund row, avoiding a lock-order inversion with the refund submission path.
- Added a disposable PostgreSQL regression proving a processing passenger refund blocks the payout claim without changing the transfer from prepared; after removing the synthetic open refund, the existing MFA/session/refund checks and valid payout claim continue.
- Full 22-step core-service-controls workflow passed in [run 52464072021](https://github.com/XpensiveMide/Timovo/actions/runs/52464072021).
- Existing earnings statement semantics were also reviewed: only Paystack-confirmed successful ledger entries contribute to paid totals; reversals are separately counted and transfer activity is not treated as money paid.
- Repository/disposable database tests only. No hosted Supabase migration, live Paystack refund/transfer, production deployment or merge.


## Refund RPC active-session enforcement — 29 December 2026

- Audited security-definer refund RPCs after tightening direct refund-table RLS. Found that the customer refund-request RPC and administrator list/decision RPCs bypass table RLS and did not independently check the active TIMOVO session.
- Added migration `20261229170000_require_active_session_for_refund_rpcs.sql`. Customer refund requests now require an active session; administrator refund listing and decisions require both an active session and aal2 MFA. The existing provider submission/reconciliation claim already enforced these controls.
- Extended the refund RLS/audit integration test to prove that administrator list and decision RPCs reject revoked sessions while an active MFA administrator can list requests. Added a source regression for the passenger RPC guard.
- Full 22-step core-service-controls workflow passed in [run 52464340557](https://github.com/XpensiveMide/Timovo/actions/runs/52464340557).
- Verification used the disposable PostgreSQL test environment and repository checks. No hosted Supabase migration, Paystack refund, production deployment or merge.


## Refund-to-driver-payout consistency — 29 December 2026

- Payout claim locks existing refund requests for the passenger payment before evaluating eligibility.
- Requested, approved, processing, pending, needs-attention and processed refund requests block trip-earnings payout. Processed requests remain blocked even if the payment snapshot has not yet recorded the refund, preventing payout during reconciliation lag.
- Expanded disposable PostgreSQL regression coverage for blocked refund states and unchanged prepared-transfer state.
- [Core service safety workflow 52508090780](https://github.com/XpensiveMide/Timovo/actions/runs/52508090780) completed successfully.
- Development branch only; hosted Supabase and production were not modified. This is not a concurrent-load test.

- Driver earnings statement reversal clarification: confirmed net excludes verified reversals; reversed amount is a separate breakdown, not a second deduction. Restored explicit Paystack verification wording. Latest commit `854de38f48960801f609644419b7e22ac0c736e5` passed GitHub Actions runs #52508949383, #52508949282 and #52508949319. No production deployment, live Paystack, hosted Supabase or browser/device verification.


## Refund/payout lock-order concurrency regression — 29 December 2026

- Added a two-session PostgreSQL regression that holds the booking row lock while a refund request is inserted, then verifies a competing payout-eligibility read waits on the same booking lock and observes the committed refund request after the lock is released.
- The first test attempt exposed two test-harness defects (an invalid PL/pgSQL dollar-quote delimiter and a session-monitor query that could count its own connection). Both were corrected; the monitoring queries now exclude their own backend PID.
- The corrected concurrency test and all preceding consolidated service-safety checks passed in [run 52513499013](https://github.com/XpensiveMide/Timovo/actions/runs/52513499013).
- This exercises the shared booking-lock serialization protocol in disposable PostgreSQL; it is not a full production-load test or a simultaneous live invocation of the hosted refund and payout RPCs. Hosted Supabase, live Paystack, browser/device journeys and operational readiness remain unverified.
- No production deployment, hosted migration, live payment/refund/payout or PR merge was performed.


## Refund reconciliation pending-state persistence — 29 December 2026

- Reviewed the actual `admin-submit-trip-refund` Edge Function after restoring the database claim response contract. Found that pending refunds could be selected for lookup-only reconciliation but were excluded from two status-update filters, preventing a verified provider result or mismatch status from being persisted.
- Updated both affected filters to include `pending`; approved refunds remain submit-once, while processing/pending/needs-attention/processed requests remain lookup-only and are never resubmitted by the reconciliation path.
- Consolidated non-waivable service safety workflow passed in [run 52514815882](https://github.com/XpensiveMide/Timovo/actions/runs/52514815882).
- This run validates repository checks and disposable PostgreSQL integration tests; it does not execute live Paystack refunds, deploy the Edge Function, apply hosted Supabase migrations, or prove production concurrency/load behavior.
- No production deployment, hosted migration, live payment/refund/payout or PR merge was performed.


## Paystack refund helper regression added to CI — 29 December 2026

- The non-waivable service safety workflow now installs Deno and runs `supabase/functions/admin-submit-trip-refund/refund_submission_helpers_test.ts` directly, covering exact refund identity/transaction/amount/currency matching, status normalization, lookup-only reconciliation, unavailable/ambiguous/mismatched provider results, and stable processed-refund totals.
- The pending refund status persistence filters and the helper test CI step passed in [run 52514981922](https://github.com/XpensiveMide/Timovo/actions/runs/52514981922). All workflow steps completed successfully, including PostgreSQL RLS/audit and the two-session concurrency test.
- Verification is repository CI and disposable PostgreSQL/Deno tests only; no live Paystack call, hosted Supabase migration, browser/device test, production deploy, or operational launch approval was performed.


## Pending refund reconciliation save-path regression closed — 29 December 2026

- The final provider-result persistence update now accepts `pending` requests, matching the lookup-only reconciliation contract. Previously the error and mismatch paths accepted pending, but the successful provider-result save path did not.
- Added a source regression assertion requiring all three lookup-only persistence paths to include pending. Passenger payment recovery run [52515222896](https://github.com/XpensiveMide/Timovo/actions/runs/52515222896) passed.
- Service safety runs [52515222917](https://github.com/XpensiveMide/Timovo/actions/runs/52515222917) and [52515195553](https://github.com/XpensiveMide/Timovo/actions/runs/52515195553) completed successfully, including Deno refund-helper tests and disposable PostgreSQL service-control checks.
- Verification remains limited to repository CI and disposable test databases; no hosted Supabase or live Paystack operations, browser/device test, merge, or production deploy.


## Refund Edge Function compile-time verification — 29 December 2026

- Added `deno check supabase/functions/admin-submit-trip-refund/index.ts` to the consolidated core service workflow so the full Edge Function and its imports are type-checked, not only its helper tests.
- Full run [52515533595](https://github.com/XpensiveMide/Timovo/actions/runs/52515533595) passed, including the new Deno type-check, refund helper tests, source regressions, disposable PostgreSQL policy/audit tests, and refund/payout concurrency regression.
- No hosted Supabase deployment, live Paystack operation, merge, production deployment, or device/browser test was performed.


## All Paystack trip-payment Edge Functions type-checked and helper-tested — 29 December 2026

- Consolidated core CI now runs Deno type-checks for the refund submission, checkout, payment-status, and Paystack webhook Edge Functions.
- It also runs the refund, checkout, payment-status, and webhook helper test suites directly.
- Full run [52515708097](https://github.com/XpensiveMide/Timovo/actions/runs/52515708097) passed, including all four Edge Function type-checks/helper suites plus the service-control, payout/refund RLS, audit, idempotency, and concurrency checks.
- These are CI checks and disposable PostgreSQL tests. They do not establish live Paystack credentials/webhooks, hosted Supabase migration success, production deployment, real-world device/browser journeys, or operational launch readiness.



## Consolidated launch-safety and product regression verification — 29 December 2026

- Development branch head `714506552eed3ef185b4f0b452ffbdbd6812b1e5` completed all 22 associated GitHub Actions workflow runs successfully.
- The final non-waivable service-safety run [52622085252](https://github.com/XpensiveMide/Timovo/actions/runs/52622085252) completed successfully, including the two-session regression proving a concurrent refund insertion serializes before payout eligibility is evaluated.
- Other successful checks on the same commit include Paystack refund reconciliation SQL, driver payout settlement, driver application rejection/review feedback, single-session enforcement, admin recovery visibility, profile-save refresh, trip-lifecycle security, unified account, driver application and passenger-to-driver lifecycle, passenger payment recovery, AI booking context, FairFare/route contracts, per-market readiness, driver dispute history, support triage security, refund reconciliation recovery, driver activation readiness, and inline JavaScript syntax.
- Pull request #136 remains open, draft, unmerged and mergeable. No merge or production deployment was performed.
- These results establish repository CI and disposable PostgreSQL/Deno regression coverage only. They do not establish successful hosted Supabase migration application, live Paystack processing, real driver supply, legal approvals, real-device/browser journeys, staffed support, or operational readiness.
- Next verification priorities: refresh the dated operational supply snapshot from the authorised hosted source; complete real passenger, driver and administrator journeys using controlled test accounts; verify Cloudflare Pages deployment status and hosted Supabase migration state without changing production; then independently close each market's legal, insurance, support and driver-supply gates before any public launch decision.


## Live hosted Supabase readiness and migration-drift audit — 29 December 2026

Read-only inspection of the connected TIMOVO project `xgtqeoeuxlvqwyqyolki` (project status `ACTIVE_HEALTHY`). No records, schema, migrations, functions or settings were changed.

- Hosted migration history currently ends at `20261223065554` (`improve_scheduled_reminder_reliability`). The development repository contains 212 migration files, with 49 timestamped migrations later than that hosted version; the newest local migration is `20261229210000_prevent_superseded_vehicle_safety_document_approval.sql`.
- This is a material development/production schema gap. Recent repository CI success does not mean these 49 migrations have been applied to hosted Supabase. Do not enable affected production workflows or claim hosted verification until migration contents and dependencies are reviewed and an authorised, staged migration plan is approved.
- Current hosted aggregate counts: 1 driver record, 0 approved drivers, 0 approved-and-available drivers; 1 vehicle record, 0 approved vehicles; 233 listed service towns, 31 marked active across 25 states/FCT entries; 0 service-area compliance records.
- The current active-town flags are broader than the intended first-market rollout (Ekiti, Ondo, Lagos and Abuja/FCT). The zero compliance records mean the newer compliance gate has no recorded approvals. Do not change activation flags or compliance evidence as a shortcut; verify the intended city/service scope and record only genuine, reviewed evidence.
- The earlier `docs/OPERATIONS_READINESS.md` snapshot is stale. Replace it only after the intended first-market scope is agreed and the current operational counts and migration state are revalidated.
- Immediate blockers: no approved driver or vehicle; no service-area compliance evidence; broad active-city flags beyond the intended initial markets; 49 local migrations absent from hosted migration history. Public launch remains NO-GO.
- All queries in this audit were read-only aggregate/schema/migration-history queries. No personal customer or driver details were retrieved. No hosted migration, production deployment, Paystack operation, merge or data mutation was performed.


## Driver online activation regression repair and migration-history reconciliation — 29 December 2026

- A read-only comparison of the hosted `public.driver_set_availability(boolean)` definition against the development replacement found that the replacement omitted existing active TIMOVO session enforcement, administrator-account rejection, partner-vehicle permission/owner-contact checks, rental-provider checks, and deletion of stale driver presence when going offline.
- Restored all of those existing gates while retaining the newer current-licence, current-vehicle-document, active-service-area and active-trip checks. Expanded the disposable PostgreSQL fixture to exercise revoked sessions, admin-role rejection, partner/rental prerequisites, and offline presence cleanup.
- Removed a duplicate local migration version by renaming the safety-document submission serialization migration to `20261229200100_serialize_safety_document_submission_with_dispatch.sql`; updated its concurrency test script. The repo still has 13 older duplicate-version groups (212 SQL files, 195 unique version values). Those historical groups must be reconciled against the actual remote registry before any migration push.
- Fresh read-only migration inventory: hosted Supabase reports 310 applied migration records, latest `20261223065554`. The current repository has 212 migration files / 195 unique local version values; only 28 version values match exactly, while 166 local unique versions are not exact matches in the remote registry. These are version/name mismatches, not proof that 166 SQL changes are absent: the repository and remote registry contain alternate timestamps/names, so every migration needs an explicit content/effect mapping before staging or production application.
- The 49 local migration files later than the hosted latest timestamp remain a separate unverified newer set. No inference that all 49 are safe or wholly unapplied is permitted without reviewing their dependencies and the registry mapping.
- The live hosted `driver_set_availability` function was read only for comparison; no hosted function, migration record, row, or policy was changed. New branch CI is pending.


## Local-to-hosted migration name mapping — 29 December 2026

- Added `docs/MIGRATION_REGISTRY_RECONCILIATION.md` with a line-by-line inventory: 171 local migration filenames have an exact name match in the hosted registry (name match only, not SQL equivalence); 41 local migration names are unresolved; 139 hosted migration names have no same-named local file.
- This corrects the earlier simplistic interpretation of the 49 later-timestamped local files: some local files use different timestamps from same-named hosted migrations. Timestamp comparison alone cannot classify them as unapplied.
- The 13 remaining duplicate local version groups and the 41 unresolved local names require per-migration effect mapping. No migration push or bulk renumbering is safe until this is complete.


## Live schema marker audit and corrected migration mapping — 29 December 2026

- Refined hosted/local migration name matching by stripping an optional leading timestamp from hosted migration names: 178 normalized-name matches, 34 unresolved local names, 132 hosted migration names without a same-named local file. Full mapping is in `docs/MIGRATION_REGISTRY_RECONCILIATION.md`. Matching is not SQL-equivalence proof.
- Read-only hosted catalog checks found these exact branch effects absent: expiry-aware compliance helper; trip-start compliance trigger; two document-submission serialization triggers; superseded vehicle-document approval trigger; private refund audit table; advanced feature-gate table; recipient-code snapshot column; per-market readiness marker; strict expiry-write validation marker; atomic payout successful-payment revalidation marker; refund booking/payment/request lock-order marker.
- The complete trip-earnings payout snapshot constraint was present in hosted schema. This does not imply all other payout migrations are present.
- These exact missing markers make the production migration gap concrete. Keep affected production workflows blocked until each migration is mapped, staged and approved.
- The driver availability function regression repair and expanded fixture are on the development branch; check the corresponding CI workflow before treating the repair as verified.


## Supabase advisor posture snapshot — 29 December 2026

- Read-only advisor scan: zero critical-severity findings.
- Warnings: one intended anonymous token-based live-trip share RPC; leaked-password protection disabled; 13 RLS initialization-plan performance warnings; 2 multiple-permissive-policy warnings; 80 authenticated SECURITY DEFINER RPC warnings requiring function-level context review.
- Inspected the public trip-share endpoint: 32-byte cryptographic random token, SHA-256 hash at rest, bounded expiry, revocation and active-trip checks. Passenger create/status/revoke operations enforce active TIMOVO sessions.
- No Supabase Auth setting, grant, policy or database object was changed. See `docs/MIGRATION_CHAIN_TEST_BLOCKERS.md` for context and follow-up.


## Driver availability regression repair verified — 29 December 2026

- Core service-safety workflow run **52624912290** completed successfully: **40 steps, zero failures** on code/test commit `4f1f2001fe54304687eda666caf16ef80a6dc29f`.
- The expanded disposable PostgreSQL driver-online test now passes with the restored active-session guard, admin rejection, partner vehicle permission/contact, rental-provider requirement, current driver licence, current vehicle documents, active service-city requirement, active-trip exclusion, and stale-presence cleanup when going offline.
- The same workflow also passed the two-session safety-document submission/dispatch concurrency test and the final concurrent refund-insertion versus payout-eligibility test.
- This verifies the branch migration and fixture behavior in the isolated PostgreSQL workflow only. It does not apply the migration to hosted Supabase or prove hosted app/device journeys.


## Hosted financial RLS gap audit — 29 December 2026

- Added `docs/MIGRATION_EFFECT_AUDIT.md` after checking actual hosted `pg_policies` predicates, not just migration names.
- Confirmed that direct driver/admin policies on payout ledger, payout transfers, payout recipients, payment disputes and cancellation compensation do not independently enforce the branch's active-session/MFA requirements.
- Confirmed a permissive-policy OR issue on `trip_refund_requests`: the SELECT ownership/admin policy can grant access without an active-session check even though a separate ALL policy checks the session. The SELECT policy must independently include the session predicate.
- These are high-priority production security gaps. Corresponding branch migrations and isolated tests exist, but no production policy was changed. Do not treat financial direct-table reads as fully hardened until the policy migrations are safely reconciled, staged and approved.
- Current CI recheck on the development branch: trip-lifecycle security **20/20 passed**; non-waivable service safety **40/40 passed**; driver activation readiness **5/5 passed**; per-market launch readiness **10/10 passed**; refund RPC PostgreSQL test **20/20 passed**.


## Refund migration parity repair and hosted-effect classification — 29 December 2026

- Compared the hosted refund RPC definitions with the unresolved branch migration `20261229170000_require_active_session_for_refund_rpcs.sql`.
- Found that the local replacement for `customer_request_trip_refund` did not preserve two stronger hosted safeguards: it omitted the `profiles.role='customer'` check and selected the newest Paystack attempt before checking its status, allowing a later failed checkout to hide an earlier successful refundable payment.
- Corrected the local migration to retain the passenger-profile role check and select the newest successful/partially-refunded payment that still has a refundable balance. Added source assertions to `scripts/test-passenger-payment-recovery.mjs`.
- Code commits: `fa151226f9cfb89ae01311c9974662583fcf569d` and `0cbb3a2b6ccd5a43f0626865f0cfbb812e00c68b`. The migration-effect audit was then committed as `2f441215657a5b6dbcff1978f5a5901ead7e6237`.
- Fresh read-only hosted catalog/function comparison classified the unresolved payout/refund migrations: direct payout, transfer, dispute, compensation and refund SELECT policies are missing active-session/MFA predicates; refund audit table/triggers, payout transition trigger, recipient-code snapshot and atomic payout revalidation are absent; the trip-payout snapshot constraint is already represented; all three refund RPCs already have active-session checks, so the local 291700 migration must not be replayed until full function equivalence is confirmed; the hosted refund-claim lock order remains outdated.
- GitHub Actions automatically queued 21 workflows for the updated PR head `2f441215657a5b6dbcff1978f5a5901ead7e6237`. Results are pending at this tracker update. Ignore the legacy Netlify status check; TIMOVO remains Cloudflare Pages-only.
- No hosted schema, data, migration history, Auth settings, Paystack operation, merge or deployment was changed. PR #136 remains the protected development lane.


## Passenger/driver More navigation and UX regression repair — 29 December 2026

- Code review found that passenger and driver navigation configurations already declared secondary destinations, but the renderer created the expandable More menu only for administrators. The secondary passenger/driver navigation entries were therefore not exposed through the primary workspace navigation.
- Updated the role-aware navigation renderer to create the accessible More menu for every role with secondary destinations, including passenger and driver; the menu label now identifies the active workspace role.
- The next CI run exposed a stale UX validator: it expected retired script/style IDs and old account-settings selectors, so it failed before checking the current navigation implementation. Replaced those obsolete expectations with checks for the actual `timovo-role-primary-navigation-script`, current style IDs, all three role configurations, More-menu rendering for every role, keyboard dismissal, collapsed Quick Access and the three-action public entry.
- Navigation implementation commit: `f27621a65e4d6e12999a500918ffddc0f98d1ba7`. Validator corrections: `08b2eb77de393dfded6e36e93fdba050fcbeab77` and regex correction `e7d97edb65a38a08c2692d1553fef9229bb8b8f3`.
- The initial workflow failure was the stale validator at the compact-dashboard/public-entry check; the authentication/account checks before it passed. The corrected validator and all subsequent changes are awaiting a fresh CI run on the latest PR head.
- No merge, production deployment, Cloudflare Pages change, hosted Supabase migration, live payment or payout operation was performed. Ignore the repository's legacy Netlify status; TIMOVO's deployment target remains Cloudflare Pages.

## Branch-head verification — 30 December 2026

- Commit `5fb80420746d9ff545b4685aec89b1588ea138a0` completed all **27/27** associated GitHub Actions workflow runs successfully.
- Coverage includes refund provider-identity claim/reconciliation, Paystack refund SQL and recovery, passenger payment recovery, driver payout settlement, driver activation/application, per-market launch readiness, FairFare/route contracts, non-waivable service controls, trip-lifecycle security and concurrency, unified account/session security, support-case security, profile persistence, and inline JavaScript syntax.
- Android debug build and packaged-APK smoke test passed. The emulator install/launch step was skipped; physical-device install, launch, permissions, background location and real passenger/driver journeys remain unverified. The debug APK artifact is attached to [workflow run 52810876375](https://github.com/XpensiveMide/Timovo/actions/runs/52810876375).
- PR #136 remains open, draft, unmerged and mergeable. This is branch CI evidence only; it does not prove hosted Supabase migration parity, live Paystack operation, regulatory approvals, approved driver/vehicle supply, staffed support, or permission to dispatch.
- No production migration, Cloudflare production deployment, live payment/refund/payout, market activation or PR merge was performed. Public dispatch remains NO-GO.


## Android location endpoint hardening and full branch CI verification — 30 December 2026

- Commit `4eb94e5e8655678419b2a25e83a6e5e4703ec246` restricts the native Android background-location plugin to TIMOVO's exact Supabase HTTPS host and default port. It rejects URL credentials, custom ports, paths, query strings, fragments and malformed endpoints before passing a session token to the native service.
- The matching Android security-contract regression passed. The Android debug build and packaged APK smoke test also passed; the APK upload step succeeded in workflow [52812551323](https://github.com/XpensiveMide/Timovo/actions/runs/52812551323).
- The emulator install/launch step was skipped. No physical Android device test has been performed; background-location permission behavior and real device operation remain unverified.
- The commit completed 28 successful checks and 2 neutral checks, with no failed or pending checks. Refund provider-identity PostgreSQL regression also passed.
- PR #136 remains open, draft, unmerged and mergeable. No production migration, Cloudflare production deployment, live Paystack operation, market activation or public dispatch was performed.
- Next blockers remain the protected driver payout-finalization contract, complete isolated encrypted-backup restore proof, hosted Supabase migration/effect reconciliation, market compliance and real operational supply. Do not weaken repository safeguards or enable production backup/export to make progress appear complete.


## Follow-up CI completion — tracker commit 8086c04 — 30 December 2026

- The tracker-only commit `8086c046aa2789e500a54eeb40bd8ed69a72f726` completed 27 successful checks and 2 neutral checks, with no failures.
- Cloudflare Pages preview check succeeded. No production deployment was requested or performed.
- Android debug build succeeded; packaged APK smoke test passed; APK artifact `TIMOVO-Android-debug` was uploaded successfully (artifact ID `18267546212`).
- Android emulator installation/launch was skipped by workflow configuration. Physical Android device validation remains outstanding.
- PR #136 remains open, draft, unmerged. This follow-up does not authorize production deployment, migration, live payment, backup export, market activation, or dispatch.


## Production migration-history reconciliation blocker — read-only audit, 30 December 2026

A read-only comparison was performed between the linked Supabase production project's migration history and the GitHub repository migration files. The production project reports 310 applied migration-history rows, with latest version `20261223065554`. The current `main` branch contains 207 migration SQL files; the feature branch contains 241. Only 28 exact version identifiers are shared with the production history. This indicates substantial migration-history divergence/renumbering or missing historical files; it is not safe to infer that the feature branch's later migrations are simply pending.

**Required action before any database migration:** reconcile the production migration ledger against the actual live schema and repository history. Identify renamed/squashed/removed migrations, compare migration file contents and schema objects, and produce a reviewed forward-only reconciliation plan. Do not run `db push`, apply pending migrations, reset the production migration history, or merge Supabase branches to make the counts align. Preserve production data and the existing migration ledger. This was a read-only audit; no SQL writes or migrations were executed.

- Production Supabase project status: `ACTIVE_HEALTHY`; Postgres 17.12.
- Feature PR #136 remains open/draft/unmerged. No production deployment or database change was made.
- This migration-history drift is an additional hard release blocker alongside payout finalization, isolated backup restore, and city/service compliance.


## Hosted schema inventory snapshot — read-only, 30 December 2026

A read-only catalog inventory was taken from the live hosted Supabase project `xgtqeoeuxlvqwyqyolki` to begin the required migration reconciliation. The public schema currently reports **47 base tables, 143 functions, 99 RLS policies, and 69 triggers**. All 47 public base tables have RLS enabled; **zero** have FORCE ROW LEVEL SECURITY enabled. The public schema reports no ordinary views in this inventory. These are catalog counts only, not a complete security or semantic schema diff.

The catalog query inspected schema metadata only; it did not read customer, driver, payment or other application-row contents. No production schema, policies, functions, data or migration history were changed.

**Next reconciliation step:** compare the 47 live public table definitions, 143 function signatures/definitions, 99 policy predicates and 69 trigger definitions against the feature branch migrations and current source. RLS being enabled does not prove every table/policy is correctly protected; the existing financial-policy gaps recorded above remain open. Do not infer that a migration is safe to apply from these counts. Production remains protected and public dispatch remains NO-GO.


## Exact hosted financial RLS policy comparison — 30 December 2026

A further read-only comparison inspected the live `pg_policies` definitions for the six financial tables and the branch's corresponding SQL migrations. This confirms that the following branch protections are not present in the hosted policies:

- `driver_payout_ledger`: both driver and administrator SELECT policies omit the active-session predicate; the administrator policy also omits JWT AAL2.
- `driver_payout_transfers`: driver SELECT policy omits active-session enforcement; the branch's administrator SELECT policy is absent.
- `driver_payout_recipients`: driver SELECT policy omits active-session enforcement; the branch's administrator AAL2 policy is absent.
- `driver_payment_disputes`: driver SELECT policy omits active-session enforcement; the branch's administrator MFA policy is absent.
- `driver_cancellation_compensations`: driver SELECT policy omits active-session enforcement.
- `trip_refund_requests`: the permissive SELECT policy checks passenger ownership or administrator AAL2 but omits active-session enforcement. A separate restrictive ALL policy is present, but the SELECT predicate must be verified independently because permissive policies combine with OR semantics.

The corresponding branch migrations were read and their intended predicates checked. This is a concrete production security gap, not merely a migration timestamp/name mismatch. It is still **not** permission to apply those migrations: first verify dependencies, grants, function availability, policy interactions and the complete affected-table policy set in an isolated disposable database.

No production policy, grant, table, function, migration ledger or data was changed. No migration was applied. Financial direct-table reads remain a release blocker until a rehearsed and approved forward-only remediation is available.


### Financial-policy remediation prerequisite check — 30 December 2026

The hosted `private.timovo_session_is_active()` dependency used by the branch policy replacements is present. Read-only inspection confirmed it is SECURITY DEFINER, pins `search_path` to `pg_catalog`, returns false for missing/invalid user or session identifiers, and checks the JWT session ID against `auth.sessions` for the authenticated user. EXECUTE is granted to `authenticated`, not `anon` or `service_role`. This removes one dependency uncertainty for the policy rehearsal; it does not make the policy migrations safe to apply directly to production.

Next: rehearse the complete affected-table policy set and administrator/driver access matrix in an isolated database, including interactions with existing permissive and restrictive policies. No production changes were made.


## Live financial RLS predicate verification — 30 December 2026

A direct read-only query of `pg_policies` on the linked production project verified the effective predicates for the affected financial tables against the branch remediation SQL:

- `driver_payout_ledger`: both live SELECT policies currently omit `private.timovo_session_is_active()`; the live admin policy also omits the AAL2 predicate. The branch migration `20261229070000` adds both checks to the driver and admin SELECT policies.
- `driver_payout_transfers`: the live driver SELECT policy omits active-session enforcement and no live admin SELECT policy was returned. Branch migration `20261229080000` defines active-session driver access and active-session + admin + AAL2 admin access.
- `driver_payout_recipients`: the live driver SELECT policy omits active-session enforcement and no live admin SELECT policy was returned. Branch migration `20261229150000` defines driver active-session and admin active-session + AAL2 policies. A later branch migration `20261230110000` replaces only the driver policy; it does not itself add or remove the admin policy.
- `driver_payment_disputes`: the live driver SELECT policy omits active-session enforcement and no live admin policy was returned. Branch migration `20261229090000` defines active-session driver reads and active-session + admin + AAL2 administrator management.
- `driver_cancellation_compensations`: the live driver SELECT policy omits active-session enforcement. Branch migration `20261229100000` adds it.
- `trip_refund_requests`: the live permissive passenger/admin SELECT predicate omits the active-session condition, but a separate live RESTRICTIVE ALL policy applies `private.timovo_session_is_active()` to both USING and WITH CHECK. PostgreSQL combines the restrictive condition with permissive access, so the table's SELECT path is session-gated; do not misclassify this table as lacking the effective session gate.

This verifies the effective live policy text, not just the migration ledger. It also corrects the earlier broad wording: refund requests do have an effective active-session restriction through the separate restrictive policy. The five driver financial tables above still have confirmed missing active-session protections; payout ledger additionally lacks admin AAL2, while the expected direct-admin policies for transfers, recipients and disputes are absent in the live policy inventory.

**Next safe step:** rehearse these exact branch policy definitions and all existing grants/policies in a disposable isolated database, then run positive and negative driver/admin/session/AAL2 access tests. Do not apply any of these migrations to production until migration-history and full policy-interaction reconciliation is complete and separately approved. No production writes, migrations, customer-row reads, payouts or payment operations were performed in this audit.


## Financial RLS grant and SECURITY DEFINER review — 30 December 2026

- The Cloudflare Pages and associated CI checks for commit `f84811982a15d3e19b93bf642eba1ee5631842a6` completed successfully. Android debug build also passed. This is branch CI only; no production deploy or device test is implied.
- Read-only effective privilege checks confirm `anon` has no SELECT/INSERT/UPDATE/DELETE table privileges on the six audited financial tables. `authenticated` has SELECT only; writes are reserved to `service_role`/privileged database paths. RLS remains enabled on all six tables. This reduces the direct exposure surface but does not replace missing active-session predicates for authenticated direct reads.
- Read-only review of the live definitions for payout/dispute/refund administrative SECURITY DEFINER RPCs confirmed the inspected functions check `private.timovo_session_is_active()`, membership in `admin_users`, and JWT AAL2 before returning financial records or changing financial state. They pin `search_path` to empty. Their authenticated EXECUTE grants are therefore not, by themselves, proof of an authorization bypass; retain the explicit in-function authorization checks and test them.
- Supabase security issues currently reports one anonymous-executable SECURITY DEFINER function, `public.get_public_trip_share(text)`, plus 80 authenticated-executable SECURITY DEFINER functions. The targeted financial admin functions inspected above deny anon execution and enforce active-session/admin/AAL2 checks. The public trip-share function intentionally accepts a token and returns limited trip/share status and fresh location for active trips; it validates a 64-character lowercase hex token, hashes it for lookup, checks expiry/revocation and active-trip state, and returns no driver identity/contact details in the inspected definition. This public capability still needs a dedicated token entropy, rate-limit, revocation and data-minimization review; do not simply revoke it without confirming the passenger safety-sharing product contract.
- Leaked-password protection is currently disabled in Supabase Auth; record as an Auth hardening item for an approved settings change. No Auth setting was changed.
- No isolated Supabase development branch currently exists other than the default branch. Supabase development-branch creation may incur hourly compute/usage charges and requires cost confirmation. Because TIMOVO currently has no approved budget, no branch/project was created and no charge was initiated. Do not use production as a rehearsal target.
- Next step remains an isolated, no-cost/approved rehearsal path; if no zero-cost disposable database can be made available, keep production protected and complete offline SQL/policy tests in CI without claiming live-policy rehearsal is done.
- No production schema, policy, grant, Auth setting, data, migration history, payment, payout, deployment, market activation or dispatch was changed.


## Public trip-share threat review and quota concurrency hardening — 30 December 2026

- Read-only inspection of the live `public.get_public_trip_share(text)` definition matches the reviewed branch implementation: it rejects malformed tokens, hashes the supplied token with SHA-256, checks expiry/revocation and active-trip state, and returns only a shortened trip reference, trip route/status metadata, and a driver location no older than 120 seconds (with a 30-second future-clock tolerance). It does not return driver name, phone number, or other direct driver identity/contact fields.
- The private token table has a unique token-hash constraint, non-null owner/booking/hash/timestamps, expiry-after-creation check, and cascading foreign keys to booking and passenger account. Raw share tokens are returned only at creation; only their digest is stored. The source creates 32 random bytes (256 bits) and encodes them as 64 lowercase hex characters.
- Identified a concurrency gap in the 20-links-per-24-hours creation quota: the original count-and-insert sequence had no passenger-wide serialization, so simultaneous share requests for different bookings could both pass the count check. Added forward-only branch migration `20261230235000_serialize_trip_share_creation_quota.sql`, which takes a transaction-scoped advisory lock keyed to the passenger before counting recent links. This serializes quota checks across that passenger's different bookings; it does not change the public token lookup contract.
- The public lookup remains anonymous-executable by product design. No IP-based rate limit is enforced inside the inspected SQL function; token entropy makes guessing impractical, but request-rate/abuse controls at the public API edge and monitoring still require review. Confirm public response data minimization and link-sharing UX before launch.
- The advisory-lock migration has been committed to the feature branch only. A dedicated multi-session concurrency test and CI result for this new migration are still pending. Do not describe the 20-link quota as runtime-verified until that test passes.
- No production migration, function replacement, table change, Auth setting, customer-row read, token issuance, live link lookup, payment, payout or public dispatch was performed. Production remains untouched; PR #136 remains open and unmerged.


## Regulatory gate reference — Ekiti pilot and NIPOST (31 December 2026)

See [REGULATORY_GATE_EKITI_AND_NIPOST_20261231.md](REGULATORY_GATE_EKITI_AND_NIPOST_20261231.md) for the documented NIPOST CLRD category distinction, Ekiti motorcycle biometric/riding permit requirement, Ekiti Vehicle Inspection Certificate, written regulator confirmations required, and budget-aware sequence. This is research and a no-go checklist only; no licence or approval is claimed.


## Android build and branch CI confirmation — 31 December 2026

- PR #136 head `4e186fccb0fff8ad79cdc16e036eaa9befc6b41e` completed **26/26 successful GitHub Actions workflows**.
- Android workflow `52930133409` completed successfully: Capacitor project generation, TIMOVO web bundle sync, Android location endpoint security-contract checks, Gradle debug APK build, packaged-APK smoke test and artifact upload all passed.
- Artifact `TIMOVO-Android-debug` (artifact ID `18322809637`, approximately 4.1 MB) was uploaded and expires 31 March 2027. [Workflow run](https://github.com/XpensiveMide/Timovo/actions/runs/52930133409).
- Android emulator install/launch was skipped by workflow configuration. Physical-device install, launch, permission prompts, background-location behavior and real passenger/driver journeys remain unverified.
- PR #136 remains open and unmerged. No production deployment, production migration, live payment/payout, market activation or public dispatch was performed.


## Automated verification checkpoint — 31 December 2026
- Source commit `c313cc000432313eaff6d5363144ca38268f6867`: all 26 pull-request workflow runs reported success.
- Trip lifecycle security workflow run `52955453981` passed the real database trip-share quota concurrency test, passenger acceptance concurrency test, driver assignment concurrency test, lifecycle integration and dispatch compliance checks.
- Android workflow run `52955454178` passed debug APK build, packaged APK smoke test and artifact upload. Emulator installation/launch was skipped by workflow configuration; physical-device behavior is not verified.
- Evidence applies to the source commit above, not automatically to subsequent changes. PR #136 remains draft; production deployment, live dispatch, live payments and production database changes were not performed.


## Financial RLS owner-bypass review — 31 December 2026

- Latest branch head `a01b134980760a25b3ae51d85cd613bbd2fd01ff` completed all 27 reported pull-request workflows successfully, including financial RLS integration and Android debug build. These are isolated CI results, not proof of production policy deployment or device behavior.
- The current payout and payment-dispute SQL integration fixtures enable RLS but do not issue `FORCE ROW LEVEL SECURITY` or assert `pg_class.relforcerowsecurity`. The existing migrations inspected for direct financial-read policies do not force RLS either.
- Keep FORCE RLS as an explicit unresolved security decision. Before changing it, inspect table ownership, SECURITY DEFINER functions, service-role paths, background jobs, and any owner-dependent maintenance flows. Add isolated tests for table-owner behavior and service-role behavior before proposing a forward-only migration. Never alter production RLS force settings as part of this branch-only review.
- The session fixture now defaults missing `timovo.session_active` to false in both payout and dispute integration tests. The latest 27/27 CI result includes those changes.
- No production schema, grants, policies, migration history, customer data, Auth settings, payments, payouts, deployment, or dispatch state was changed.


## Hosted financial table-owner and privileged-function review — 31 December 2026

A further read-only production catalog review was completed against the linked TIMOVO Supabase project. It inspected catalog metadata and function definitions only; it did not query application rows or change the database.

- All six audited financial tables are owned by `postgres`, have RLS enabled, and have `FORCE ROW LEVEL SECURITY` disabled: payout ledger, payout transfers, payout recipients, payment disputes, cancellation compensations, and trip refund requests.
- The live database contains SECURITY DEFINER routines that directly read or write these tables. Reviewed examples include driver earnings statement, admin payout/dispute/refund queues and decisions, payout preparation/claim, verified Paystack transfer/payout recording, cancellation-compensation recording, and pilot/fairfare readiness functions.
- The inspected admin RPCs explicitly check an active TIMOVO session, `admin_users` membership and JWT AAL2 before returning or changing financial data. The payment-provider recording routines explicitly require the `service_role` claim. These are important execution paths, not incidental helpers.
- The live function inventory confirms that table-owner and privileged execution behavior must be tested before any FORCE RLS proposal. Enabling FORCE RLS on tables owned by `postgres` can change how owner-executed SECURITY DEFINER routines interact with RLS; do not assume their current behavior remains valid.
- **Decision: do not enable FORCE RLS in this change.** First build isolated tests that cover ordinary authenticated users, active/revoked driver sessions, admin AAL1/AAL2, table-owner execution, each relevant SECURITY DEFINER RPC, and the trusted service-role webhook path. Confirm whether any function requires a deliberate, narrowly scoped bypass and document the authorization boundary.
- No production SQL writes, policy/grant changes, function changes, migration-history changes, Auth settings, customer-row reads, payment/payout actions, deployment or dispatch activation occurred.

This read-only review narrows the unresolved FORCE RLS question: it is not merely a missing test flag; it affects an existing privileged-function execution model. Keep production unchanged until the isolated behavior matrix and full migration reconciliation are complete.


## Financial security follow-up and evidence CI confirmation — 31 December 2026

- Corrected the private service-area compliance evidence test fixture's SQL function delimiter in commit `008ea954889b95ba84587f3a99d367d04aad1ec9`. This was a test-only correction; the compliance migration and production database were not changed.
- All **27/27 pull-request workflows passed** for that commit. The core non-waivable service-safety workflow passed, including private evidence upload denial for AAL1 administrators, non-admin AAL2 users and revoked sessions, plus evidence registration and independent MFA review. Financial RLS row-visibility/MFA, payout ledger idempotency/reversal, and payment-dispute visibility/MFA tests also passed.
- Reviewed the payout Edge Functions: they first authenticate the caller, validate the current TIMOVO session, and require the administrator MFA-gated transfer-list/claim RPC before using a service-role client for privileged reads or reconciliation. The provider-event recording SECURITY DEFINER routine separately requires the `service_role` claim and has EXECUTE revoked from public, anon and authenticated.
- The trip-earnings payout idempotency test exercises the privileged provider-event path and verifies single ledger insertion, reversal recording, and resistance to stale/replayed events. The authenticated RLS integration tests separately verify owner visibility, revoked-session denial, unrelated-user denial and administrator MFA gating.
- **FORCE ROW LEVEL SECURITY remains intentionally disabled and unresolved.** Do not add it based only on a security preference: the audited tables are postgres-owned and the current payout design uses owner-executed SECURITY DEFINER functions plus a trusted service-role provider-event path. Any future proposal must test table-owner behavior, each affected SECURITY DEFINER routine, and the service-role path in an isolated database first.
- PR #136 remains draft, open and unmerged. The 27/27 result applies to the exact commit above. No production deployment, migration, grant/policy change, payment, payout, market activation or dispatch was performed. Physical Android device testing remains outstanding.


## Final CI checkpoint for documentation commit 960f73f — 31 December 2026

- All **27/27 pull-request workflow runs completed successfully**, with zero failed, cancelled or pending workflows for commit `960f73f38bee5ff38030dcb6cbc6bfcdbf031a04`.
- The run includes passing financial RLS integration, private service-area evidence and independent-review tests, per-market launch-readiness PostgreSQL regression, Paystack refund reconciliation, trip-lifecycle security, profile-save refresh regression, driver application flow regression, migration collision guard, and support/admin recovery checks.
- Android debug APK build, packaged APK smoke test and artifact upload all passed. The workflow's Android emulator install/launch step was **skipped**; physical-device install, launch, permissions, background-location behavior and real passenger/driver journeys remain unverified.
- These results validate the exact development-branch commit only. They do not prove a full Supabase migration-chain replay, production deployment readiness, legal operating approval, live dispatch readiness, or live payment/payout readiness.
- PR #136 remains open, draft and unmerged. No production deployment, production database/storage change, live payment, payout, market activation or dispatch was performed.


## Paystack provider-event execution boundary regression — 31 December 2026

- Added assertions to `supabase/tests/trip_earnings_payout_ledger_idempotency_test.sql` that `anon` and `authenticated` lack EXECUTE on `public.record_paystack_driver_transfer_event`, while `service_role` retains it.
- Added negative calls under anonymous and authenticated JWT role claims; both must raise insufficient privilege and leave the payout transfer unchanged before the trusted service-role success path is exercised.
- Commit: `c122d60a83bef6ae3e71b6ae75a7a1e5ffeac737`.
- Pull-request CI completed **27/27 successful, zero failures**. The non-waivable service-safety PostgreSQL job passed, including payout ledger RLS/MFA, payout transfer state-machine, and trip-earnings payout idempotency/reversal tests. The dedicated driver payout settlement regression also passed.
- Android debug APK build, packaged APK smoke test and artifact upload passed; emulator install/launch was skipped. Physical-device testing remains outstanding.
- This is development-branch test evidence only; no production database, storage, deployment, payment or dispatch changes were made. PR #136 remains draft and unmerged.

## Correction — financial RLS owner and FORCE RLS assessment — 31 December 2026

A fresh read-only query of the linked production role/catalog metadata corrects the earlier explanation of the FORCE RLS concern:

- The postgres role is **not** a superuser, but it has **BYPASSRLS = true**. The service_role also has **BYPASSRLS = true**. anon and authenticated have neither superuser nor BYPASSRLS privileges.
- All six audited financial tables remain owned by postgres, have RLS enabled, and currently have FORCE RLS disabled.
- The reviewed SECURITY DEFINER payout functions are owned by postgres, whose explicit BYPASSRLS attribute means those functions already execute with an RLS-bypass role. PostgreSQL's BYPASSRLS privilege is not neutralized by FORCE ROW LEVEL SECURITY. Therefore the earlier statement that FORCE RLS would necessarily subject these existing postgres-owned functions to table policies was too broad and is withdrawn.
- This does **not** justify enabling FORCE RLS. On the current ownership/role facts it would not constrain the existing postgres SECURITY DEFINER execution path or service_role. The remaining question is whether FORCE RLS adds any meaningful protection for future ownership/role changes, and whether it causes any other side effects. Keep the current branch unchanged until an isolated role/ownership matrix establishes that value.
- Continue to enforce explicit authorization inside every SECURITY DEFINER function: active TIMOVO session, admin membership and AAL2 for administrative RPCs; explicit service_role-only execution for provider event recording. RLS bypass is a privileged execution boundary, not a substitute for function-level authorization.
- This was read-only catalog inspection only. No production role, table, policy, function, grant, migration, payment, payout or dispatch state was changed.

### Latest verified CI — commit 84d518e9b8d2834464fc3f6dcc8798006182f1e9 (31 December 2026)
- All 27 pull-request workflow runs completed successfully; zero failures and zero pending runs.
- Core non-waivable service safety controls passed, including driver online document revalidation, payout ledger idempotency/reversal, financial RLS/MFA, refund audit/recovery, and service-area evidence regressions.
- The payout-ledger disposable fixture now mirrors the production Supabase `service_role` BYPASSRLS attribute and explicitly probes its behavior. The privileged provider-event recorder remains unavailable to anon/authenticated claims; service-role-only execution and rejected-call no-mutation assertions passed in the core safety workflow.
- Trip-lifecycle security, single-session validation, inline JavaScript syntax, Android debug build, packaged APK smoke test, and APK artifact upload passed.
- Android emulator install/launch was skipped (opt-in input not enabled); physical-device installation, permissions, background-location behavior and full passenger/driver journeys remain unverified.
- This commit validates the development branch only. It does not establish full Supabase migration-chain replay, production readiness, or approval to deploy, merge, activate dispatch, or move live funds. PR #136 remains open, draft and unmerged.

## Migration inventory refresh — 31 December 2026
- Recounted the branch recursively against the live read-only Supabase migration registry after the Ekiti rider/VIO and service-area evidence additions: **258 branch SQL files**, **310 production records**, **191 normalized-name matches**, **67 unmatched filenames**.
- The 13 known duplicate-version groups still affect 31 files; no new collision prefix was introduced.
- The seven new unmatched files are the Ekiti riding-permit/VIO and private city/service evidence migrations listed in `docs/MIGRATION_RECONCILIATION_20261231.md`. They remain branch-only and unapplied to production.
- The detailed inventory was refreshed in commit `87a55c7cc7f02b1736fcace12d1487a485a52b1a`. This is read-only reconciliation, not a full migration replay or production release approval.

## Migration effect reconciliation progress — 31 December 2026
- Added `docs/MIGRATION_EFFECT_LEDGER_20261231.md` with evidence-backed comparisons for 9 of 67 unmatched branch migrations.
- Confirmed 310010 notification compliance gate absent from the live function; 310020 compliance-revocation/offline triggers absent; 310030 parcel pre-pickup licence/vehicle/service revalidation absent; 310040 active-session policy gaps remain on five driver financial tables (refund table already separately restrictive-session-gated).
- Confirmed 3122 is redundant/unattached because a live driver-offer service-area trigger already enforces the service/vehicle pair; 3123 is partial; 3124 already represented; 3125 must not be applied as written because it weakens the stricter live FairFare readiness RPC; 3126 closes a confirmed driver-set-fare payout snapshot/revalidation gap.
- **58 unmatched migrations remain unclassified.** No production schema, migration history, records, Storage, payments, payouts or dispatch state was changed. These are read-only catalog/function comparisons and branch-documentation updates only.

## Migration effect reconciliation — third batch
- Classified seven Ekiti/parcel migrations against live helper functions, CHECK constraints, attached triggers, admin RPCs, compliance writer and Storage bucket inventory; see `docs/MIGRATION_EFFECT_LEDGER_20261231.md`.
- Confirmed Ekiti motorcycle riding permit and vehicle inspection document requirements are absent from live eligibility helpers and document type constraints.
- Confirmed parcel compliance writer still permits `not_required` for legal-authority/local-permit checks; private documentary evidence table and Storage bucket are absent.
- Identified one unattached supersession helper in the vehicle write-guard migration; do not rely on it as an active trigger.
- **16/67 unmatched migrations classified; 51 remain.** Production remains unchanged. All seven migrations require coordinated dependency/replay testing before any release.

## Migration effect reconciliation — fourth batch
- Classified six service-expiry, driver-online, trip-start and safety-document serialization migrations against live functions and trigger inventory.
- Confirmed service-compliance expiry checks are absent from both live write and dispatch snapshot paths; trip-start recheck and safety-document serialization triggers are absent.
- Driver online eligibility is already mostly enforced in production; the branch migration is not counted as a wholly missing effect. Vehicle supersession is already enforced in the admin RPC, with the branch adding a direct-update trigger guard.
- **22/67 unmatched migrations classified; 45 remain.** All inspection was read-only; production unchanged.

## Migration effect reconciliation — fifth batch
- Classified five parcel lifecycle/booking migrations against production private tables/functions, migration registry and Storage policies; see `docs/MIGRATION_EFFECT_LEDGER_20261231.md`.
- Parcel tracking, crypto-backed delivery PIN generation, five-attempt lockout and unrecorded evidence cleanup are already present; do not replay the older random-PIN implementation or duplicate the delete policy.
- Confirmed a live booking gate gap: `customer_create_motorcycle_parcel_booking` and `validate_new_booking()` do not check motorcycle-parcel service-area compliance at request creation. This must be coordinated with non-waivable legal/local-permit checks and evidence-backed approvals.
- **27/67 unmatched migrations classified; 40 remain.** Production unchanged.

## Migration effect reconciliation — sixth batch
- Classified seven refund/payout integrity migrations against live RPC definitions, table columns, constraints, triggers and RLS.
- Refund read access and active-session checks are already present; append-only refund audit is absent.
- Payout transition trigger and recipient-code snapshot are absent. The existing trip-earnings snapshot CHECK is incomplete because several required fields remain nullable and the CHECK lacks explicit non-NULL tests.
- Live payout claim does not transactionally revalidate booking/payment/refund/accepted-offer/FairFare/compensation state. Refund claim lock order is request → payment, not the common booking → payment → refund order.
- **34/67 unmatched migrations classified; 33 remain.** No production changes.

## Migration effect reconciliation — seventh batch
- Classified eight dispatch/session/refund-replay migrations against live function bodies, trigger inventory and EXECUTE privileges.
- Confirmed scheduler reminder SECURITY DEFINER routine is executable by PUBLIC/anon/authenticated; route quota lacks active-session check.
- Confirmed driver online, passenger nearby discovery and booking notifications lack service-compliance gating; offer withdrawal on market revocation and driver-document invalidation is absent.
- Existing driver-offer service-area trigger already enforces service mode and compliance with a booking-row lock; do not add duplicate trigger.
- Refund claim still lacks fail-closed handling of existing Paystack refund identity; must be coordinated with booking → payment → refund lock ordering.
- **42/67 unmatched migrations classified; 25 remain.** Production unchanged.

## Migration effect reconciliation — eighth batch
- Classified eight recruitment/admin/availability migrations against live city rows, function definitions, RLS policies, grants, triggers and indexes.
- Confirmed existing protections: vehicle-detail edits use a driver→vehicle locked RPC and direct UPDATE is revoked; one-active-trip unique index exists; internal licence/document helpers are not executable by client roles; busy drivers are excluded from nearby matching; driver-offline trigger clears presence and withdraws pending offers with deduplicated notices.
- University-town dataset has 233 Nigerian city rows (31 active); row-level seed parity remains unverified, and recruitment-only additions must stay inactive.
- **Critical policy finding:** permissive admin driver UPDATE policies combine with OR. The separate AAL2 policy does not constrain the broader admin membership policy. A restrictive AAL2 gate or corrected broad policy is required, with admin AAL1/AAL2 regression tests.
- **50/67 unmatched migrations classified; 17 remain.** Production unchanged.

## Migration effect reconciliation — ninth batch
- Classified eight passenger-approval, no-show dispute, advanced-platform, RLS optimization and market-readiness migrations.
- Passenger vehicle approval, evidence-based no-show disputes and advanced platform foundations are not deployed; do not expose as live features.
- Ado-Ekiti motorcycle pilot readiness scoping is already present; detailed per-market driver/vehicle readiness fields are absent.
- **Critical compliance gap:** live snapshot and admin writer allow `not_required` for all eight controls, including core safety controls. Correct both together; motorcycle-parcel legal authority and local permits must also remain non-waivable.
- Direct payout-ledger admin SELECT is membership-only without AAL2 or active-session requirement; correct the existing policy, not merely add another permissive policy.
- **58/67 unmatched migrations classified; 9 remain.** Production unchanged.

## Migration effect reconciliation — complete inventory
- Classified the final nine unmatched migrations covering financial direct reads, payout-recipient grants, passenger offer summaries, stale presence cleanup and trip-share quota concurrency.
- Confirmed remaining live gaps: direct financial read policies lack active-session/MFA coverage; payout-recipient TRUNCATE/REFERENCES/TRIGGER grants remain; passenger offer summaries do not recheck service compliance; scheduled stale-presence cleanup is absent; trip-share quota has no per-passenger serialization.
- **67/67 unmatched branch migration files classified.** This does not mean all 67 should be replayed: classifications distinguish already-present, stronger/superseded, partial, missing and deferred features. Full details are in `docs/MIGRATION_EFFECT_LEDGER_20261231.md`.
- Production schema, data, grants, cron, payments, payouts and dispatch were not changed.

## Admin driver-update MFA correction — branch-only
- Corrected the permissive-policy OR-composition gap with `20270101000100_enforce_aal2_for_admin_driver_updates.sql`, adding a restrictive UPDATE policy requiring AAL2 and an active TIMOVO session for admin users.
- Added `supabase/tests/admin_driver_update_aal2_rls_test.sql`: admin AAL1 denied, admin AAL2+active session allowed, ordinary driver AAL1 self-update preserved, admin AAL2+inactive session denied.
- Wired the fixture into core service-controls CI and the migration into the curated schema replay after session-security migrations.
- **CI pending.** Branch-only; no production policy, migration or data changed.

## Financial direct-read policy composition correction — branch-only
- Added `20270101000200_enforce_financial_read_restrictions.sql`: restrictive SELECT policies across payout ledger, payout transfers, payout recipients, payment disputes, cancellation compensation and refund requests.
- The restrictive policy requires an active TIMOVO session and requires AAL2 whenever the caller is an administrator. It is ANDed with existing permissive policies, preventing a broad admin policy from bypassing the MFA/session boundary.
- Added `supabase/tests/financial_read_restrictions_test.sql` covering broad permissive admin policies, admin AAL1 denial, admin AAL2 access, ordinary owner AAL1 access, and inactive-session denial across all six tables.
- Added the fixture to core service-controls CI and the migration to the curated schema-replay sequence.
- **CI pending.** Branch-only; production policies and data unchanged.


## Final release gate register — 1 January 2027
- Added `docs/TIMOVO_FINAL_RELEASE_GATE_REGISTER_20270101.md` as the single consolidated register separating passing branch-side CI from migration replay, physical Android, isolated staging, regulatory, operational, payment-provider and production release gates.
- Verified the three previously pending workflows on commit `e4b2365bbc93214e7e5d219510966473eca2c0a6`: single-session/inline JavaScript, support triage security and syntax/safety. All completed successfully. The PR head therefore has 27/27 successful PR workflows and zero failures.
- The custom schema replay workflow is separate from those 27 checks and uses a curated migration list plus a schema-only baseline. It is not evidence of a complete replay of all branch migrations. Duplicate migration-version groups still require controlled repair and isolated full-chain validation.
- Android debug APK compilation and packaged APK smoke test passed. Emulator install/launch was skipped because `run_emulator=true` was not enabled; physical-device acceptance remains outstanding.
- Branch-side targeted migrations/tests for driver-set fares, service compliance/evidence, Ekiti permit/VIO, dispatch, refund identity, financial RLS/MFA, trip lifecycle and support have passing CI coverage. These are not production deployments or real-world operating approvals.
- PR #136 remains open, draft and unmerged. No production deployment, production database mutation, live dispatch, charge, refund or payout was performed.
- **Release decision: NOT READY FOR PUBLIC OPERATIONS** until R0–R6 in the final release gate register are evidenced and the user explicitly authorizes any production release.


## Live Supabase security-advisor recheck — 1 January 2027
- Fresh read-only production advisor scan: security check completed with zero critical-severity findings.
- Current warnings: 80 authenticated-executable SECURITY DEFINER functions requiring per-function role/session/MFA/ownership review; one intentionally public trip-share token resolver requiring ongoing entropy/hash/expiry/revocation/active-trip verification; leaked-password protection disabled in Auth.
- Do not blanket-revoke function grants or switch to SECURITY INVOKER without reviewing each application call path. Leaked-password protection remains an account-level hardening follow-up; no setting was changed.
- This is not a penetration test or release approval. Branch-only restrictive AAL2/session policy migrations remain undeployed. No production schema, policy, grant, Auth setting, data or deployment changed.
- **R6 remains open.**


### Initial SECURITY DEFINER review — 1 January 2027
- Read-only review of five high-impact admin functions: all five had empty search_path, active-session enforcement, admin-role checks and AAL2 enforcement (directly or through shared admin-MFA assertion); payout/refund/compensation functions also used row locks or conditional claims.
- Reviewed the public trip-share resolver: strict 64-hex token shape, SHA-256 hash lookup, revoked/expired/ended-trip rejection, empty search_path, and fresh-location-only output. Anonymous execution is intentional for shared trip links.
- This is a sample, not full clearance: 75 of the 80 authenticated-executable SECURITY DEFINER warnings remain to be individually reviewed. R6 stays open.


## Live production gate comparison — 1 January 2027
- Read-only production function review found live parcel request creation, driver online status and nearby-driver discovery check active city rows but do not themselves enforce city + service-mode compliance approval. Branch forward migrations `20261230150000`, `20261230160000`, and `20261230170000` add the missing fail-closed parcel, online and discovery checks; related offer/assignment/withdrawal migrations add further dispatch guards.
- Live payout candidate/preparation functions still accept legacy passenger/driver counterfare columns. Live offer acceptance currently selects only the driver's original offer; branch migration `20261231260000_reconcile_driver_set_fare_payouts.sql` requires exact original driver-offer fare during payout preparation and transfer claim.
- Treat these as production-vs-branch differences and release blockers, not permission to apply migrations to production. Full isolated replay and end-to-end verification remain required. No production object or data changed.


## Admin compliance-evidence and account-privacy review — 1 January 2027
- Read-only review of trip-share, trusted-contact, pickup-code, parcel-status and customer-support functions found account/session/booking scoping; trip-share tokens are random 256-bit values with SHA-256-only storage, duration limits and prior-link revocation; trusted contacts are account-scoped, capped at five and protected against concurrent cap bypass.
- Reviewed driver application/document/vehicle decision functions require active session, admin identity and MFA, with row locks and current/latest-document checks.
- New live-vs-branch gap: live `admin_upsert_service_area_compliance` accepts approved/not_required status with free-text notes but does not require independently verified evidence tied to the city/service/check. Branch migration `20261231330000` adds verified evidence workflow and prevents self-approval; `20261231320000` prevents not_required for core controls and parcel legal/local-permit requirements. Not verified deployed to production.
- No production mutation. Read-only review is partial; R0/R2/R6 remain open.


## Paystack payment/refund/payout review — 1 January 2027
- Live service-role-only Paystack reconciliation routines are restricted in EXECUTE ACL to postgres/service_role; reviewed admin refund and payout workflows require active session, admin identity and AAL2 with row locking/conditional claims.
- Payment-success reconciliation checks booking/payer ownership and queues (but does not submit) a refund when payment arrives after cancellation. Refund aggregate reconciliation locks the payment row, rejects over-refunds, ignores stale observations and rejects conflicting totals at the same timestamp. Payout transfer recording verifies the completed booking/payment snapshot before writing the driver payout ledger and records reversals.
- Live payout candidate/preparation functions still accept fare matches against legacy counteroffer columns. Branch migration `20261231260000_reconcile_driver_set_fare_payouts.sql` requires exact original driver `offered_fare`; not verified deployed. Candidate listing should align with the same strict rule.
- Incoming webhook raw-body signature verification, event dedupe, provider amount/currency/reference validation, Cloudflare/Edge implementation and Paystack sandbox end-to-end tests remain unverified. No production mutation or money movement. R0/R2/R5/R6 remain open.


## Paystack webhook signature downgrade hardening — 1 January 2027
- Fixed branch handler and shared verifier: when `Paystack-Signature` is present, missing `PAYSTACK_WEBHOOK_SECRET` now fails closed; legacy `x-paystack-signature` is accepted only when the modern header is absent.
- Added regression tests for modern-header downgrade rejection and legacy-only compatibility. Commits: `bcec2738`, `1af012da`, `605a1119`.
- No GitHub Actions workflow run was returned for the new test commit in push or PR event queries. Tests are added but not yet CI-verified. No deployment or production secret/configuration change.
- Persistent event ID dedupe, concurrent refund transition atomicity, request bounds, provider retry behavior and isolated Edge Runtime tests remain open. R0/R2/R5/R6 remain open.


## Paystack refund webhook concurrency and payload bounds — 1 January 2027

The refund handler previously read a request status, checked the transition in application code, then updated by request ID while excluding only `processed`. Concurrent out-of-order notifications could therefore race between the read and write. The branch now performs a compare-and-set update constrained by both refund request ID and the exact previously-read status. If the conditional update loses, it re-reads the row and classifies a duplicate/stale event as safely ignored, a valid forward transition as retryable (409), and read failure as retryable (503). Added a pure regression test for duplicate/stale/forward concurrent outcomes.

The webhook body is now streamed with a 1 MiB hard cap; declared oversized bodies are rejected and streamed bodies exceeding the cap are cancelled with HTTP 413 before signature verification/JSON parsing. Content-length decimal validation is corrected. This limits memory exposure from oversized webhook requests.

Commits: compare-and-set handler `d9241b12`; bounded-body handler `ec4b4511`; transition helper `6a001c3a`; regression tests `f05015cf`; integrated handler `3680a2d8` (current code head at review time). GitHub Actions returned no push or pull-request workflow runs for the integrated handler commit, so the new tests and runtime changes are not yet CI-verified. No deployment or production database change occurred.

Still open: durable Paystack event-ID receipt/deduplication, isolated Edge Runtime execution, verified Paystack test-mode webhook delivery/retry, and review of transfer-event out-of-order transitions. State-based refund idempotency and compare-and-set now reduce race risk but are not a substitute for durable event receipt storage. R0/R2/R5/R6 remain open.


## Paystack transfer webhook ordering review — 1 January 2027

Read the branch transfer webhook path together with `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`, `20261229120000_guard_payout_transfer_status_transitions.sql`, and `supabase/tests/payout_transfer_state_machine_test.sql`. Positive branch controls: the webhook verifies transfer reference, status, amount, currency, recipient snapshot and provider environment against Paystack before calling the service-role RPC; the RPC locks the transfer row `FOR UPDATE`, checks the database transition state machine, ignores stale/invalid late transitions, and uses existing payout-ledger/reversal records to make successful/reversed trip-earnings handling idempotent. The state-machine test covers valid progression and rejection of delayed events reopening failed/reversed/rejected transfers. These are branch-side controls and tests; full migration-chain/staging execution remains unverified.

Remaining gap: webhook handler does not persist a durable Paystack event-ID inbox/receipt with processing outcome. Transfer safety currently depends on provider verification plus transfer-row state machine and ledger/reversal idempotency. A durable inbox needs a transactional claim/complete/retry design so a transient failure is not permanently marked processed. Do not simply insert-and-ignore event IDs before business reconciliation. R0/R2/R5/R6 remain open.

## Paystack webhook verification and event concurrency — 1 January 2027

- [x] Wire `supabase/functions/paystack-webhook/index.ts` to the shared `verifyPaystackSignature` helper so the code exercised by helper regression tests is the code used by the Edge Function handler.
- [x] Preserve fail-closed modern-header behavior when the dedicated webhook secret is absent; preserve legacy HMAC only when the modern header is absent.
- [x] Confirm refund webhook status updates use compare-and-set and re-read after concurrent update conflicts; confirm transfer-event RPC uses row locking and duplicate ledger/reversal guards.
- [ ] Add a durable provider-event-ID inbox/deduplication record if the Paystack event contract supplies a stable unique ID and the schema can enforce atomic claim/processing safely.
- [ ] Run and verify CI for commit `8f7044266a14db7a9ec92c363c078d13807e6ede`.
- [ ] Verify real Paystack test-mode webhook delivery, retry schedule, duplicate delivery and out-of-order events in isolated staging. No such end-to-end delivery is evidenced yet.

No production database, Edge Function, Cloudflare deployment, Paystack settings, payment, refund or payout was changed.


## Driver payment-dispute concurrency guard — 1 January 2027

- [x] Read-only production review confirmed no current duplicate active disputes and identified missing database uniqueness enforcement.
- [x] Added branch migration `20270101000300_prevent_duplicate_active_driver_payment_disputes.sql`: fail-safe historical duplicate check, partial unique active-dispute index, booking row lock, and friendly unique-violation handling.
- [x] Extended the driver dispute regression script and wired the new migration into the custom isolated schema replay workflow.
- [ ] Await latest PR CI and full schema replay; no production migration has been applied.


## Trip completion, trusted contacts, trip sharing and reputation RPC review — 1 January 2027

Inspected eight further production public SECURITY DEFINER RPCs: driver trip-status update, driver vehicle-detail update, FairFare route quota consumption (standard and motorcycle), own trip-rating summary, own trip-share status, own trusted-contact list and public trip-share resolution. Together with the earlier batches, **53 of 86** authenticated-executable SECURITY DEFINER functions have now been individually reviewed; **33 remain**. All eight have explicit function-level search_path settings.

Positive findings: trip status updates lock the booking, enforce the accepted → arrived → in-progress → completed sequence, recheck current driver approval/licence and exact vehicle documents before trip start, and verify a passenger-specific six-digit pickup code with a five-attempt/15-minute lockout. Vehicle detail changes lock the driver and vehicle, require ownership, validate fields and reject edits during active trips. Route quota functions use atomic upsert/update counters. Trip-share status and trusted-contact reads are scoped to the authenticated owner. Public trip-share lookup accepts only a 64-character lowercase hexadecimal token, hashes it before lookup, rejects revoked/expired/ended trips, and returns location only when its timestamp is fresh (not older than 120 seconds and not more than 30 seconds in the future).

Two product-trust gaps need correction before release:

- Live `get_trip_counterpart_profile` and `customer_get_assigned_driver_details` set the driver's `verified`/ `verified_driver` flag from `verification_status='approved'` without also requiring a current driver licence. Other dispatch and trip-start controls do check licence validity, but the passenger-facing badge can remain green after licence expiry. Add `driver_has_current_license(driver_id)` to the displayed verification predicate while preserving trip-partner details and showing the verification flag as false when evidence is no longer current.
- Live `driver_update_trip_status` completes a trip when the driver supplies the literal `COMPLETE`; this is not an independent passenger confirmation. The driver must attest to safe arrival, but this should not be described as passenger-confirmed completion. Consider a separate passenger confirmation/exception flow in staging.

No production changes were made. R0/R2/R6 remain open.


## Passenger-facing driver verification badge correction — 1 January 2027

The production review found that two passenger-facing RPCs used the driver's approved review status alone for the verified badge, even though current licence validity is enforced separately before trip start and dispatch. Development-branch migration `20270101000400_align_passenger_driver_verification_badges.sql` now requires both approved driver status and `public.driver_has_current_license(driver_id)` before returning a verified flag. Assigned trip-partner details remain visible; only the verification label changes when licence evidence is no longer current. The trip-lifecycle static regression checks now assert this predicate, and the isolated schema replay workflow applies the migration after the duplicate-dispute guard. Branch-only; no production change.


## Scheduled reminder function permission review — 1 January 2027

Read-only production catalog inspection found `private.notify_scheduled_booking_participants()` inherits the default PUBLIC EXECUTE grant; `anon` and `authenticated` therefore both have EXECUTE privilege. The function is intended to be invoked by the active pg_cron job `timovo-scheduled-trip-participant-reminders` (every minute), not by client roles. Its own advisory lock and idempotent inserts reduce repeated work but do not justify client execution. The branch already contains corrective migration `20261230130000_restrict_scheduled_booking_reminder_function_execute.sql`, which revokes EXECUTE from PUBLIC, anon and authenticated while leaving the database scheduler owner able to invoke it. Production has not received that migration. The custom isolated schema-replay workflow now explicitly applies this existing branch migration after restoring the production schema snapshot. No production grant or cron setting was changed.


## Authenticated-executable SECURITY DEFINER inventory completed — 1 January 2027

Completed a read-only source review of all **86 of 86** functions returned by the production catalog query for SECURITY DEFINER routines in `public` and `private` executable by `authenticated`. The query also found that all 86 have explicit function-level `search_path` settings (70 empty, 16 pinned to `pg_catalog`). This is an inventory and source review, not a penetration test, exhaustive proof of every authorization path, or independent audit. The catalog total differs from the earlier Supabase advisor's 80-function warning count because the two checks use different collection methods; do not conflate the totals.

The final consent routine, `timovo_set_marketing_consent(boolean)`, requires an active TIMOVO session, a non-null authenticated user, and updates only that user's existing consent row; it rejects accounts with no recorded signup consent. The other communication-preference and trusted-contact export paths reviewed in the preceding batch are likewise scoped to the caller.

**Source inventory complete; remediation and release proof are not complete.** Outstanding findings include: client-role EXECUTE on the scheduled reminder routine in production (branch revocation migration exists but is not deployed); small-cohort FairFare sample-count and demand-pulse differencing; passenger-facing driver verification badges that ignore current licence expiry (branch correction added); active driver payment-dispute race (branch unique-index/row-lock migration added); and previously documented live-vs-branch compliance, evidence and payout-fare gaps. Full isolated migration replay, staging E2E, physical Android acceptance, Paystack sandbox validation, regulatory clearance and operational capacity remain release blockers. No production database object or data was changed in this review.


## FairFare and demand aggregate privacy hardening — 1 January 2027

The read-only review found two aggregate-disclosure paths: both FairFare guide RPCs returned exact route sample counts below the ten-trip availability threshold, and the driver demand pulse exposed the exact total alongside independently suppressed category counts, allowing subtraction to infer a hidden category with fewer than three requests.

Development branch migration `20270101000500_minimize_route_and_demand_aggregate_disclosure.sql` now returns a null FairFare sample count below ten while keeping all fare quantiles unavailable; the passenger UI explains the ten-trip minimum without displaying the exact low count. Driver demand exact counts are now shown only when car rides and motorcycle parcels each meet the threshold and the residual other-service bucket is either zero or also meets the threshold. The broad demand level remains a coarse band. Added `scripts/test_fairfare_aggregate_privacy.mjs`, wired it into FairFare CI, and included the migration in the custom isolated schema replay. Branch-only; no production functions or data were changed.

## Completed function inventory status

The direct production catalog inventory of authenticated-executable SECURITY DEFINER functions remains **86**, and all 86 have now been individually inspected at source level. All 86 have explicit function-level `search_path` settings (70 empty and 16 pinned to `pg_catalog`). This does not mean all findings are fixed or that the functions have passed runtime/penetration testing. The remaining release work is to validate the branch migrations in isolated schema replay, run staging authorization and journey tests, and resolve the documented production-vs-branch gaps. No production database mutation has occurred.


## Consent, trusted-contact, trip-review and safety-report RPC review — 1 January 2027

Inspected a further eight authenticated-executable production public SECURITY DEFINER functions: trusted-contact save, trip review submission, trip safety report submission, existing-account legal consent, trusted-contact export, communication-preference save, marketing-consent update and session-active assertion. The individually reviewed sample is now **61 of 86** authenticated-executable SECURITY DEFINER functions; **25 remain**. All eight have explicit function-level search_path settings.

Positive findings: trusted-contact writes validate E.164 phone format/name/relationship, use a per-user advisory transaction lock and enforce a five-contact cap while upserting by user+phone. Trip reviews require a completed booking, participant ownership, 1–5 rating, bounded comment and one-review-per-booking/reviewer uniqueness. Safety reports are limited to trip participants, validate descriptions, rate-limit to five reports per reporter per hour, and preserve an immediate-danger flag; the response explicitly directs immediate danger to emergency services (112). Existing-account consent pins accepted terms/privacy document versions and requires explicit age/terms confirmations. Contact export/read/write remains scoped to the authenticated owner. Marketing preferences are stored separately from legal consent and are not automatically opted in by accepting account terms.

No cross-account read/write issue was identified in these eight function bodies. The safety-report endpoint records an incident; it does not itself provide a staffed emergency response, dispatch police/ambulance or guarantee live support. This must remain clear in product copy and operations procedures. No production changes were made. R0/R2/R6 remain open.


## Supabase Storage bucket and object-policy review — 1 January 2027

Read-only inspection covered all five production Storage buckets and the `storage.objects` RLS policy set. Four buckets are private: driver documents (10 MiB; PDF/HEIC/HEIF/JPEG/PNG), vehicle documents (10 MiB; same types), parcel-delivery evidence (5 MiB; JPEG/PNG/WebP/HEIC) and trip voice notes (5 MiB; audio-only MIME allowlist). The profile-photo bucket is intentionally public (5 MiB; JPEG/PNG/WebP).

Positive findings: driver and vehicle documents are private, owner-scoped for driver reads, and administrator reads require AAL2 plus an active TIMOVO session. Drivers may delete only their own unrecorded uploads; recorded verification evidence cannot be removed through that policy. Vehicle-document uploads additionally validate the path's driver and vehicle ownership/vehicle-arrangement evidence through the private helper. Parcel evidence is private; only assigned non-admin drivers can upload while an express trip is active, participants can read only evidence recorded against their shared booking, and admin reads require MFA. Voice-note uploads are limited to active trip participants and the authenticated-session restrictive policy applies to all authenticated object operations. Profile-photo writes/updates/deletes are owner-folder scoped; public reads are intentional.

No broad cross-user document read/write policy was identified in this pass. This is policy-source inspection, not an object-level adversarial test or MIME-content validation test. No bucket settings, Storage policies, objects or files were changed.


## Remaining administrative workflow RPC review — 1 January 2027

Inspected six further production administrative SECURITY DEFINER RPCs: driver-cancellation review, driver-payment-dispute review, trip-safety-report review, service-city activation/deactivation, support-case triage and service-area compliance upsert. The individually reviewed sample is now **67 of 86** authenticated-executable SECURITY DEFINER functions; **19 remain**. All six have explicit function-level search_path settings.

Positive findings: all six require an active TIMOVO session and administrator MFA/AAL2, directly or via the shared assertion. Driver cancellation decisions use a conditional update limited to pending/needs-information states. Payment-dispute decisions lock the dispute and only mark a driver-paid resolution when a matching successful payout ledger record exists. Safety-report review locks the report and notifies the reporter when status changes. City deactivation also takes matching drivers offline. Support triage locks the open case, writes a private internal note and creates a corresponding audit event.

Two material controls remain open:

- Live `admin_upsert_service_area_compliance` still treats free-text notes as evidence for `approved` and permits `not_required` for all eight controls. This is not independently verified evidence. The branch evidence workflow and explicit parcel compliance migrations are the required correction; do not activate services from the live free-text status alone.
- Live `admin_review_trip_safety_report` locks and updates the report and notifies the reporter, but this function body does not append a dedicated immutable status-transition audit event or enforce a one-way review state machine. Add explicit transition rules and an append-only audit event in branch staging, preserving authorized re-review if policy requires it.

No production changes were made. R0/R2/R6 remain open.


## Deployed Paystack webhook drift check — 1 January 2027

Read the live Supabase Edge Function inventory and fetched deployed `paystack-webhook` source (active version **21**, `verify_jwt=false`, expected for a provider webhook authenticated by Paystack signature rather than a Supabase user JWT). The deployed version still contains the older inline HMAC verifier and reads the request body with unbounded `req.arrayBuffer()`. If a modern `Paystack-Signature` header is present but `PAYSTACK_WEBHOOK_SECRET` is absent, its `else if (legacySignature)` branch can fall back to the legacy signature; the deployed code also has no 1 MiB body cap.

The development branch has the corrective implementation: a 1 MiB streamed body limit, explicit 503 when a modern signature header is present without its dedicated secret, and shared `verifyPaystackSignature` logic that permits legacy HMAC only when the modern header is absent. The deployed function has **not** yet been updated to that branch code. Do not claim the branch webhook correction is active in production; do not enable live payments or payouts until an approved deployment, configured webhook secret, Paystack test-mode delivery/retry tests and full reconciliation checks are complete. No Edge Function was deployed or changed in this review.


## RLS, storage and scheduled-notification helper review — 1 January 2027

Inspected six further authenticated-executable SECURITY DEFINER helpers: scheduled booking participant reminders, booking visibility, driver-offer visibility, vehicle visibility, active-session validation and own-vehicle-document storage upload authorization. The individually reviewed sample is now **73 of 86** functions; **13 remain**.

Positive findings: booking visibility checks participant ownership, MFA for admins, driver approval, availability, current licence, active Nigerian service city, approved vehicle and current vehicle documents. Offer and vehicle visibility helpers scope access to the assigned driver, owning passenger, or MFA administrator; vehicle access for a passenger is limited to a pending offer on that passenger's pending booking. The storage helper requires the authenticated user's own folder and vehicle ID, ownership, a valid ownership/partner/rental arrangement and supporting partner/rental details, while excluding admin accounts. Session validation binds the JWT session ID to the authenticated user's live Auth session. Scheduled reminders use a nonblocking advisory lock, idempotent notification keys and only accepted/arrived scheduled bookings.

A further production-vs-branch privilege gap was confirmed: live `private.notify_scheduled_booking_participants()` still has the default function ACL, which grants EXECUTE to PUBLIC (therefore anon and authenticated). Its cron job runs as postgres, so client EXECUTE is unnecessary. Branch migration `20261230130000_restrict_scheduled_booking_reminder_function_execute.sql` revokes the default grant, but it is not verified deployed. The private schema is not assumed to be PostgREST-exposed; this is a least-privilege SQL grant finding, not proof of a public HTTP endpoint.

A second RLS gap was confirmed: live `private.timovo_can_view_booking(uuid)` allows an otherwise eligible driver to SELECT a pending booking in an active city without checking the exact service-mode compliance approval or matching the approved vehicle category to the requested service. The offer trigger and final assignment guards separately block unsupported offers/assignments, but the pending request is still visible too early. Branch migration `20270101000600_gate_pending_booking_visibility_on_service_compliance.sql` now adds fail-closed `ride/car → car_ride` and `express/motorcycle → motorcycle_parcel` matching, current documents, and service-area approval inside the RLS helper. The dispatch service-area regression and isolated schema replay now include this migration. It is branch-only pending CI and isolated replay; no production change was made.

No production schema, grants, scheduler jobs, data, dispatch or deployments were changed. R0/R2/R6 remain open.


## Deployed payout Edge Function release-lock review — 1 January 2027

Read the deployed Supabase `admin-initiate-driver-payout` (active v3) and `admin-finalize-driver-payout` (active v1) source. Both require a valid Supabase JWT and active session; the database claim/queue path requires administrator MFA and transfer/recipient/payment snapshots are rechecked. However, neither deployed endpoint checks an explicit live-payout release switch before calling Paystack's transfer or OTP-finalization APIs. A live secret could therefore be used by an authorized administrator before TIMOVO's separate launch approval flag is enabled.

The branch now fails closed for live secrets unless **both** `PAYSTACK_ALLOW_LIVE_PAYMENTS=true` and `PAYSTACK_ALLOW_LIVE_PAYOUTS=true` are explicitly set, with an additional Paystack key-prefix validation. This gate is applied to both transfer initiation and OTP finalization, and the payout safety regression checks assert both. The deployed Edge Functions have not been updated; no transfer was initiated and no provider setting was changed. Live payouts remain blocked as a release condition until approved deployment and sandbox/operational acceptance.


## Passenger offer, parcel status/claims and rewards/share RPC review — 1 January 2027

Inspected eight further production public SECURITY DEFINER RPCs: trip-counterpart reputation, passenger rewards summary, trip-share revocation, passenger driver-offer summary, parcel-delivery status, pickup-code retrieval, support-case listing and parcel-claim intake. The individually reviewed sample is now **81 of 86** authenticated-executable SECURITY DEFINER functions; **5 remain**. All eight have explicit function-level search_path settings.

Positive findings: counterpart reputation is limited to actual participants in assigned/completed trips. Rewards summary is passenger-only, scoped to the authenticated passenger's ledger and explicitly reports rewards as disabled/non-redeemable when the programme is off. Trip-share revocation only updates unrevoked tokens owned by the current passenger. Driver-offer summary returns limited profile/rating data and requires a pending offer on the passenger's own pending booking. Pickup-code retrieval is limited to the passenger after an approved driver and exact approved/current vehicle have arrived. Support-case listing scopes cases and messages to the owner. Parcel claims require an involved passenger/driver, express booking, valid delivery stage, bounded description, delivery-age limit and no existing open claim for that claimant/delivery.

A material product-trust gap was found in live `customer_get_driver_offer_summary`: its `dispatch_ready` and pending-offer visibility checks validated active city, driver licence, vehicle documents and GPS, but omitted the exact city/service-mode compliance predicate. A driver could therefore appear dispatch-ready after compliance was revoked, even though separate offer-insert and assignment controls block new/unsafe offers. Branch migration `20270101000700_gate_passenger_offer_summary_on_service_compliance.sql` now requires exact `ride/car → car_ride` or `express/motorcycle → motorcycle_parcel` matching, current licence/documents and active compliance before the passenger can retrieve the pending offer summary. It is included in static regression and isolated replay; branch-only pending CI.

No production changes were made. R0/R2/R6 remain open.


### Live refund-vs-payout gate comparison — 1 January 2027

A follow-up deployed-source comparison confirmed `admin-submit-trip-refund` v7 already validates the Paystack key prefix and requires `PAYSTACK_ALLOW_LIVE_PAYMENTS=true` before a live refund POST. In contrast, deployed `admin-initiate-driver-payout` v3 and `admin-finalize-driver-payout` v1 both lack either live-release flag while containing Paystack transfer POST calls. The branch correction therefore adds the missing independent payout gate to both payout endpoints; refund gating is already present. This confirms a specific production code gap, not whether a live secret is currently configured. No live money action was attempted.


## Final customer support intake review and inventory reconciliation — 1 January 2027

Inspected `customer_open_support_case(uuid,text,text,text)`: it requires an active session, blocks administrator accounts, validates category/subject/message lengths, permits a linked booking only when the caller is its passenger or assigned driver, creates the case and first message atomically, marks safety cases urgent, and notifies administrators. The function body contains no explicit per-user submission throttle; define and test an abuse-resilience policy before public launch.

**Inventory-count correction:** the direct catalog inventory includes 86 authenticated-executable SECURITY DEFINER functions across public/private schemas. Earlier incremental figures (such as 81/86) were batch estimates and overlapped with functions inspected in earlier reviews; they must not be treated as a certified final tally. A function-by-function evidence matrix and isolated runtime authorization tests are still required before calling the review complete. Structural search_path checks do not replace those tests.


## Deployed Edge Function inventory and money-path gates — 1 January 2027

Production currently lists **12 active Supabase Edge Functions**. Eleven require Supabase JWT verification; `paystack-webhook` alone has `verify_jwt=false`, which is expected for an external Paystack callback and must be protected by the provider signature. The deployed trip checkout, payment-status and admin refund functions all include `PAYSTACK_ALLOW_LIVE_PAYMENTS` checks and active-session validation. The deployed FairFare route/quote/context/motorcycle quote functions require JWT and active TIMOVO session validation.

The two payout functions are the exception: deployed `admin-initiate-driver-payout` v3 and `admin-finalize-driver-payout` v1 lack live-release environment checks despite containing Paystack transfer POST operations. Branch code now requires both the general live-payment approval flag and the dedicated `PAYSTACK_ALLOW_LIVE_PAYOUTS` flag for live-key transfer initiation and OTP finalization. The webhook source mismatch is documented separately. No Edge Function deployment or secret inspection/change was performed.


## Curated isolated schema replay passed — 1 January 2027

GitHub Actions run **53062250616** completed successfully on feature-branch commit `c1d8eb25833614281acf5e4d6cfc9f1e24f4abd1`. It confirmed the read-only production schema snapshot and Storage policy capture, started a disposable local Supabase stack, restored the schema-only baseline, replayed the curated feature migrations not already present in the live schema, applied the single-active-session controls, and passed the configured Auth/TOTP MFA/private Storage, passenger/driver booking, FairFare, trip-chat, public trip-share, motorcycle parcel PIN/evidence, safety-compliance and launch-readiness checks. The stack was stopped successfully.

Scope limitation: this is the custom curated feature replay, **not** a replay of every historical branch migration or proof that all 258 branch migration files can be replayed in canonical order. The run did not apply migrations to production. Later branch-only payout Edge Function live-lock changes are covered by their separate payout safety CI, which remains pending.


## Isolated schema replay workflow correction and executable gate assertions — 1 January 2027

- Added a disposable-database SQL assertion step that checks the actual replayed `private.timovo_can_view_booking(uuid)` and `public.customer_get_driver_offer_summary(uuid,uuid)` definitions contain exact `car_ride`/`motorcycle_parcel` compliance gates plus current driver licence and vehicle-document checks. It also verifies the passenger offer RPC is executable by authenticated users and not anonymous users.
- The first schema-replay workflow invocation after this addition failed before creating a job. Inspection found two duplicate top-level YAML `concurrency` keys in the workflow. Removed the duplicate and retained one non-cancelling per-PR/ref concurrency group. This is a workflow-definition correction; the corrected run is now queued and must still complete.
- Latest branch commit: `0b399d08a847de7022e853a1ecc44d40d7dca38e`. Current PR checks and the corrected schema-replay runs are queued; no new pass is claimed.
- No production database, grants, data, payment or deployment changed.


## Customer support intake abuse control — 1 January 2027

- Implemented branch-only database enforcement for a maximum of three new customer support cases per user per hour using an atomic private counter and a BEFORE INSERT trigger.
- Added regression coverage for quota boundary, rejection, private counter permissions and a fresh synthetic active session. Updated the support-triage workflow to run on the feature branch and execute the new test; added the migration to isolated schema replay.
- Commit chain: `34cbcb2`, `dfd0372`, `7d73577`, `fc076e0`, `86ff30b`, `9b992dc`.
- CI and replay remain unverified on this new head. Production remains unchanged.


## Latest isolated replay and PR reconciliation — 1 January 2027

- On exact branch head `21e349ae60d660c674b42f58cae10900d0c8ad49`, GitHub Actions push workflow run **53086420695** completed successfully. Its disposable Supabase replay passed every step: read-only production schema and Storage capture; disposable stack startup; schema-only restore; curated feature migration replay; single-active-session/RLS validation; expected-object and privilege assertions; passenger vehicle approval, profile persistence, no-show dispute, driver-location privacy, driver-set fare, local Auth/TOTP MFA/private Storage, trip/FairFare/chat, trip-share, motorcycle parcel evidence/PIN, safety-compliance and dispatch-readiness tests; clean stack shutdown.
- The dedicated safety-report review state-machine/private-audit regression also passed in workflow run **53086425792** on the same head. The Android debug build and packaged-APK smoke test passed in workflow run **53086425797**; no physical Android handset acceptance is claimed.
- The curated replay is **not** a canonical replay of all 258 historical branch migration files and does not resolve the 13 duplicate-version groups / 67 unmatched branch migration filenames. R0 historical migration reconciliation remains open.
- The pull-request-triggered duplicate schema-replay run (53086426089) was still reported in progress at the last inspection, even though the push-triggered replay for the exact same commit had fully passed. Its runner remained at disposable Supabase startup; its logs were unavailable. Do not count the PR check as completed until GitHub reports its terminal result.
- Latest PR check snapshot: 27 successful, zero failed, one in progress (custom schema replay). PR #136 remains open, draft and unmerged.
- External/physical gates remain open: physical Android acceptance, isolated staging user-journey E2E, CAC incorporation and legal/regulatory evidence, verified driver/vehicle and city/service operations, Paystack sandbox/webhook/refund/payout acceptance, and final production security/release/rollback approval.
- Production Cloudflare Pages, Supabase schema/data/grants, Edge Functions, payment settings and live operations remain unchanged. No merge, deployment, live dispatch or money movement occurred.


## Fresh PR checks and historical migration reconciliation — 1 January 2027

- Latest verified PR code/documentation head before this update: `dc439625da5dbfb8605738a43180562e884d9237`. All **28/28** PR workflows passed; zero failed; zero remained queued/in progress.
- The previously pending PR-triggered schema replay (run `53087212188`) completed successfully through schema-only baseline restore, curated feature migration replay, session-security controls, configured integration/security assertions and clean disposable stack shutdown.
- This is not a full historical migration replay. Fresh inventory: 267 branch SQL files; 310 production registry records; 191 normalized-name matches; 76 unmatched branch files; 249 unique prefixes; 13 duplicate-version groups / 31 files. Additionally, 119 production registry records have no same-named source file in this branch.
- All 31 duplicate-group files have baseline dispositions (28 normalized registry-name matches, three direct catalog/function-effect confirmations). The earlier 67 unmatched branch files have per-file classifications in the effect ledger; nine newer migrations have per-file dispositions in `docs/MIGRATION_HISTORY_RECONCILIATION_20270101.md`.
- Remaining R0: recover and verify missing historical SQL sources or approve a formal immutable schema baseline + forward-only migration manifest with source hashes, dependencies and explicit replay actions. Do not rewrite production history or bulk apply the 76 unmatched files.
- PR #136 remains open, draft and unmerged. Production remains unchanged. Physical Android acceptance, staging E2E, CAC/legal, driver/city operations, Paystack sandbox and independent production security/release gates remain open.


### Migration inventory artifacts — 1 January 2027

Created `docs/MIGRATION_BRANCH_INVENTORY_20270101.csv` (267 branch SQL rows) and `docs/MIGRATION_PRODUCTION_SOURCE_GAP_20270101.csv` (119 production registry entries without a same-named branch source). Git blob SHA-1 is recorded accurately; SHA-256 source hashes remain blank pending hashing exact source bytes. All replay dispositions remain HOLD or baseline-skip until source/effect/dependency review is approved. This is not yet an executable manifest and does not close R0.


### Final three historical migration dispositions — 1 January 2027

The inventory-to-ledger cross-check identified three older unmatched files not explicitly named in the earlier ledger batches. Read-only source/catalog review is now recorded in `docs/MIGRATION_EFFECT_LEDGER_20261231.md`: (1) the legacy fare-offer migration must **not** be applied because it would replace the production FairFare quote-bound flow with a weaker no-quote RPC; (2) pickup coordinate columns, range/pair constraint and pending-booking index already exist; (3) the trimmed 1–1000 trip-message constraint already exists. With these dispositions, all 67 older unmatched branch files are individually classified; the nine newer migrations are separately classified in the migration-history reconciliation. This is effect classification only, not a bulk replay authorization.


### Latest complete PR verification — 1 January 2027

The latest PR head `9f297e6be285d298712b07ac2fb6178d54714f48` has **28/28 checks successful** (zero failures, cancellations or unfinished checks). Custom schema replay run `53087978878` completed all configured tests and stopped the disposable local Supabase stack successfully. This is curated baseline-forward replay, not a full historical from-zero replay; R0 remains open for missing-source recovery or approved immutable baseline/forward manifest, source hashes and dependency evidence. Android package smoke passed, but no emulator or physical-device acceptance is claimed. PR #136 remains draft/unmerged; production remains untouched.
