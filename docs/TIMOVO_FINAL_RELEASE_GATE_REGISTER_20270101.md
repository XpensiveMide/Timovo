# TIMOVO final release gate register — 1 January 2027

This is the consolidated release decision register for PR #136. It separates branch-side engineering evidence from external, physical-device and operational proof. A green CI run is not a substitute for any of those proofs.

## Current engineering baseline

- PR: [#136](https://github.com/XpensiveMide/Timovo/pull/136), branch `product/complete-workspace-structure`, tested code head `3afdf8edde69c4248333ff1229970de7359e4876`; the corrected dispatch-arrangement migration is now included in the successful curated replay.
- Latest pull-request workflow inventory: **28 completed, 28 successful, zero failures**. The custom schema replay completed successfully after all baseline restore, selected feature migration, Auth/TOTP, Storage, RLS, passenger/driver, fare, parcel, compliance and dispatch checks passed; disposable stack shutdown also succeeded.
- The final three pending workflows were inspected individually and completed successfully: inline JavaScript/single-session validation, support-case triage security, and TIMOVO syntax/safety checks.
- The Android workflow compiled a debug APK, passed the packaged APK smoke test and uploaded the artifact. Its emulator install/launch step was skipped because the workflow input `run_emulator=true` was not enabled. No physical Android handset test has been evidenced.
- The 28 PR workflows do not include a complete Supabase migration-chain replay. The custom schema replay workflow is a separate workflow and is intentionally gated by the read-only `TIMOVO_SCHEMA_SOURCE_DB_URL` Actions secret; it restores a schema-only baseline and applies a curated feature set. Even a successful curated replay is not a full replay of all branch migrations.
- PR #136 remains open, draft and unmerged. Production Cloudflare Pages and production Supabase have not been changed by this work.

## Branch-side engineering controls covered by the current CI

The following are implemented on the branch and have passing targeted CI coverage on the reviewed head, but still require complete staging and release validation:

1. Driver-set final fare and no passenger bidding/counteroffers; fare consistency through payout preparation/claim.
2. Driver application, review feedback, rejection reason and activation-readiness controls.
3. Trip lifecycle and access/security regressions.
4. Per-market service readiness, non-waivable core safety controls, evidence-backed compliance and motorcycle parcel legal/local-permit approval gates.
5. Ekiti motorcycle riding-permit and vehicle inspection certificate checks in driver/vehicle eligibility.
6. Dispatch/service-area checks, offer withdrawal on revoked readiness, passenger offer-summary readiness and parcel rider revalidation.
7. Refund provider-identity fail-closed reconciliation and refund recovery tests.
8. Financial RLS/session/MFA restrictions, restrictive policy-composition regressions and payout safety tests.
9. Support case isolation, triage security and admin recovery visibility.
10. Unified account/profile persistence, single-session validation and inline JavaScript syntax.
11. Android debug packaging, native configuration and APK smoke test.

A targeted workflow passing does not prove all migrations are replayable together, every real UI journey is correct, or any market is legally/operationally ready.

## Remaining release gates — do not mark complete

### R0 — complete migration replay and version-history repair
- The branch inventory identifies 13 duplicate migration-version groups affecting 31 files. All 76 unmatched branch filenames have documented dispositions. Separately, **119 production migration registry records have no same-named SQL source file in the branch**; these source gaps require recovery or an approved immutable schema-baseline strategy.
- The custom schema replay passed on head `a1a4d17c71f62a52514eee22ed89f2195ad138f9`, but is curated, not a complete migration-chain replay. It restores a read-only production schema-only baseline and applies selected feature migrations in a disposable Supabase stack. Its source schema is obtained read-only from the configured Actions secret and replayed in a disposable local Supabase stack.
- Required: recover and verify the 119 missing historical source files where available, or formally approve an immutable schema baseline plus forward-only chain; retain all 31 duplicate-version files as baseline-present (do not replay on top of that baseline); generate/maintain the machine-readable source/effect/dependency manifest; validate the approved forward set in an isolated Supabase project, including Auth, Storage, RLS, triggers, functions, grants, cron and concurrency. Do not claim full historical replay until this is completed.
- Do not run `supabase db push`, rewrite production migration history or apply a bulk migration batch to production as a shortcut.

### R1 — physical Android device acceptance
- Required on a real supported Android phone: install the generated APK; launch and upgrade/reinstall; verify sign-in, role navigation, passenger booking screens and driver workspace; exercise location permissions, background tracking, battery restrictions, app suspension/resume, network loss/recovery, notification behavior and logout/session replacement.
- Record Android model, OS version, APK commit/artifact, test date, test account role, expected/actual result and defects.
- Emulator testing remains optional and must run only on a runner with working virtualization. Neither emulator nor APK packaging replaces physical-device acceptance.
- iOS signing/App Store release remains deferred until the required Apple membership is affordable and explicitly approved.

### R2 — safe staging end-to-end acceptance
- Provide an isolated Supabase staging project with synthetic accounts/data and a safe Cloudflare Pages preview. No production user data or live payments.
- Run complete passenger, driver and admin walkthroughs: account creation/login, driver application/review, vehicle/document verification, service-area selection, driver availability, nearby discovery, driver-set fare, passenger acceptance, pickup verification, trip progress/completion, cancellation, dispute, support, privacy requests and account/session switching.
- Validate failure paths: expired/rejected documents, revoked city/service approval, stale GPS, duplicate requests, race conditions, network interruption and session replacement.
- Test motorcycle parcel booking, pickup, delivery PIN, attempt lockout, evidence and claims only in the isolated environment and only with the compliance gates enabled.

### R3 — legal and regulatory evidence
- Resolve the CAC queried application and obtain the actual incorporation outcome/certificate before representing TIMOVO as incorporated or proceeding with registrations requiring it.
- Obtain written NIPOST CLRD classification for TIMOVO's third-party marketplace/courier model and the exact licence category, scope and itemized fee schedule. Do not assume the Special SME category covers third-party paid delivery.
- Obtain written confirmation of current Ekiti motorcycle rider-permit process for new entrants and current VIO/vehicle inspection process. Collect and independently verify each required driver, vehicle and service-area document.
- Confirm passenger-transport, local government/state, insurance and other relevant requirements for every proposed state/city/service mode. This register does not constitute legal advice or regulatory approval.

### R4 — real operating capacity and city activation
- Production readiness snapshot recorded in the audit: zero approved drivers, zero approved vehicles, zero compliance-ready city/service modes and zero live driver-presence records. Recheck before any release; do not assume the historical snapshot is still current.
- Recruit and independently verify enough drivers and vehicles for each pilot city. Establish support, incident response, emergency escalation, lost-item handling, refunds, driver welfare and field operations.
- Activate only a city + service-mode combination after all evidence and operational checks are approved. An active city row or recruitment listing is not dispatch authorization.
- Motorcycle parcel remains separately gated until legal authority, local permits, rider and vehicle requirements, insurance/liability, support, tracking and proof-of-delivery controls are all approved.

### R5 — payment-provider acceptance
- Complete Paystack test-mode checkout, signed webhook verification, idempotency/replay, payment status reconciliation, partial/full refunds, ambiguous provider identity recovery and driver payout transfer reconciliation in staging.
- Confirm provider onboarding and account configuration. No live charges, refunds or payouts until provider approval, legal/operational readiness, end-to-end tests and explicit release authorization.
- Keep driver funds and ledger records reconcilable; no manually simulated success states.

### R6 — production security and release operations
- Complete independent review of database policies and SECURITY DEFINER functions, service-role boundaries, storage access, secret management, rate limits, audit logging, backup/restore and incident response.
- Review the exact migration plan and rollback/recovery plan. Verify production deployment target is Cloudflare Pages and confirm environment variables without exposing secrets.
- Perform final accessibility, responsive layout and browser/device review. Confirm privacy, terms, support contacts and incident workflows are accurate and operational.
- Production deployment, database mutation, merge, dispatch activation and live money movement require explicit authorization and evidence of the gates above.

## Release decision

**NOT READY FOR PUBLIC OPERATIONS.** The branch has strong passing targeted CI, but R0–R6 remain release gates. PR #136 stays open/draft/unmerged and production remains untouched. This is an honest completion register, not a claim that external approvals, handset tests, staging acceptance or live operational capacity have been completed.


## Live Supabase security-advisor recheck — 1 January 2027

A fresh read-only Supabase advisor scan was run against the connected TIMOVO production project. The security check completed and returned **zero critical-severity findings**. The warning-level security findings currently include:

- **80 authenticated-executable SECURITY DEFINER functions.** This is an advisor warning, not proof that all 80 are exploitable: each function needs individual review of internal role, active-session, MFA, ownership and argument validation. Do not blanket-revoke EXECUTE or switch functions to SECURITY INVOKER without tracing the application call paths.
- **One anonymous-executable SECURITY DEFINER function:** public.get_public_trip_share(p_token text). It is the intended public trip-share token resolver; retain only if token entropy, hash-only storage, expiry, revocation and active-trip checks remain intact and are independently revalidated.
- **Leaked-password protection is disabled** in Supabase Auth. This is an account-level hardening setting and remains open; it was not changed during this scan.

This scan is a point-in-time advisor result, not a penetration test, complete security review or release approval. The branch's restrictive admin driver-update AAL2 and financial-read session/MFA migrations remain branch-only until isolated replay and explicit production authorization. No production schema, policy, function grant, Auth setting, data, payment, dispatch or deployment was changed by this check.

**R6 remains open.** Review each SECURITY DEFINER function and the public token endpoint; enable and verify leaked-password protection only after confirming the account-level change and its effect; then rerun the advisor and integration tests.


### Initial SECURITY DEFINER function review — 1 January 2027
A read-only source review sampled five high-impact administrator functions from the 80 authenticated-executable advisor warnings: admin_acknowledge_trip_safety_report, admin_claim_driver_payout_transfer, admin_claim_trip_refund_submission, admin_decide_driver_cancellation_compensation and admin_decide_trip_refund. All five use an empty search_path, require an active TIMOVO session, and enforce administrator identity plus AAL2 (the safety-report acknowledgement delegates MFA enforcement to the shared admin-MFA assertion). The payout/refund/compensation routines also lock or conditionally claim the relevant rows to prevent duplicate processing. This is positive evidence for these five functions only; the remaining advisor-listed functions still require individual review.

The public get_public_trip_share endpoint was also inspected. It uses an empty search_path, accepts only a 64-character lowercase hexadecimal token, compares a SHA-256 digest against the stored token hash, rejects revoked/expired links and ended trips, and returns driver coordinates only when the location timestamp is fresh. Its anonymous execution is intentional for a passenger-shared trip link, subject to ongoing expiry/revocation and privacy tests.


## Live-vs-branch service-gate and fare-integrity comparison — 1 January 2027

A read-only inspection of the live production SECURITY DEFINER function definitions found three material differences that the current branch already addresses through forward migrations:

1. **Motorcycle parcel request creation:** the live `public.customer_create_motorcycle_parcel_booking` validates an active service-city directory row and parcel details, but does not call the private city + `motorcycle_parcel` compliance approval predicate before inserting a booking. Branch migration `20261230150000_require_compliance_before_motorcycle_parcel_booking.sql` adds that fail-closed check.
2. **Driver online status and discovery:** the live `public.driver_set_availability` and `public.customer_find_nearby_drivers` check approved drivers/vehicles, current documents, presence and active city rows, but do not themselves enforce the city + matching service-mode compliance approval. Branch migrations `20261230160000_gate_driver_online_status_on_service_compliance.sql` and `20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql` add those protections. Offer/assignment guards and withdrawal/revocation controls are also present in the branch migration set.
3. **Legacy fare compatibility in payout path:** live `admin_list_trip_earnings_payout_candidates` and `admin_prepare_trip_earnings_payout` still match the agreed fare against `offered_fare`, `passenger_counter_fare` or `driver_counter_fare`. Live `customer_accept_driver_offer` currently assigns only `offered_fare`, and legacy counteroffer RPCs inspected in the function inventory have no authenticated EXECUTE grant. Branch migration `20261231260000_reconcile_driver_set_fare_payouts.sql` tightens payout preparation and transfer claim to require exact equality with the driver's original `offered_fare`.

These findings mean the production database must not be assumed to have the branch's compliance and strict-fare protections. They are **not** permission to apply migrations directly to production. R0/R2/R6 remain open: reconcile and replay the complete intended migration chain in an isolated staging project, test city/service-mode creation, driver online/discovery, offer and booking assignment, parcel request and pickup, and payout candidate/prepare/claim flows, then obtain explicit authorization before any production change. No live database objects or data were changed during this review.


## Additional live admin and account-privacy function review — 1 January 2027

A further read-only review covered driver onboarding/document/vehicle reviews, city activation, service-area compliance administration, support triage, trip-sharing, trusted contacts, pickup codes, parcel status, account consent and marketing preferences.

**Positive controls observed in the reviewed account-facing functions:**
- Trip-share creation requires the active account session, verifies the booking belongs to the passenger and is assigned/in progress, caps duration to 15–120 minutes, rate-limits creation, revokes the prior link, generates a 256-bit random token and stores only its SHA-256 digest. Share status is scoped to the owning passenger. The public resolver was separately reviewed earlier.
- Trusted-contact read/write/delete/export functions scope records to `auth.uid()` and require an active session. Creation validates international phone format, limits each account to five contacts and uses an advisory transaction lock to avoid concurrent cap bypass.
- Pickup-code retrieval is restricted to the booking's passenger and only after the approved driver/vehicle are recorded as arrived with current documents. Parcel status is scoped to the booking's customer. Support-case listing and message operations are scoped to the owning account and require an active session.
- Reviewed driver application, identity/licence and vehicle/document decisions require active session, admin identity and MFA; they lock the relevant records and enforce latest-document/current-expiry rules. Sensitive admin contact lookup and support triage also require MFA.

**New material production-vs-branch gap:** live `admin_upsert_service_area_compliance` checks the eight compliance keys, accepted status values and free-text notes, but does not require a verified evidence record linked to the city/service/check; it also accepts `not_required` across checks. This means a sufficiently long note can currently be stored alongside an `approved` status in production without the branch's evidence workflow. Branch migration `20261231330000_require_verified_service_area_evidence.sql` introduces private evidence records, verified metadata, independent AAL2 admin review and prevents an uploader from approving their own evidence. Branch migration `20261231320000_require_explicit_parcel_compliance_approvals.sql` prevents `not_required` for core controls and motorcycle-parcel legal/local-permit requirements. These controls are not verified as deployed to production.

This is a read-only source review, not a complete audit. No production function, grant, policy, evidence record, user data or setting was changed. R0/R2/R6 remain open pending isolated replay and adversarial end-to-end tests.


## Paystack payment, refund and driver-payout database review — 1 January 2027

Read-only review of live payment-related SECURITY DEFINER functions and grants. This is database-function inspection only; it does not inspect the deployed Cloudflare Worker/Edge Function webhook implementation, Paystack dashboard settings, provider event signature verification or a real provider transaction.

**Controls observed:**
- Service-role-only routines record verified Paystack payment success, transfer events, refund aggregates and driver recipient details; their EXECUTE ACLs shown in the live catalog are limited to postgres/service_role, not authenticated/anon. `record_verified_paystack_success` locks the booking before the payment attempt, checks payer/booking ownership, and creates an administrator-review refund request if payment succeeds after cancellation. It does not automatically submit a refund.
- Refund decision, claim, payout preparation/claim, dispute review and payout candidate listing require an active TIMOVO session, administrator identity and AAL2. Refund decision and claim lock the request/payment rows; refund claims distinguish a new submission from reconciliation and explicitly prohibit resubmitting an already processed refund. Payout claim conditionally changes only `prepared` transfers to `initiating`, preventing a second claim.
- Refund aggregate reconciliation locks the payment row, rejects amounts above the original payment, ignores older observations, rejects conflicting totals with the same observation timestamp, and derives succeeded/partially_refunded/refunded status from the cumulative total.
- Payout transfer recording is service-role-only, locks transfer/payment/booking records, checks the completed trip and payment snapshot, writes a payout ledger only after verified success, and records reversals idempotently.

**Confirmed production-vs-branch fare-integrity gap:** live `admin_list_trip_earnings_payout_candidates` and `admin_prepare_trip_earnings_payout` accept `agreed_fare` matching `offered_fare`, `passenger_counter_fare` or `driver_counter_fare`. The live passenger-accept RPC inspected previously only assigns the original driver `offered_fare`, and legacy counteroffer RPCs had no authenticated EXECUTE grant. Branch migration `20261231260000_reconcile_driver_set_fare_payouts.sql` tightens payout preparation and transfer claim to require exact equality with the original driver `offered_fare`, alongside the consumed FairFare quote, exactly one successful Paystack payment, no refund, active recipient and driver-net checks. This migration is not verified deployed to production. The production candidate-list function should be reconciled with the same strict fare rule so the admin queue cannot display legacy fare candidates.

**Verification still outstanding:** the database functions do not prove that the incoming webhook's raw-body signature is verified, events are deduplicated, amount/currency/reference are checked against Paystack before calling service-role routines, or that provider retries/out-of-order events are handled correctly end-to-end. The Cloudflare/Edge webhook source, secrets configuration, Paystack test-mode flows, partial/full refund callbacks and transfer callbacks require separate isolated review and replay tests. Also review `record_paystack_driver_transfer_event` status transition matrix under duplicate/out-of-order provider events and test the refund aggregate future timestamp boundary.

No production code, grants, payment records, refund records, payout transfers, recipient details, provider settings or secrets were changed. No live payment/refund/payout was initiated. R0/R2/R5/R6 remain open.


## Paystack webhook signature downgrade hardening — 1 January 2027

A concrete verifier downgrade path was found in the branch webhook implementation: if `Paystack-Signature` was present but `PAYSTACK_WEBHOOK_SECRET` was absent, the verifier could fall through and accept a valid legacy `x-paystack-signature` HMAC on the same request. The handler and shared helper are now hardened so a present modern signature header requires its dedicated webhook secret and valid timestamped signature; otherwise the request is rejected. Legacy HMAC remains supported only when the modern header is absent. Added regression tests for both cases in `supabase/functions/paystack-webhook/helpers_test.ts`.

Commits: helper `bcec2738fcb47ca4b6e9c8b279dcff1b9957a947`; handler `1af012da6827fd14c4e530e8507d6da8df3e9765`; regression tests `605a1119f46ab2359e79a81e5cae86941ee92f3a` (current branch head at review time). GitHub Actions reported no workflow runs for this commit in the inspected push or pull-request event queries; therefore the new regression tests are **added but not yet CI-verified**. No Edge Function was deployed and no production secrets/configuration were changed.

Remaining webhook review items: persistent event-ID deduplication versus state-based idempotency, conditional atomic refund status transitions under concurrent/out-of-order events, bounded request body/JSON parsing, provider rate limits/retry behavior, and full isolated Edge Runtime + Paystack test-mode delivery. This source patch does not prove live webhook configuration or production behavior. R0/R2/R5/R6 remain open.


## Paystack refund webhook concurrency and payload bounds — 1 January 2027

The refund handler previously read a request status, checked the transition in application code, then updated by request ID while excluding only `processed`. Concurrent out-of-order notifications could therefore race between the read and write. The branch now performs a compare-and-set update constrained by both refund request ID and the exact previously-read status. If the conditional update loses, it re-reads the row and classifies a duplicate/stale event as safely ignored, a valid forward transition as retryable (409), and read failure as retryable (503). Added a pure regression test for duplicate/stale/forward concurrent outcomes.

The webhook body is now streamed with a 1 MiB hard cap; declared oversized bodies are rejected and streamed bodies exceeding the cap are cancelled with HTTP 413 before signature verification/JSON parsing. Content-length decimal validation is corrected. This limits memory exposure from oversized webhook requests.

Commits: compare-and-set handler `d9241b12`; bounded-body handler `ec4b4511`; transition helper `6a001c3a`; regression tests `f05015cf`; integrated handler `3680a2d8` (current code head at review time). GitHub Actions returned no push or pull-request workflow runs for the integrated handler commit, so the new tests and runtime changes are not yet CI-verified. No deployment or production database change occurred.

Still open: durable Paystack event-ID receipt/deduplication, isolated Edge Runtime execution, verified Paystack test-mode webhook delivery/retry, and review of transfer-event out-of-order transitions. State-based refund idempotency and compare-and-set now reduce race risk but are not a substitute for durable event receipt storage. R0/R2/R5/R6 remain open.


## Paystack transfer webhook ordering review — 1 January 2027

Read the branch transfer webhook path together with `20261223065000_idempotent_trip_earnings_transfer_webhooks.sql`, `20261229120000_guard_payout_transfer_status_transitions.sql`, and `supabase/tests/payout_transfer_state_machine_test.sql`. Positive branch controls: the webhook verifies transfer reference, status, amount, currency, recipient snapshot and provider environment against Paystack before calling the service-role RPC; the RPC locks the transfer row `FOR UPDATE`, checks the database transition state machine, ignores stale/invalid late transitions, and uses existing payout-ledger/reversal records to make successful/reversed trip-earnings handling idempotent. The state-machine test covers valid progression and rejection of delayed events reopening failed/reversed/rejected transfers. These are branch-side controls and tests; full migration-chain/staging execution remains unverified.

Remaining gap: webhook handler does not persist a durable Paystack event-ID inbox/receipt with processing outcome. Transfer safety currently depends on provider verification plus transfer-row state machine and ledger/reversal idempotency. A durable inbox needs a transactional claim/complete/retry design so a transient failure is not permanently marked processed. Do not simply insert-and-ignore event IDs before business reconciliation. R0/R2/R5/R6 remain open.

## Paystack webhook signature-verifier alignment — 1 January 2027

The production `paystack-webhook` Edge Function previously contained an inline copy of the timestamped/legacy HMAC verification logic while the regression tests exercised the shared helper. The handler now calls `verifyPaystackSignature` from `supabase/functions/paystack-webhook/helpers.ts`, so the tested helper is the implementation used by the request handler. The handler still returns a configuration error when a modern signature header is present but `PAYSTACK_WEBHOOK_SECRET` is missing; legacy HMAC is available only when the modern header is absent. Existing helper tests cover valid/expired/invalid timestamped signatures, legacy-only validation, and downgrade rejection.

Refund event handling already uses a status compare-and-set (`id` plus previously-read `status`) to prevent concurrent stale transitions from overwriting a newer state, with re-read handling for CAS losers. The SQL transfer-event RPC locks the transfer row and rejects stale transitions; duplicate successful trip-earnings transfers and reversals are guarded by existing ledger/reversal records. These are state-level idempotency controls, not a durable provider-event-ID inbox: exact event-ID deduplication and real Paystack retry/delivery-order verification remain open. No production deployment, schema change, payment, refund or payout occurred. The new handler/helper wiring commit is awaiting CI.


## Additional production SECURITY DEFINER review — 1 January 2027

A fresh read-only catalog query counted **86** SECURITY DEFINER functions in `public` and `private` that are executable by `authenticated`. All 86 have an explicit function-level `search_path` setting (70 use an empty search path; 16 pin it to `pg_catalog`). This is a structural check only; it does not establish that a function's authorization or data scope is correct. The earlier advisor count of 80 and this direct catalog count use different collection methods and should not be treated as interchangeable totals.

A further 16 public administrative SECURITY DEFINER functions were reviewed, bringing the individually reviewed sample to **21 of 86** and leaving **65** for review. The additional batch covered recruitment-contact access, FairFare and launch-readiness summaries, cancellation/compensation and dispute/payout queues, service-area compliance reads, support-case listing/replies/triage, payout candidate/preparation routines, driver-application review, driver/vehicle document review, vehicle review and city activation.

Positive findings in this batch: these administrative paths enforce an active TIMOVO session and administrator identity plus AAL2/MFA (directly or through `assert_admin_mfa`); sensitive contact and support data are returned only behind those checks; document/vehicle reviews lock relevant rows and reject superseded or expired evidence; city deactivation takes matching drivers offline; payout preparation is row-locked and checks payment/recipient/driver-net conditions before creating a prepared transfer. These source inspections are not runtime authorization tests.

Two live-vs-branch differences remain material and are already tracked under R0/R6:

1. Live `admin_upsert_service_area_compliance` still accepts free-text notes and a `not_required` status as evidence, rather than requiring linked, independently reviewed evidence. The branch evidence-workflow migrations address this, but are not verified deployed.
2. Live `admin_list_trip_earnings_payout_candidates` and `admin_prepare_trip_earnings_payout` still accept legacy passenger/driver counter-fare fields when matching the completed booking fare. The branch forward migration `20261231260000_reconcile_driver_set_fare_payouts.sql` narrows this to the original driver-submitted fare and matching consumed FairFare quote; it remains branch-only pending full isolated replay and explicit approval.

No production schema, function, grant, data, Auth setting, payment, payout, dispatch or deployment was changed during this review. R0 and R6 remain open; do not blanket-revoke SECURITY DEFINER grants or apply the forward migrations to production as a shortcut.


## Passenger booking, matching and trip-share RPC review — 1 January 2027

A further eight production public SECURITY DEFINER RPCs were inspected read-only: trip-share creation, passenger offer acceptance/decline, assigned and pending booking cancellation, motorcycle parcel booking creation, nearby-driver discovery and assigned-driver detail retrieval. This brings the individually reviewed sample to **29 of 86** authenticated-executable public/private SECURITY DEFINER functions; **57 remain** for individual review. All eight inspected functions have explicit function-level search-path settings.

Positive findings: trip-share creation is scoped to the authenticated passenger's active assigned trip, locks the booking, bounds duration to 15–120 minutes, rate-limits creation, revokes prior links, generates a 256-bit token and stores only its SHA-256 digest. Passenger offer acceptance locks the booking and offer, checks passenger ownership, dispatch window, driver availability/fresh location, active-trip exclusion, city, driver licence, assigned vehicle and current documents, and uses the original driver-submitted fare. Decline/cancellation RPCs require active sessions and passenger ownership, lock the booking, enforce state transitions and close pending offers. Assigned-driver details are scoped to the passenger's own active booking and distinguish legacy/unverified vehicles. Nearby discovery returns approximate coordinates and no phone, plate or driver ID, with a 90-second location freshness limit and 30-driver cap.

Material live-vs-branch gaps confirmed in this batch:

- Live `customer_create_motorcycle_parcel_booking` validates passenger/session, parcel limits, coordinates, recipient and active city, but does not itself require an approved `motorcycle_parcel` service-area compliance snapshot before inserting the booking. Branch migration `20261230150000_require_compliance_before_motorcycle_parcel_booking.sql` adds the fail-closed compliance predicate; it remains branch-only pending isolated replay and explicit approval.
- Live `customer_find_nearby_drivers` checks active city, current driver/vehicle documents, fresh location and no active trip, but does not itself enforce the city + `car_ride` service-area compliance approval. Branch migration `20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql` adds that gate; it remains branch-only pending isolated replay and explicit approval.

The live passenger acceptance RPC does enforce the original driver-set fare, and this source review found its core row-lock/state/eligibility checks. The wider branch service-compliance release still needs end-to-end proof that revocation blocks stale offers at every acceptance/dispatch transition. No production object or data was changed. R0/R2/R6 remain open; motorcycle parcel booking and nearby-driver dispatch must remain unavailable wherever the server-side compliance gates are not deployed and verified.


## Customer support/refund and driver self-service RPC review — 1 January 2027

Inspected a further eight authenticated-executable public SECURITY DEFINER functions: customer refund request, customer support reply, trusted-contact deletion, driver cancellation, local-demand pulse, driver completed-trip payment status, driver earnings statement and weekly goal. The previous recorded sample was 29; this batch adds 8, so the verified total is **37 of 86**, with **49 remaining**. All eight functions have explicit function-level search_path settings.

Positive findings: refund requests are limited to the passenger's own cancelled booking, lock the booking and latest successful/partially-refunded Paystack payment with a remaining balance, and rely on a unique-open-request constraint to prevent duplicate submissions. Support replies lock and scope the case to its owner and reject closed cases. Trusted-contact deletion is scoped by both contact ID and authenticated owner. Driver cancellation locks the booking and only permits the assigned driver to cancel before trip start. Driver payment status and earnings statements filter strictly to the authenticated driver's completed trips, payout ledger and transfers, with bounded list sizes. Weekly-goal read/initialization is scoped to the authenticated driver.

Privacy hardening observations (not evidence of cross-account access):

- Live `customer_get_fair_fare_guide` and `customer_get_fair_fare_guide_v2` return the exact comparable-trip `sample_count` even when fewer than 10 samples exist and `available=false`. A customer can vary route inputs to query small-cohort trip activity. Prefer returning no exact count below the threshold (or a coarse band), while keeping fare quantiles unavailable.
- Live `driver_get_local_demand_pulse` suppresses each service-category count below three but also returns the exact total whenever total requests reach three. With only two categories, subtracting the visible category count from the total can reveal a suppressed category count. Consider returning bands or suppressing total/category combinations that permit differencing.

No production changes were made. R0/R2/R6 remain open; these privacy improvements should be implemented and tested on the branch before any release.


## Driver payment dispute concurrency review and branch correction — 1 January 2027

Inspected eight further production public SECURITY DEFINER RPCs: driver payment-dispute intake, vehicle-access details, availability, weekly-goal update, operating-area update, vehicle arrangement, FairFare-backed offer submission and parcel-delivery state update. The individually reviewed sample is now **45 of 86** authenticated-executable SECURITY DEFINER functions; **41 remain**. Each inspected function has an explicit function-level search_path setting.

Positive findings: driver availability requires an approved driver, current licence, approved vehicle with current documents, active service city and no active trip; the live offer insert path is additionally protected by a BEFORE INSERT trigger that checks the exact city/service-mode compliance approval. Fare offers are tied to a single-use, unexpired driver/vehicle/booking FairFare quote and current vehicle documents. Parcel delivery transitions lock the private delivery-state row, enforce the assigned driver and motorcycle booking, require a six-digit recipient PIN, cap failed attempts at five, and mask the PIN after delivery. Driver payment/vehicle-access mutations are scoped to the authenticated driver and reject administrator accounts.

A material concurrency gap was found in `driver_open_payment_dispute`: the RPC checked for an existing active dispute and then inserted without locking the booking, and the table had no unique index for one active dispute per driver/booking. A read-only production query found **zero existing active disputes** and no active duplicate groups. The development branch now adds `20270101000300_prevent_duplicate_active_driver_payment_disputes.sql`, which creates a partial unique index for active statuses, locks the driver's completed booking before the check-and-insert, and returns a controlled duplicate message on a unique-index conflict. Existing records are not deleted or rewritten; migration aborts if historical duplicate active records are found. The regression script and isolated schema-replay workflow include the new migration. CI and full schema replay are pending; no production database change occurred.

The driver self-service batch also confirms the branch's server-side offer insert trigger enforces service-area compliance, so the offer path is not relying only on client-side city checks. R0/R2/R6 remain open.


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

Inspected `customer_open_support_case(uuid,text,text,text)`: it requires an active session, blocks administrator accounts, validates category/subject/message lengths, permits a linked booking only when the caller is its passenger or assigned driver, creates the case and first message atomically, marks safety cases urgent, and notifies administrators. The function body contains no explicit per-user submission throttle; this is an abuse-resilience/operations improvement to define and test before public launch, not evidence of cross-account access.

**Inventory-count correction:** the direct catalog inventory includes 86 authenticated-executable SECURITY DEFINER functions across public/private schemas. Earlier incremental figures (such as 81/86) were batch estimates and overlapped with functions inspected in earlier privacy/admin reviews; they must not be treated as a certified final tally. The review has now covered the complete RPC categories and the remaining named support-intake path, but a function-by-function evidence matrix and isolated runtime authorization tests are still required before calling the review complete. Structural search_path checks do not replace those tests.


## Deployed Edge Function inventory and money-path gates — 1 January 2027

Production currently lists **12 active Supabase Edge Functions**. Eleven require Supabase JWT verification; `paystack-webhook` alone has `verify_jwt=false`, which is expected for an external Paystack callback and must be protected by the provider signature. The deployed trip checkout, payment-status and admin refund functions all include `PAYSTACK_ALLOW_LIVE_PAYMENTS` checks and active-session validation. The deployed FairFare route/quote/context/motorcycle quote functions require JWT and active TIMOVO session validation.

The two payout functions are the exception: deployed `admin-initiate-driver-payout` v3 and `admin-finalize-driver-payout` v1 lack live-release environment checks despite containing Paystack transfer POST operations. Branch code now requires both the general live-payment approval flag and the dedicated `PAYSTACK_ALLOW_LIVE_PAYOUTS` flag for live-key transfer initiation and OTP finalization. The webhook source mismatch is documented separately. No Edge Function deployment or secret inspection/change was performed.


## Curated isolated schema replay passed — 1 January 2027

GitHub Actions run **53062250616** completed successfully on feature-branch commit `c1d8eb25833614281acf5e4d6cfc9f1e24f4abd1`. It confirmed the read-only production schema snapshot and Storage policy capture, started a disposable local Supabase stack, restored the schema-only baseline, replayed the curated feature migrations not already present in the live schema, applied the single-active-session controls, and passed the configured Auth/TOTP MFA/private Storage, passenger/driver booking, FairFare, trip-chat, public trip-share, motorcycle parcel PIN/evidence, safety-compliance and launch-readiness checks. The stack was stopped successfully.

Scope limitation: this is the custom curated feature replay, **not** a replay of every historical branch migration or proof that all 258 branch migration files can be replayed in canonical order. The run did not apply migrations to production. Later branch-only payout Edge Function live-lock changes are covered by their separate payout safety CI, which remains pending.


## Customer support intake abuse control — 1 January 2027

- Read-only function review confirmed that customer support case creation validated account/booking ownership and message fields but had no explicit per-user case-creation throttle.
- Added branch migration `20270101000800_rate_limit_customer_support_case_intake.sql`. A database trigger serializes customer-originated case inserts through a private per-user counter and permits at most three new cases per hour. The counter table and trigger function are not directly executable/readable by anon or authenticated roles. Trusted service-originated records are not charged to a customer's quota.
- Added isolated SQL regression coverage for the allowed three-case boundary, fourth-case rejection, counter privacy and active-session fixture. Wired it into support-triage CI and the disposable schema-replay workflow.
- This is branch-only. The support-triage CI and latest schema replay have not yet been observed passing on the new head. No production database change was made.


### Support intake regression harness correction — 1 January 2027

A source review caught a test-harness privilege-context error: the regression attempted to inspect the private rate-limit counter while still running as the authenticated customer role. The test now verifies counter inaccessibility under that role, resets to the database owner, and only then checks the stored accepted-request count. This corrects the test without widening production privileges. The updated test is committed on the feature branch; the latest CI result remains pending.


## Latest isolated replay and PR reconciliation — 1 January 2027

- On exact branch head `21e349ae60d660c674b42f58cae10900d0c8ad49`, GitHub Actions push workflow run **53086420695** completed successfully. Its disposable Supabase replay passed every step: read-only production schema and Storage capture; disposable stack startup; schema-only restore; curated feature migration replay; single-active-session/RLS validation; expected-object and privilege assertions; passenger vehicle approval, profile persistence, no-show dispute, driver-location privacy, driver-set fare, local Auth/TOTP MFA/private Storage, trip/FairFare/chat, trip-share, motorcycle parcel evidence/PIN, safety-compliance and dispatch-readiness tests; clean stack shutdown.
- The dedicated safety-report review state-machine/private-audit regression also passed in workflow run **53086425792** on the same head. The Android debug build and packaged-APK smoke test passed in workflow run **53086425797**; no physical Android handset acceptance is claimed.
- The curated replay is **not** a canonical replay of all 258 historical branch migration files and does not resolve the 13 duplicate-version groups / 67 unmatched branch migration filenames. R0 historical migration reconciliation remains open.
- The pull-request-triggered duplicate schema-replay run (53086426089) was still reported in progress at the last inspection, even though the push-triggered replay for the exact same commit had fully passed. Its runner remained at disposable Supabase startup; its logs were unavailable. Do not count the PR check as completed until GitHub reports its terminal result.
- Latest PR check snapshot: 27 successful, zero failed, one in progress (custom schema replay). PR #136 remains open, draft and unmerged.
- External/physical gates remain open: physical Android acceptance, isolated staging user-journey E2E, CAC incorporation and legal/regulatory evidence, verified driver/vehicle and city/service operations, Paystack sandbox/webhook/refund/payout acceptance, and final production security/release/rollback approval.
- Production Cloudflare Pages, Supabase schema/data/grants, Edge Functions, payment settings and live operations remain unchanged. No merge, deployment, live dispatch or money movement occurred.


## Fresh PR cycle completed and migration history reconciled — 1 January 2027

- Latest inspected PR head before this documentation update: `dc439625da5dbfb8605738a43180562e884d9237`. GitHub reports **28/28 PR checks successful, zero failures, zero unfinished**.
- The PR-triggered custom schema replay (run `53087212188`) completed successfully. The disposable stack restored the read-only production schema-only baseline, replayed the curated feature migration set, applied and validated single-active-session controls, passed configured Auth/TOTP, private Storage, RLS, passenger/driver, FairFare, trip-share, motorcycle-parcel PIN/evidence, safety/compliance and dispatch assertions, then stopped cleanly.
- This is a successful **curated baseline-forward replay**, not a canonical from-zero replay of every historical migration. Do not close R0 on this result alone.
- Fresh read-only inventory: 267 branch SQL migration files; 310 production migration registry records; 191 normalized-name matches; 76 unmatched branch filenames; 249 unique branch version prefixes; 13 duplicate-version groups covering 31 files. Of the 310 production registry records, 119 have no same-named branch source file.
- Collision disposition: 28 duplicate-group files map to production registry records by normalized name; the other three have direct production catalog/function evidence showing their effects already exist in the schema baseline. Do not replay those 31 files over the baseline.
- All 67 previously unmatched branch filenames were individually classified in the existing effect ledger; the nine newer 1 January migrations were individually assessed in `docs/MIGRATION_HISTORY_RECONCILIATION_20270101.md`. This classifies their disposition; it does not mean every file should be applied.
- The complete source gap remains open: recover and verify the 119 missing historical migration bodies, or formally adopt an immutable schema baseline plus a reviewed forward-only manifest with dependencies and source hashes. No migration history rewriting, production DB mutation, or blind bulk replay.
- PR #136 remains open, draft and unmerged. Production Cloudflare Pages, Supabase, Edge Functions, payment settings and live operations remain unchanged.
- R0 is **partially advanced**: curated replay passed and collision/unmatched dispositions are documented; canonical historical source/manifest reconciliation remains open. R1–R6 remain as previously registered. No physical Android device acceptance is claimed.


### Machine-readable migration inventories — 1 January 2027

Added `docs/MIGRATION_BRANCH_INVENTORY_20270101.csv` (267 branch migration rows) and `docs/MIGRATION_PRODUCTION_SOURCE_GAP_20270101.csv` (119 production registry rows without same-named branch sources). The branch inventory includes Git blob SHA-1, normalized registry mapping, collision flags and fail-closed HOLD/skip dispositions. It does **not** claim SHA-256: the `source_sha256` column is intentionally blank pending hashing of exact source bytes. These are audit inventories, not an executable migration manifest. R0 remains open until source recovery/baseline approval, dependency review, hashes and complete isolated replay evidence are finished.


### Final three historical migration dispositions — 1 January 2027

The inventory-to-ledger cross-check identified three older unmatched files not explicitly named in the earlier ledger batches. Read-only source/catalog review is now recorded in `docs/MIGRATION_EFFECT_LEDGER_20261231.md`: (1) the legacy fare-offer migration must **not** be applied because it would replace the production FairFare quote-bound flow with a weaker no-quote RPC; (2) pickup coordinate columns, range/pair constraint and pending-booking index already exist; (3) the trimmed 1–1000 trip-message constraint already exists. With these dispositions, all 67 older unmatched branch files are individually classified; the nine newer migrations are separately classified in the migration-history reconciliation. This is effect classification only, not a bulk replay authorization.


### Latest documentation-head PR verification — 1 January 2027

- PR head `9f297e6be285d298712b07ac2fb6178d54714f48`: **28/28 PR checks completed successfully, zero failures, zero cancellations, zero unfinished checks**.
- The latest custom schema replay was run `53087978878`, job `164393706813`. All replay steps passed: read-only schema/Storage baseline capture, disposable local stack startup, schema-only restore, curated feature migration replay, single-active-session validation, all configured Auth/TOTP/private Storage, privacy, RLS, passenger/driver/FairFare/trip chat, trip-share, motorcycle parcel, launch/compliance/dispatch and booking-visibility tests, plus successful stack shutdown.
- Scope limitation: this is a curated feature replay against a read-only production schema-only baseline, not a canonical from-zero replay of every historical migration. It does not close the 119-source recovery/baseline-manifest portion of R0.
- The latest Android build/package smoke workflow also passed; it does not constitute emulator or physical-device acceptance. Physical Android acceptance remains open.
- PR #136 remains open, draft and unmerged. Production Cloudflare Pages, production Supabase, Edge Functions, Paystack configuration, dispatch and live money movement remain unchanged.


### FairFare route-quota ACL correction — 1 January 2027

- The isolated schema replay on the prior head failed at the FairFare route-quota permission assertion. The assertion correctly detected that PostgreSQL's default PUBLIC EXECUTE privilege can make a routine executable by anon unless explicitly revoked.
- Branch migration `supabase/migrations/20261230140000_require_active_session_for_route_quota.sql` now explicitly revokes all privileges from PUBLIC and anon and grants EXECUTE to authenticated, while retaining the current-active-session check. The change is branch-only and has not been applied to production.
- The schema replay workflow assertion now documents that the anon privilege check also detects inherited PUBLIC EXECUTE. Latest branch commit: `9b0db44e283fb4a37d4e8c0a99035d2155ffb161`.
- GitHub returned no push- or pull_request-triggered workflow run for that commit at the time of inspection. The earlier replay run `53091114058` remains failed at the FairFare ACL step; all later steps were skipped. Therefore the ACL correction and downstream replay tests are **not yet verified** on the latest head. Do not count the previous 28/28 result from an older head as current.
- PR #136 remains open, draft and unmerged. No production database, Cloudflare Pages deployment, payment configuration, live dispatch or money movement was changed.



## Dispatch presence arrangement guard — follow-up update

The branch now includes `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql` and static regression assertions in `scripts/test_dispatch_service_area_gate.mjs`. The trigger prevents online status when the declared arrangement is missing or `no_vehicle`; the cleanup avoids taking drivers offline while they have an accepted, arrived or in-progress booking. This is a branch-only change. Its corrected curated replay and all 28 PR checks passed on tested code head `3afdf8edde69c4248333ff1229970de7359e4876`, as recorded below. R0 remains open only for the unresolved historical source reconciliation and other release gates.


## R0 dispatch vehicle-arrangement replay update — 1 January 2027

The curated schema replay now explicitly applies `20270101001000_require_vehicle_arrangement_for_dispatch_presence.sql` and runs a disposable PostgreSQL trigger behavior test for invalid online insert/update rejection and offline `no_vehicle` application intake. The corrected replay subsequently completed successfully on tested code head `3afdf8edde69c4248333ff1229970de7359e4876`; see the completed replay record below. R0 remains open; 119 historical production migration source gaps remain unresolved. No production migration, merge or deployment has been performed.


## R0 corrected replay and current PR checks — 1 January 2027


Fresh corrected custom schema replay run `53093097751` / job `164409054780` passed all steps, including the explicit vehicle-arrangement migration and PostgreSQL behavioral assertions, Auth/TOTP, Storage, RLS, fare, booking, trip-share, parcel and compliance checks, and clean disposable-stack shutdown. All 28/28 PR workflows for tested code head `3afdf8edde69c4248333ff1229970de7359e4876` completed successfully; zero failed. This validates the curated baseline-forward replay only. The 119 historical production migration source gaps remain unresolved; R0 is not a from-zero historical replay. No production DB changes, merge or deployment occurred.


## Fresh read-only production Supabase advisory review — 1 January 2027

Project `xgtqeoeuxlvqwyqyolki` reports `ACTIVE_HEALTHY`. The Supabase security linter reports no critical security findings. Its warning/info inventory is not a penetration-test result and must be reviewed by category:

- **SECURITY DEFINER grants:** 80 public SECURITY DEFINER functions are executable by authenticated. 78 contain `private.timovo_session_is_active()`; one of the remaining functions is the intentional token-based public trip-share resolver; the other is `fairfare_consume_route_quota()`, which only checks `auth.uid()` in production. The branch contains `20261230140000_require_active_session_for_route_quota.sql` to close this stale-session quota-consumption gap. It remains branch-only and has not been applied to production. All 80 have function-level search_path configuration. The trip-share resolver is the one anon-executable SECURITY DEFINER function and is intentionally public, with strict token format/hash, expiry/revocation, trip-state and fresh-location checks.
- **Auth setting:** leaked-password protection is disabled. Enablement is an Auth configuration change and remains an external production release action; it was not changed during this review.
- **RLS/performance:** Supabase reports 13 auth-initplan warnings. They map exactly to the 13 policies recreated with scalar subqueries in branch migration `20261223180000_optimize_auth_rls_initplans.sql`. Production still reports the warnings, so the branch fix is not deployed.
- **Multiple permissive policies:** two SELECT policy pairs are reported on `driver_payout_ledger` and `parcel_delivery_claims`. These appear to represent separate admin and owner/participant access paths; preserve their OR semantics if optimizing. No policy consolidation was performed.
- **RLS enabled without policies:** 16 tables are flagged. This can be intentional for private/internal tables or tables whose direct client privileges are revoked; each table's grants and access path must be checked before treating the advisory as a defect.
- **Health:** no health findings were returned. Critical-severity security query returned no findings.

These are fresh production observations from read-only queries. No SQL, Auth configuration, grants, policies, keys, records or deployment settings were changed. The fixes noted above remain branch-side evidence only. Production release remains blocked on the documented gates and explicit authorization.


### Follow-up: RLS no-policy advisory classification

A read-only privilege check covered all 16 tables returned by the `rls_enabled_no_policy` advisory. Every table had RLS enabled, zero policies, and **no direct SELECT/INSERT/UPDATE/DELETE grants to either `anon` or `authenticated`**. This supports classifying the current no-policy warnings as deny-by-default rather than a direct-client exposure. This does not assess service-role access or privileged function paths; those remain governed by the function and server-side review. No grants or policies were changed.


### Follow-up: production financial-table policy composition

A fresh read-only `pg_policies` inspection confirms the production gap documented for migration `20261231004000_require_active_sessions_for_financial_direct_reads.sql`:

- `driver_payout_ledger`: two permissive SELECT policies. Driver-own reads check only `driver_id = auth.uid()`; admin reads check only membership in `admin_users`. Neither checks the active TIMOVO session; the admin policy also lacks AAL2. Because the policies are permissive, their predicates are OR-combined.
- `driver_payout_transfers`, `driver_payout_recipients`, and `driver_cancellation_compensations`: owner-only SELECT policies lack active-session checks.
- `driver_payment_disputes`: owner-only SELECT uses a scalar auth.uid subquery but lacks active-session validation.

The branch migration `20261231004000_require_active_sessions_for_financial_direct_reads.sql` replaces these owner policies with active-session checks and requires active session + admin membership + AAL2 for direct admin ledger/transfer/recipient reads. It is held from production rollout pending the full migration-effect/dependency approval process; no production policy was changed. The earlier `20261229070000` ledger-only migration is superseded by this broader five-table migration and must not be applied independently.


### 1 January 2027 — held financial direct-read migration isolated validation

Fresh PR workflow run `53094283031`, job `164412653902`, completed successfully on branch head `9b83ce177902ddbdfbc004eea2d356752a822d9e`. The rollback-only SQL test applied held migration `20261231004000_require_active_sessions_for_financial_direct_reads.sql` inside a transaction on the disposable schema baseline, asserted the nine expected policies and their active-session/admin AAL2 requirements, confirmed the restrictive refund policy remained intact, and rolled back. Disposable Supabase shutdown succeeded. This closes the isolated test for that held migration only; it does not approve or apply it to production. All 28/28 PR-triggered GitHub Actions workflows for this head completed successfully with zero failures. The full historical migration reconciliation is still incomplete: 119 production registry records have no same-named branch source and remain unresolved; curated replay must not be described as a from-zero replay. Production remains unchanged.


### 1 January 2027 — historical migration source recovery

A read-only recovery path was confirmed: all 310 production `supabase_migrations.schema_migrations` rows contain one populated SQL text element in `statements[1]`. A known existing branch migration matched its registry text byte-for-byte. The 119 previously missing production sources were restored to the feature branch from those exact stored statements. All 119 had non-empty SQL, unique version prefixes, no collision with the 268 existing branch prefixes, matching PostgreSQL/Git tree byte lengths, and calculated SHA-256 digests. A bounded scan found no common credential/JWT, email or phone patterns. The branch now has 387 migration files, 310 normalized registry matches, 77 unmatched branch filenames, and zero unresolved production source gaps. The recovered files are baseline-present and explicitly excluded from forward replay; none were executed. Fresh CI is required for the expanded branch. Production database, merge and production deployment remain unchanged.


### Fresh replay and CI result — 1 January 2027

Fresh curated schema replay passed on commit `2e03e5ae1f8bc678963507d5540d0c9568d2237f` (GitHub Actions run `53095568482`, job `164417441839`). Read-only production schema/Storage baseline restore, curated feature replay, session and dispatch checks, FairFare route-quota session check, and the rollback-only held financial direct-read migration test all passed. The financial test validated nine policy assertions including active-session checks, admin membership/AAL2 and preservation of restrictive refund policy. Disposable local Supabase stack shutdown passed. All 28 PR workflow checks completed successfully with zero failures or pending checks. This is a curated baseline-forward validation, not a from-zero replay of all historical migrations. The 119 recovered historical migration sources remain baseline-present and excluded from forward replay. PR #136 remains open/draft/unmerged. No production migration, database data, Cloudflare deployment, payment settings or live money movement was changed.


### 1 January 2027 — token-level migration review and payout blocker

The 100 archived byte-different production sources were compared to their branch counterparts using lexical token normalization: 79 are token-equivalent after comments/whitespace normalization and 21 have token differences requiring manual review. See `docs/MIGRATION_SOURCE_TOKEN_REVIEW_20270101.md` and the updated per-file drift audit. A production payout defect was also confirmed: `driver_payout_ledger.driver_net` is generated always, while production `record_paystack_driver_transfer_event` explicitly inserts it and lacks the branch's status-transition guard. Keep live payouts disabled until the branch fix is approved, deployed and verified end-to-end in staging. No live payout or production change was made.


### Correction — migration token audit

An in-progress 91/9 estimate was invalid because it compared the first 100 same-name inventory entries rather than the exact 100 byte-different branch/production pairs. The correct 100-pair set was then rechecked with the recursive SQL lexer: 79 token-equivalent and 21 token-different, held for individual review. The corrected per-file classifications are in `docs/MIGRATION_SOURCE_DRIFT_REVIEW_20270101.csv` and the matching flags in `docs/MIGRATION_SOURCE_DRIFT_20270101.csv`. Do not rely on the superseded 91/9 estimate.

### 1 January 2027 — isolated trip-earnings payout integration replay

The custom schema replay workflow now runs `supabase/tests/trip_earnings_payout_ledger_idempotency_test.sql` in a separately created disposable database, after the baseline-forward schema checks. The test passed on code head `c61cdcdee719add6cc50bb506787e2539d41b54e` in push workflow run `53100008451`, job `164430661929`. It exercised the real branch migrations and recorder function with a GENERATED ALWAYS `driver_net` column; successful ledger creation and computed net, duplicate success, reversal, duplicate reversal, stale pending after failure/reversal, payout statement totals, and rollback all passed. The disposable Supabase stack shut down successfully. The test database was dropped by the cleanup trap.

Two test-harness failures were corrected before this pass: first the connection URL was changed to retain the Supabase host when targeting the disposable database; then the test stopped attempting to ALTER Supabase's reserved `service_role` and instead verifies its existing BYPASSRLS property. These were harness issues; the SQL assertions subsequently passed. The separate `driver-payout-safety` static regression also passed. This does not fix production or authorize live payout: production still has the generated-column insert defect and lacks the branch state-transition helper. Keep live payouts disabled until an approved production correction and staging provider end-to-end validation.

At code/test head `e53bbc69d0cf2659ce72252abd3bbe813e3429a1`, 26/28 PR-triggered workflows had succeeded with zero failures; one schema replay was pending and one workflow remained in progress. The equivalent push-triggered schema replay on code head `c61cdcdee719add6cc50bb506787e2539d41b54e` completed successfully, including the payout integration test. The forward-replay manifest records that successful run and the latest check snapshot (manifest update commit `5a32724708536e3f7f371ddd821dc837fdc657ac`). PR #136 remains open, draft and unmerged. Production Supabase and Cloudflare Pages remain unchanged.
