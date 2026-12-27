# TIMOVO — Market Research & Launch Readiness
**Research snapshot:** 23 December 2026  
**Scope:** Ekiti, Lagos, Ondo and Abuja; first controlled pilot proposed for Ado-Ekiti.  
**Status:** **NO-GO for public launch today.** Product foundations exist, but operational, regulatory and supply evidence is not yet sufficient.

> This is a desk-research and live-system snapshot, not legal advice, a market survey, a government approval or proof of demand. Public business listings and media reports must be independently verified before commercial decisions.

## 26 December 2026 — feature-branch product reliability validation

The TIMOVO inline-JavaScript and product-readiness workflow passed on `fix/compliance-evidence-lifecycle` in GitHub Actions run **51957224960** (run 2513). The run passed inline JavaScript syntax, native Android/iOS build-configuration checks, PWA installability, production-header/service-worker caching, driver-supply coverage, launch-readiness and city dispatch gates, motorcycle parcel PIN lockout SQL, driver earnings privacy, driver local-demand privacy, passenger rewards ownership/safe-off, private parcel evidence integrity, structured parcel claims/support linkage, and MFA-gated urgent safety triage.

The separate native-build workflow successfully generated and compiled the Android debug APK in run **51957362448**; the artifact was uploaded as `TIMOVO-Android-debug`. The unsigned iOS simulator job was later marked **cancelled**, so no iOS build result is claimed. The cancellation log was not available from GitHub's job-log endpoint, and the cause is unverified. The current Capacitor configuration points the native shell at the hosted `https://timovo.pages.dev` site; therefore this APK validates the wrapper build, not an offline-first native experience. Network-loss behavior, deep links, push notifications, background location, permissions and store signing still need device-level validation.

This is static, contract and isolated PostgreSQL validation plus an Android debug build. It is **not** a real-device passenger/driver/admin end-to-end test, a signed/release-ready Android app, a completed iOS simulator build, evidence of active driver supply, regulatory approval, or permission to open bookings. The public-launch **NO-GO** decision remains unchanged.

## 1. Executive decision

Keep TIMOVO's four-market strategy, but roll out sequentially:

1. Ado-Ekiti (Ekiti) — first controlled car-ride pilot candidate.
2. Akure (Ondo) — second, subject to Ondo's vehicle and commercial-motorcycle rules.
3. Abuja (FCT) — third, after FCT operator, vehicle and driver certification checks.
4. Lagos — fourth, after the more extensive e-hailing, driver-training, vehicle-inspection and permit requirements are completed.

Do not announce a launch date or accept public bookings until the relevant city/service-mode gates are evidenced. Motorcycle parcel delivery remains a core TIMOVO service, but it must not be activated before courier licensing, rider registration, insurance, safety, route and proof-of-delivery controls are verified.

## 2. Local competition and market signals

### Ado-Ekiti

Public business listings show a real local transport and delivery ecosystem, including:

- **Transporta** — local transportation service, Adebayo Street.
- **Kwikky Cab** — locally listed cab/transport service, Fayose Ultramodern Market.
- **Wise Ride Executive Corporate Ride** — local transport listing.
- **Millennium Logistics & Transport Services** — courier/delivery listing at the Central Bus Terminal near Oja Oba.
- **Ojistle Logistics Service** — delivery/logistics listing around New King's Market / Ado–Ikere Road.
- **Evergreen Global Logistics** — courier/logistics listing around Oja Oba.
- **Kwikky Errands** — local dispatch/errand listing around Fayose Market.

These listings are competitor leads, not verified operating audits. Their published ratings and phone numbers can change. No reliable current public price list was located for like-for-like local rides or same-day parcels. Do not invent a TIMOVO fare or claim it is cheaper from this desk review.

A 2024 article described a gap in app-based ride-hailing in Ekiti, but it is too old to establish the current competitive position. Confirm current app availability and actual driver coverage directly before using that claim in marketing.

### Competitive positioning TIMOVO can credibly build

- FairFare cost floors to prevent knowingly uneconomic driver offers.
- Driver-set fares with no passenger counteroffer loop; accepted price stays locked.
- Clear passenger comparison of verified driver, vehicle, colour and plate details.
- Live trip updates, trip sharing, safety reporting and structured support.
- Motorcycle parcel tracking, recipient PIN and proof of handover once legally activated.
- Clear driver net, platform fee and payout reconciliation.

Do not advertise these as a guarantee of perfect safety, guaranteed driver profit, instant pickup or nationwide coverage.

## 3. Regulatory findings that affect launch

### Motorcycle parcel delivery — NIPOST CLRD

NIPOST's Courier & Logistics Regulatory Department says courier, express-delivery and logistics operators require a valid CLRD licence, regardless of company size or transport mode. Its published categories distinguish:

- Regional licence: operation within a geopolitical zone; published service-level fee ₦2,000,000.
- National licence: nationwide operations; published service-level fee ₦3,000,000.
- Special SME licence: up to five motorbikes for a business delivering its **own customers'** goods; it does not authorise paid third-party courier services. Published fee ₦250,000.

TIMOVO's proposed third-party parcel marketplace should not assume it qualifies for the Special SME category. Ekiti, Lagos and Ondo are in the South-West; Abuja is in the North-Central. Obtain written CLRD confirmation on the exact licence category and geographic scope before budgeting or taking third-party parcel orders. The current published SLA says 30 days from a complete application; confirm the current fees and requirements with CLRD before payment.

Official sources:
- https://clrd.nipost.gov.ng/courier-license
- https://clrd.nipost.gov.ng/license-categories
- https://clrd.nipost.gov.ng/license-application
- https://clrd.nipost.gov.ng/sla
- https://nipost.gov.ng/wp-content/uploads/2025/08/CLRD-REGULATION-2020.pdf

### Ekiti — commercial motorcycles

Ekiti State's July 2026 government bulletin said private and commercial motorcycle riders and tricycle operators were directed to register and undergo biometric capture, with a riding permit after screening. The announced registration window began 6 July and the stated deadline was 18 July 2026. TIMOVO must obtain confirmation of the current registration process and evidence of each rider's valid state permit before motorcycle parcel activation.

Source: https://www.eksginfo.ng/2026/07/01/ekiti-directs-okada-tricycle-operators-to-register-undergo-biometric-data-capture-latest-by-july-18/

### Ondo — commercial motorcycles and vehicle inspection

A March 2026 report described an Ondo commercial-motorcycle restriction from 7 p.m. to 6 a.m. and rider registration/certification requirements. Treat the restriction as a serious operating constraint, but confirm the current written order, scope and exceptions directly with the Ondo Ministry of Transport / relevant security authority before configuring dispatch hours. Do not assume parcel riders are exempt.

Ondo's official vehicle-inspection procedure requires vehicles to pass inspection and receive a roadworthiness certificate. The state lists its Akure VIO inspection centre along Ijapo Road.

Sources:
- https://gazettengr.com/insecurity-ondo-bans-commercial-motorcyclists-from-night-operation/
- https://ondostate.gov.ng/documents/page/vehicle-inspection-procedure

### Lagos

Lagos has specific e-hailing oversight. Government reporting and official services identify driver certification through LASDRI, vehicle registration, inspections/roadworthiness and commercial hackney-carriage permits as relevant compliance areas. TIMOVO must confirm the current platform/entity permit requirements with the Lagos Ministry of Transportation and complete driver and vehicle certification before operating there.

Sources:
- https://www.channelstv.com/2025/08/10/lagos-orders-mandatory-checks-for-e-hailing-drivers/
- https://numberplates.mvaa.lagosstate.gov.ng/services
- https://lagosstate.gov.ng/transport

### Abuja / FCT

FCT driver guidance published by Bolt identifies a hybrid vehicle licence for e-hailing, a driver certification card and a hackney permit. The FCTA has also reaffirmed its transportation enforcement authority. TIMOVO must confirm the current requirements directly with the FCT Transportation Secretariat / DRTS, including any service-support-entity/operator approval and fleet conditions, rather than relying solely on another platform's guidance.

Sources:
- https://sites.google.com/bolt.eu/bolt-nigeria/ng-drivers-fct-ride-hailing-regulations
- https://von.gov.ng/fcta-reaffirms-traffic-enforcement-warns-illegal-operators/

## 4. Live TIMOVO readiness snapshot

Queried the production Supabase project on 23 December 2026:

| Readiness measure | Live result |
|---|---:|
| Active Nigerian service-town directory entries | 31 |
| Driver applicants | 1 |
| Approved drivers | 0 |
| Pending drivers | 1 |
| Registered vehicles | 1 |
| Approved vehicles | 0 |
| Fresh verified FairFare fuel records | 0 |
| City/service-mode compliance reviews | 0 |
| Compliance audit events | 0 |
| Active confirmed NGN payout recipients | 0 |
| Completed trips | 0 |
| Bookings | 1 cancelled |
| Support cases | 0 |

**Important:** the 31 active service-town records are directory entries, not evidence that 31 markets are legally approved or operationally staffed. The first four markets need separate car-ride and motorcycle-parcel approvals. No compliance evidence has yet been recorded.

## 5. Launch gates — required before accepting real trips

### Car ride-hailing, per city

- Written confirmation of applicable platform/entity, driver and vehicle permits.
- Passenger, driver and third-party insurance/liability coverage verified.
- Approved driver identity, current driving licence and background/safety checks.
- Approved vehicle registration, roadworthiness and insurance documents.
- Complete driver cost profiles and fresh, independently verified local fuel prices for FairFare.
- Route-provider coordinate/privacy/licence approvals and production configuration.
- Paystack business activation, verified webhook, successful sandbox payment and payout reconciliation; confirmed driver payout accounts.
- Live support staffing, escalation coverage, incident procedures and emergency contacts.
- Controlled end-to-end tests for booking, assignment, trip tracking, cancellation, payment, refunds and payouts.

### Motorcycle parcel delivery, per city

All car/driver safeguards that apply, plus:

- Written CLRD licence category and territorial scope for third-party courier services.
- State/FCT rider registration, permits and any local operating-hour restrictions.
- Motorcycle-specific insurance and goods-in-transit/liability cover.
- Approved rider, current licence, approved motorcycle and required documents.
- Prohibited/restricted-items policy, parcel acceptance checks and declared-value limits.
- Recipient contact privacy, cryptographic PIN handover, failed-PIN lockout and proof-of-delivery audit.
- Motorcycle route provider approval, billing, privacy notice and safe operating procedures.

### Security and infrastructure

- Enable Supabase leaked-password protection before public launch.
- Verify backup and restoration procedure, webhook retry/reconciliation, rate limits, monitoring and incident response.
- Keep route-provider approval flags disabled until privacy, licensing and billing reviews are completed.
- Confirm production and preview secrets are scoped correctly without exposing secret values.

## 6. Controlled pilot design

Once Ado-Ekiti's car-ride gates are evidenced, run an invite-only pilot before public launch:

- Recruit and fully verify a small initial cohort of drivers; do not count applicants as available supply.
- Invite a limited passenger cohort and restrict service hours/coverage to the approved operating area.
- Test real pickup reliability, route accuracy, fare-floor accuracy, cancellations, support response, payment reconciliation and driver net earnings.
- Review incidents and complaints daily; pause immediately for unresolved serious safety or payment issues.
- Expand to Akure, Abuja and Lagos only after separate market sign-off.

Suggested pilot scorecard (targets to agree before pilot, not claims about current performance): 100% verified drivers and vehicles; 100% payment/payout reconciliation; 100% parcel handover proof; at least 90% on-time pickups; and no unresolved serious safety incident.

## 7. Final recommendation

**Current decision: NO-GO for public launch.**

Ado-Ekiti remains the most practical first pilot candidate, but there are no approved drivers, approved vehicles, fresh verified fuel records, confirmed payout recipients or completed compliance reviews in the live project. Parcel delivery also has a material NIPOST licensing question and state-specific rider requirements. The published NIPOST licence fees make this a real funding and legal-planning item, not a software task.

Keep building and recruiting, but do not activate public bookings or advertise parcel delivery as available until the evidence-backed city/service-mode checklist is complete. TIMOVO's app being deployed is not the same as a transport operation being ready.

## 8. Implemented launch-readiness control

The Admin Control Tower now has a live, MFA-protected four-market launch snapshot. It displays car and motorcycle compliance separately, counts approved drivers and vehicles, current licence/document status, fresh target-market fuel coverage, confirmed payout recipients, completed trips and compliance audit activity. The Ado-Ekiti pilot candidate checks now require the same driver/vehicle to have current documents, a complete FairFare cost profile, a fresh local fuel record and an active confirmed NGN payout recipient. Missing evidence remains a blocker; the dashboard cannot manufacture approvals.

The snapshot is deliberately a **NO-GO / review aid**, not a dispatch switch or substitute for external approvals. Route-provider privacy/licensing/billing gates, NIPOST licensing, Paystack activation and Supabase leaked-password protection remain explicit external checks.

## 9. NIPOST licensing clarification and dispatch enforcement

Current CLRD guidance (checked 23 December 2026) defines regional licences by geopolitical zone. Ekiti, Lagos and Ondo are in the South-West; Abuja FCT is in the North-Central zone. The published fee schedule lists Regional at ₦2,000,000, National at ₦3,000,000 and Special SME at ₦250,000. The SME category is restricted to a business delivering its own customers' goods, not a courier platform offering third-party delivery for a fee. A national licence also carries a six-state office/infrastructure footprint requirement across all six geopolitical zones. The likely categories for TIMOVO's four-market courier scope therefore need written CLRD confirmation; do not assume two regional licences or pay any fee before the regulator confirms the category and documentary requirements.

Official CLRD enquiry channel:
- Email: clrd@nipost.gov.ng
- Phone: 08149322933, 09152384417 or 08097136584
- Contact page: https://clrd.nipost.gov.ng/contact
- Licence categories: https://clrd.nipost.gov.ng/license-categories
- SLA and fee schedule: https://clrd.nipost.gov.ng/sla

The published application requirements include CAC incorporation with courier/logistics business objects, office evidence, a business plan, goods-in-transit insurance, evidence of prescribed minimum share capital or bond, and other supporting materials. The CLRD site currently states a 30-day service timeline for a complete application. Confirm current requirements directly before spending.

**Dispatch enforcement is now implemented in Supabase:** driver fare-offer insertion and the first driver assignment are blocked unless the matching city is active and all eight compliance checks for that exact service mode have been marked approved/not-required with supporting notes. Car rides and motorcycle parcels are checked separately. Existing assigned trips are not stranded by a later compliance-record change. The current compliance table contains zero reviewed city/service rows, so new driver offers and assignments are blocked in every city until an authorised administrator records real evidence. Passenger requests can still be created; no false availability is shown as approval.

This database gate is a software control, not a substitute for the actual NIPOST licence or state/FCT permits. Motorcycle parcel delivery remains unavailable until the relevant CLRD authority and local approvals are documented.


## 10. Engineering security fix — parcel recipient PIN lockout (23 December 2026)

A transaction-semantics defect was found in the original delivery RPC: it incremented `pin_attempts` and then raised an uncaught exception. PostgreSQL rolled back the update with the statement, so the intended five-attempt lockout could be bypassed by repeated wrong PIN submissions.

**Correction deployed to the database:** the RPC now returns a structured JSON result for wrong PINs and locked PINs instead of raising after the counter update. The row is locked while checking attempts, each invalid six-digit PIN (including malformed or missing values) increments the counter, the fifth failure leaves the record locked, and the driver UI displays remaining attempts. Authentication, assignment and invalid state-transition failures still raise permission/transition errors. The recipient PIN remains private and is masked after successful handover.

The regression test is now part of the GitHub Actions workflow on both pushes and pull requests. Workflow run 2383 completed successfully, including the parcel delivery PIN test.

This is a software control only; it does not authorise parcel operations. City/service compliance reviews remain empty, so new parcel driver offers and assignments remain blocked until real NIPOST and local regulatory, rider, insurance, safety and support evidence is recorded.

## 26 December 2026 — profile photo persistence regression coverage

The isolated profile-save regression workflow passed in GitHub Actions run **51960763392** on `fix/compliance-evidence-lifecycle`. In addition to the existing profile-save, identity, account-switch and reload checks, the test now executes the real profile-photo change handler against a synthetic Storage/Database harness, confirms the uploaded avatar URL is saved to the synthetic `profiles` row, then creates a fresh page context and confirms the profile loader restores the avatar and name from that row.

This strengthens coverage of the reported “photo/name disappears after refresh” failure path, but it is still a deterministic synthetic test. It does **not** prove the hosted Supabase bucket policy, real iPhone photo conversion/upload, real production RLS, browser cache behaviour or a real passenger/driver account across a physical-device refresh. Those remain explicit device and hosted-environment checks; no production data was read or changed by this regression test.



## 26 December 2026 — single-session and trip-flow regression coverage

GitHub Actions run **51961090170** completed successfully on `fix/compliance-evidence-lifecycle`. It passed inline-JavaScript parsing, authenticated Edge Function type checks, isolated PostgreSQL tests for scheduled passenger/driver reminders, immediate and scheduled unassigned-booking expiry, cancelled-booking refund visibility, profile save/refresh persistence, and parsing/execution of the live-session RLS migration in an isolated database.

A separate core trip-flow contract check has been added to the product reliability workflow. It asserts account-scoped passenger booking history and acceptance, driver verification/vehicle/licence/operating-area availability gates, booking-scoped two-way trip chat with uncertain-send reconciliation and realtime polling fallback, and server-issued FairFare enforcement. The workflow run triggered by this addition is still in progress; no pass is claimed yet.

The iOS simulator job from native build run **51957362448** ended **cancelled**. Android debug build succeeded, but neither result establishes physical-device readiness. iOS build, signed store builds, device testing, deep links, push notifications, background location, offline/network-loss handling and permissions remain outstanding.

The product reliability workflow then completed successfully in GitHub Actions run **51961121644**. All listed checks passed, including the newly added passenger booking, driver availability, FairFare and two-way trip-chat contract test. This remains automated contract/static and isolated-database validation, not a real passenger/driver/admin end-to-end session on a hosted environment or physical device.

## 26 December 2026 — backup completeness preflight hardening

The Supabase CLI backup verifier previously required data for the two anchor application tables plus selected Auth/Storage tables, but did not automatically require a data section for every public table present in the schema export. It now derives the complete public-table set from the exported schema and fails closed if any such table is absent from the data-only export, while retaining explicit Auth/Storage metadata checks and managed-schema DDL exclusions.

Added a synthetic regression proving that a public table such as `public.trip_messages` cannot silently be omitted from the data export. The backup code-validation workflow was also corrected to compile the current repository files (its previous compile step referenced deleted verifier files) and now runs on `fix/compliance-evidence-lifecycle`.

GitHub Actions run **51961352125** passed script compilation, all isolated backup unit tests and workflow YAML validation. This validates the preflight logic only; it does not run a production export, send data to Dropbox, or prove a full independent project recovery. The manual production backup remains disabled pending explicit approval and completion of the Auth/Storage recovery plan.

A further synthetic Storage-export regression now exercises pagination across 101 objects (two listing pages), verifies both offsets are requested, and validates the resulting archive manifest and every object hash. GitHub Actions backup code validation run **51961521783** passed compilation, all isolated backup tests (including the 101-object pagination case), and workflow YAML validation. Backup component validation run **51961521788** also passed. These are synthetic tests only; no live Storage export or customer data access occurred.

**Additional recovery and payment-security findings — 26 December 2026:** the schema-only hosted snapshot was successfully restored into a disposable local Supabase stack in GitHub Actions run **51961648581**. Synthetic Auth users, application records, TOTP factor data, sessions, refresh-token records, Storage metadata and private object bytes passed the local restore comparisons and access checks. This remains a synthetic recovery rehearsal; GoTrue sign-in against the restored database, Auth encryption-root-key continuity, production signing-key continuity and hosted project settings recovery remain unproven. The schema snapshot workflow is now manual-only with a required confirmation defaulting to false; guard tests and backup CI passed in run **51962201015**.

A broader read-only audit found that both driver payout endpoints lack the shared explicit live-payment gate. Payout initiation also accepts a missing provider domain and does not require an exact verified transfer code; OTP finalization additionally lacks an atomic finalization claim and safe uncertain-timeout reconciliation. These are release blockers documented in docs/PAYMENTS_REFUNDS_TEST_AND_RELEASE_PLAN.md. Neither payout endpoint was changed. Live payouts remain prohibited; public launch remains NO-GO.

**Native build milestone — 26 December 2026:** GitHub Actions run **51962661479** successfully built and uploaded both the Android debug APK and unsigned iOS simulator app. Artifacts are workflow-run outputs, not signed store packages or proof of real-device operation. The current Capacitor configuration still loads the hosted Cloudflare Pages app remotely, and the bundled www/index.html is only a connectivity placeholder; native offline-first operation, device permissions, push notifications, background location and signed distribution remain unverified. Run **51962661531** passed the product reliability workflow on the same source revision before the subsequent documentation-only preview-boundary update.

**Phone preview workflow correction — 26 December 2026:** docs/PHONE_PREVIEW_CHECKLIST.md previously referred to a Netlify Deploy Preview, which is not TIMOVO's deployment platform. It now correctly requires the current commit's Cloudflare Pages preview URL and explicitly prohibits Netlify as a TIMOVO deployment/preview target. A CI guard test was added at scripts/test_phone_preview_checklist.mjs and passed in product reliability run **51963055712**. No preview, production deployment or customer-data operation was performed.


**Native runtime dependency audit — 26 December 2026:** A source inspection confirmed that `capacitor.config.json` points the native WebView to `https://timovo.pages.dev`; the packaged `www/index.html` is only a branded connectivity placeholder. The production app's main `index.html` loads Supabase JS from jsDelivr and dynamically loads Leaflet/map assets; therefore a successful Android/iOS compile does not create a self-contained offline app. The app currently uses browser geolocation (`getCurrentPosition`/`watchPosition`) and browser microphone capture (`getUserMedia`/`MediaRecorder`); the inspected source contains no Capacitor push-notification or local-notification plugin integration. Background location continuity, push delivery, native permission behavior, offline trip workflows and real-device lifecycle handling are not proven by simulator/build checks. Do not replace the remote URL with the placeholder or claim offline readiness: first establish an isolated staging backend, bundle and version runtime dependencies safely, add native permission/push/location integrations with platform-specific tests, and validate network-loss/reconnect behavior on real devices. No source runtime or native configuration was changed during this audit.


**Hosted Supabase staging and security-advisor audit — 26 December 2026:** Read-only inspection of project `xgtqeoeuxlvqwyqyolki` found only the default `main` Supabase branch; no separate hosted staging branch is available. The production project remains the only hosted database target, so real passenger/driver/admin end-to-end testing must wait for an isolated staging backend. Creating a hosted Supabase branch can incur charges and was not attempted. The read-only database inventory showed RLS enabled on the listed public application tables; no writes, migrations, branch creation or deployments were performed.

The Supabase security/performance advisor reported: one anon-executable SECURITY DEFINER RPC (`public.get_public_trip_share(text)`), 80 authenticated-executable SECURITY DEFINER RPCs, leaked-password protection disabled, 13 RLS initialization-plan performance warnings and two multiple-permissive-policy warnings. Targeted read-only source inspection of `admin_claim_driver_payout_transfer` and `admin_claim_trip_refund_submission` confirmed explicit active-session, admin allow-list and AAL2 MFA checks before their state changes; the advisor's EXECUTE warning alone does not establish an authorization bypass. The public trip-share RPC validates a 64-character hexadecimal token, requires an unrevoked/unexpired share and active trip, and returns limited trip fields plus only a fresh driver location. Its public-token entropy, revocation lifecycle and abuse/rate limiting still require dedicated verification. The remaining SECURITY DEFINER functions have not all been individually audited; do not blanket-revoke grants or change function security modes without tracing each intended caller and authorization path. Leaked-password protection and the RLS performance warnings remain hardening items. This was a read-only production inspection; no settings, grants, policies, data or functions were changed.


**SECURITY DEFINER grant triage refinement — 26 December 2026:** A read-only catalog query classified the 80 authenticated-executable SECURITY DEFINER functions: 62 contain a direct admin-role marker, 79 contain an identity/session marker, and the sole function with no such marker is `get_public_trip_share(text)`, the intentionally public, token-gated trip-sharing endpoint described above. This is only a source-marker triage, not a complete authorization proof; nested helper behavior, argument validation, grants and each function's intended caller still require review. It does, however, narrow the immediate manual-review queue: prioritize the 18 functions without a direct admin-role marker, then verify the 62 direct-admin functions enforce the intended MFA/session level and least-privilege grants. No grants or functions were modified.


**SECURITY DEFINER review — function-body spot checks — 26 December 2026:** Read-only inspection of the 18 authenticated-executable SECURITY DEFINER functions without a direct admin-role marker found that the user-facing trip-share, trusted-contact, passenger booking/review/safety, driver trip/availability, parcel-status and parcel-delivery functions apply active-session and ownership/role checks in their function bodies. The two FairFare read-only guide functions require the passenger role and return aggregate fare bands only when at least ten comparable completed trips exist. The routing quota helper checks `auth.uid()` and applies a per-user rate limit; the calling FairFare Edge Functions separately validate the active TIMOVO session and driver identity. One limitation: direct invocation of that quota helper with a still-valid Supabase JWT after TIMOVO session revocation can consume that user's own rate-limit allowance, but cannot itself issue a route or fare; consider adding the active-session check for consistency. The 62 functions with admin-role markers were also spot-checked: the reviewed admin functions call `public.assert_admin_mfa()`, whose definition requires JWT AAL2 and an `admin_users` allow-list entry; the helper itself is not executable by `anon`. These source checks narrow the advisor's broad SECURITY DEFINER warnings but do not replace a full per-function grant, caller, helper and negative-authorization test suite. No production function, grant, policy or data was changed.


**Admin RPC MFA coverage clarification — 26 December 2026:** The SECURITY DEFINER warning population includes ordinary passenger/driver RPCs that mention the admin allow-list only to explicitly exclude administrators; it must not be conflated with administrator-only RPCs. A focused catalog query over all 29 authenticated-executable, SECURITY DEFINER functions whose names begin `admin_` found that all 29 check the active TIMOVO session; 11 call `public.assert_admin_mfa()` and 18 contain a direct AAL2 check. The shared helper itself checks JWT AAL2 and membership in `public.admin_users`, and cannot be executed by `anon`. A further source query found no `admin_*` function in this set missing both the shared helper and direct AAL2 marker. This materially narrows the administrator MFA concern; remaining work is to test the 29 RPCs' exact object-level authorization, input validation, least-privilege grants and failure paths, rather than weakening or revoking their existing access wholesale. No production changes were made.


**FairFare direct quota session hardening — 26 December 2026:** Read-only hosted catalog inspection confirmed that `fairfare_consume_route_quota()` is SECURITY DEFINER, not executable by anon, and previously checked only `auth.uid()` before its per-user quota upsert. Added development migration `20261226163900_fairfare_quota_active_session.sql` (commit `7463e4c52d87a64245904b7d79fa27e05663f1ed`) to fail closed when `private.timovo_session_is_active()` is false. The function signature, existing ACL, ownership and quota calculation are intended to remain unchanged; CREATE OR REPLACE preserves existing ACL/ownership. This is a prepared migration only: no production application, isolated migration execution, direct RPC negative test, or CI success is claimed. Release verification must include revoked-session denial, anonymous denial, active-user allowance, per-user isolation and the existing rate-limit boundary.

**Public trip-share review:** The anonymous token lookup validates a 64-character lowercase hexadecimal token, hashes it before lookup, requires unrevoked/unexpired token and active booking, and exposes location only when recent. The function itself has no explicit lookup throttle. Do not add an in-memory or account-based limiter to this anonymous RPC without an abuse-control design that accounts for legitimate recipient polling, distributed traffic and privacy; review gateway-level rate limiting and public response minimization before release. No live token was queried and no production settings were changed.



**FairFare isolated regression verification — 26 December 2026 (supersedes the pending-test status above):** GitHub Actions run [51977007427](https://github.com/XpensiveMide/Timovo/actions/runs/51977007427), workflow run #722, completed successfully on commit `e09d7f3c1a3e638dce8c7ba97ceae445f8a2cd9e`. The dedicated `fairfare-quota-regression` job applied the actual migration in disposable PostgreSQL 16 and verified anonymous and revoked-session denial, no quota consumption by denied callers, ten allowed requests followed by denial, independent per-user quota, expiry reset, security-definer preservation and expected execute privileges. The companion validation job also passed. Read-only hosted inspection confirmed the session helper returns false for missing user/session IDs, malformed session UUIDs, and absent matching auth.sessions rows; it uses EXISTS and therefore returns a non-null boolean. The test uses a synthetic session-helper fixture rather than hosted Auth; a full GoTrue integration remains a separate release check. No hosted migration, grant, production data or deployment was changed.



**Protected payout-finalization source audit — 26 December 2026:** Read-only GitHub inspection of `supabase/functions/admin-finalize-driver-payout/index.ts` confirmed the following release blockers (the protected source was not edited):
1. The handler checks queue status `otp` but does not atomically claim/serialize finalization before the provider call. Concurrent requests can reach the provider for the same transfer; database event idempotency does not eliminate duplicate provider calls. Add an atomic finalization claim/lease with a unique attempt token and test concurrent requests before enabling live payout.
2. Provider finalize and verify requests time out after 12 and 10 seconds respectively. Timeout returns 202 but leaves the queue eligible for another OTP attempt; ambiguous outcomes need a locked reconciliation state, not blind retries.
3. The secret-key domain is inferred with `startsWith` and the provider domain is optional (`tx.domain && ...`). Use the shared strict key parser, explicit live gate before the mutation, and mandatory exact provider domain. Missing domain must fail closed.
4. Verification falls back to the existing database transfer code when the provider omits its code. Require exact non-empty provider code equality before recording any status; also require exact reference, integer minor-unit amount, currency and recipient identity.
5. Recipient lookup selects only recipient code by driver. Scope to Paystack, active NGN recipient, and require a single verified row. Confirm recipient identity against the stored transfer snapshot, not merely a mutable current recipient.
6. Provider finalize errors are surfaced as OTP failure without distinguishing definitive rejection from transient or ambiguous responses. Treat ambiguous responses as reconciliation-required; avoid exposing raw provider text and avoid claiming a retry is safe.
7. Require monotonic, idempotent event transitions under database lock; webhook and finalizer must converge on the same verified provider identity and must not regress success or duplicate accounting.
These are source-review findings, not proof of an actual duplicate payment or provider exploit. Required isolated tests: concurrent OTP requests, timeout after provider acceptance, malformed/missing domain/code, mismatched reference/amount/currency/recipient, stale recipient, duplicate webhook/finalizer events, and terminal-state non-regression. No live provider request, production mutation, or protected-file edit was performed.



## 26 December 2026 — FairFare motorcycle quota and public trip-share RPC audit

A read-only production catalog inspection confirmed:

- `public.fairfare_consume_motorcycle_route_monthly_quota()` already fails closed unless `auth.uid()` is present and `private.timovo_session_is_active()` is true. It additionally requires the caller to be an approved, available driver and atomically increments a shared monthly usage counter only while below 700. No change is indicated by this inspection.
- `private.timovo_session_is_active()` returns false for a missing user, missing/malformed JWT session ID, or session ID not found in `auth.sessions` for the authenticated user.
- `public.get_public_trip_share(text)` accepts a 64-character lowercase hex token, hashes it for lookup, requires an unrevoked/unexpired token and an active trip status, and only returns driver coordinates when the location timestamp is within the freshness window. It does not itself impose a per-token or per-source request rate limit.

Public trip-share abuse protection remains an open item. Because this RPC is used by the public trip-link experience, do not revoke anonymous access or change the page's data path without first implementing and testing a compatible edge-proxy path. A gateway-only rate limit is insufficient while clients can call the RPC directly. Before changing this path, confirm its current grants and all client call sites, then design a compatible server-side request path that rate-limits by a privacy-preserving combination of token digest and source/network signal, avoids logging raw tokens, preserves link expiry/revocation and location freshness, and has abuse/availability tests. Do not use live share tokens in testing.

This audit was read-only. No production RPC, grants, customer trip, share token, database setting, or deployment was modified.


## Hosted Supabase security-advisor follow-up — 26 December 2026

A fresh read-only `get_issues` check on the connected hosted project reports:

- 1 anonymous-executable SECURITY DEFINER function: `public.get_public_trip_share(text)` (the already documented staged trip-share cutover).
- 80 authenticated-executable SECURITY DEFINER functions. This is a review inventory, not proof that all are exploitable; each function's internal authorization and client callsites must be assessed before any grant change.
- Leaked-password protection disabled.
- 13 RLS initialization-plan warnings, 2 tables with multiple permissive policies, 16 RLS-enabled tables with no policies, 29 unindexed foreign keys, and 56 unused indexes.

A read-only `pg_policies` inspection of the two multiple-permissive-policy tables found the current policies are distinct SELECT paths:
- `driver_payout_ledger`: administrators can read the ledger, and each driver can read their own rows.
- `parcel_delivery_claims`: active-session AAL2 administrators can read all claims; active-session claimants and booking participants can read their related claim rows.

These OR-combined policies appear to encode separate intended access paths rather than an obvious broad-access defect. Keep them unchanged unless a callsite/data-access review finds a real overexposure. The private-schema tables with RLS enabled and no policies are not automatically defects: their private schema placement and grants must be checked before changing policy posture. Likewise, unused indexes should not be dropped without workload evidence, and foreign-key indexes should be prioritized using query plans and write cost.

No database changes or Auth setting changes were made. The next review order is: (1) close the anonymous trip-share RPC exposure via the staged rollout; (2) complete payout OTP atomicity; (3) review the 80 SECURITY DEFINER functions by authorization family; (4) enable leaked-password protection after confirming the intended Auth policy; (5) address RLS init-plan and indexing findings with measured query plans.
