# TIMOVO — Network Build Execution Plan
**Version:** 1.0 | **Prepared:** 25 December 2026
**Status:** Repository planning and engineering control document. This does not authorise production changes, live payments, public dispatch, regulatory applications or launch.

## 1. Non-negotiable product contract

1. One TIMOVO account and shared trust layer, with strict role and record isolation.
2. Driver chooses and submits one final fare; passenger accepts or declines. No passenger-first bidding or endless counteroffers.
3. Car ride-hailing and motorcycle parcel delivery are both core product lines. Each has its own city/service compliance gate and operational readiness criteria.
4. Driver eligibility, current vehicle documents, location freshness, active-trip limits and city/service compliance are enforced server-side at every critical transition—not merely hidden in the interface.
5. Passenger sees assigned driver's identity and vehicle make, model, colour and registration before pickup.
6. Every ride and parcel has a traceable lifecycle, clear payment state, human support route and evidence-backed dispute process.
7. AI may assist with intent, explanations and support triage; it cannot invent supply, prices, routes, legal approvals or completed actions, and cannot dispatch outside the authoritative booking flow.
8. No fake supply, demand, reviews, earnings, insurance, permits, response times or launch coverage.
9. Preserve all existing accounts, trips, messages, verification records and operational data. Upgrade in place.
10. Production, payments, payouts, compliance approvals and public dispatch remain protected by explicit release gates.

## 2. Evidence-based current baseline

The checked-in repository readiness documents show:

- The operations snapshot dated 11 December 2026 recorded one registered/approved driver, zero approved drivers available, and one registered vehicle. This is a dated snapshot, not a live count.
- The 23 December 2026 service-area audit recorded 31 city entries marked active in the directory, but the database compliance decision was false for all 31 city entries for both car_ride and motorcycle_parcel (62 blocked city/service combinations). An active directory flag is not dispatch approval.
- The current first-wave planning order is Ado-Ekiti, Akure, a bounded Lagos operating area, then Abuja/FCT. Prepare in parallel; activate sequentially by city and service.
- Existing foundations include booking/driver offers, FairFare, scheduled bookings, driver/vehicle verification, trip pickup PIN, trusted contacts, expiring trip sharing, chat, driver earnings read models, local demand aggregates, rewards foundations, parcel manifests/claims/evidence, business transport, intercity quote foundations, support cases and compliance dispatch gates.
- A foundation, migration, feature flag or static contract test is not proof of an end-to-end live customer journey.
- Backup is not proven full disaster recovery until Auth, Storage bytes/configuration and an isolated restore are verified.
- Payout finalisation still has documented atomic-claim/concurrency and ambiguous-timeout recovery blockers. Do not activate live payouts until closed and tested.
- Parcel dispatch remains off until TIMOVO's correct CLRD licence category and all state/local permissions, rider/vehicle approvals, goods-in-transit cover, claims and staffed support are verified.

## 3. Build order — dependency-first, not feature-first

### Track A — protect the platform and prove recovery
**Objective:** Make every future change recoverable and prevent financial or identity corruption.

Build and verify:
- A complete backup inventory: database schema/data, Auth users and settings, Storage object bytes/metadata/policies, functions, triggers, secrets/configuration inventory, scheduled jobs, provider settings and DNS/hosting configuration.
- Encrypted export with secret redaction, integrity manifests, retention and access audit.
- Restore into a separately authorised disposable/hosted environment without touching production.
- Restore verification for user identity linkage, account roles, trip/message records, private files, RLS, triggers, functions and Storage access.
- Document RPO/RTO, backup-age alerts, restore owner and recovery checklist.

Acceptance:
- A fresh isolated restore completes from documented artefacts.
- Representative passenger, driver, trip, parcel and private evidence records retain correct ownership.
- RLS, triggers, functions and private object access behave correctly after restore.
- No production credentials or customer data are exposed to an unapproved environment.
- Restore test is repeatable and logged.

**Current disposition:** Not proven complete. Keep backup approval off and do not describe account recovery as complete.

### Track B — one canonical identity and operating lifecycle
**Objective:** Every participant and service uses one consistent account, permission and case model.

Build and verify:
- Role-specific workspaces without duplicating identity or leaking private profile data.
- Account-switch/session isolation and active-session enforcement.
- Driver applications, vehicle arrangements, document verification and expiry/suspension lifecycle.
- Business accounts and approved booker/member roles with least privilege.
- One support case identity linking only authorised booking/shipment/payment evidence.
- Account deletion/export/consent rules that respect legal retention and dispute holds.

Acceptance:
- Passenger cannot read driver-only or admin-only data.
- Driver without an approved current vehicle cannot go online or receive an offer.
- Switching roles/accounts cannot reuse stale profile, vehicle, booking or admin state.
- Suspended/expired credentials deny new work at server boundaries.
- Support sees only cases and evidence authorised to its role.

### Track C — reliable local ride marketplace
**Objective:** A complete ride can be requested, priced, matched, completed and reconciled.

Build and verify:
- Driver availability requires fresh location, approved driver, approved current vehicle, valid insurance/inspection/licence and approved city/service status.
- Driver sees enough route/destination information to make an informed choice.
- FairFare returns an explainable guardrail, not a fabricated quote; driver chooses the final fare.
- Passenger sees final fare and vehicle/driver details before acceptance.
- Fare locks after acceptance; waiting/stop/route adjustments are explicit and recorded.
- Matching handles stale drivers, duplicate offers, expiry, declines, cancellations, no supply and re-match without double assignment.
- Pickup PIN and trip state transitions are enforced by database/server logic.
- Passenger and driver receive clear receipts and a human support path.
- Payment, refund and payout ledgers are reconciled independently; no status is inferred from a button click or provider acceptance alone.

Acceptance:
- Parallel booking/offer attempts cannot assign one driver or booking twice.
- Expired location, document, vehicle or compliance status blocks offer and trip start.
- Fare shown to passenger equals accepted locked fare plus only disclosed, confirmed adjustments.
- Completed ride produces consistent passenger receipt, driver gross-fare record and payment/reconciliation state.
- Cancellation, no-show and dispute tests do not impose automatic unreviewed penalties.
- Complete test passenger and driver journeys pass from sign-in through support resolution.

### Track D — parcel chain of custody (core product, independently gated)
**Objective:** Build a traceable parcel journey without dispatching unlawfully.

Build and verify:
- Sender, recipient, parcel category, size/weight, declared value and handling instructions.
- Prohibited/restricted-goods screening and safe packaging requirements.
- Courier operator classification/licence record; city-specific motorcycle/rider/bike compliance.
- Collection acceptance and custody event, rider assignment, status timeline, recipient notification, handover OTP and proof of delivery.
- Failed attempt, unavailable recipient, damaged/lost parcel, return-to-sender and claims workflow.
- Waybill/receipt, tariff, goods-in-transit cover wording, data retention and customer complaint escalation.
- Business bulk shipment, repeat addresses and shipment history after single-parcel flow is reliable.

Acceptance:
- Sender and recipient see only their parcel; rider sees only assigned active delivery information.
- Recipient OTP cannot be reused, guessed indefinitely or bypassed by client-side state.
- Every custody transition is authorised and timestamped.
- Failed delivery cannot be marked delivered.
- Claim evidence is private, booking-scoped and retained under published policy.
- City/service gate denies dispatch when licence, permit, rider, vehicle, insurance or support evidence is missing/expired.
- Parcel workflow passes end-to-end simulations before public activation.

**Regulatory note:** NIPOST CLRD's current published position says courier/logistics operators require a licence. The Special SME category is limited to own-customer deliveries and does not authorise third-party courier services for a fee. TIMOVO must obtain written classification for its exact platform, custody, payment and contracting model before paid parcel dispatch. Do not assume independent riders or a marketplace label avoids licensing. The published Regional category is limited to one geopolitical zone. Ekiti, Ondo and Lagos are in the South-West, while Abuja/FCT is in the North-Central zone; a South-West Regional licence therefore must not be treated as coverage for Abuja. Ask CLRD in writing whether TIMOVO needs separate licences/categories for the phased geography and actual operator/agent model before committing to application costs.

### Track E — driver prosperity and passenger benefits
**Objective:** Improve both sides without creating unfunded promises.

Driver:
- Earnings ledger separates agreed gross fare, platform fee, tips, adjustments, refunds, confirmed payout and cash-collected amounts.
- Driver sees net estimates with assumptions; gross fares are never labelled take-home earnings.
- Payout history and dispute process; live payout blocked until atomic claims, provider reconciliation, idempotency and timeout recovery are proven.
- Driver demand pulse uses privacy-safe coarse aggregation and minimum cohort thresholds.
- Incentives require prefunding, campaign caps, eligibility, idempotency, anti-fraud and reconciliation.
- Vehicle access/maintenance/insurance/fuel partner offers are opt-in, contract-backed and transparent.

Passenger:
- Booking receipts and fare explanations.
- Rewards accrue only after eligible completed trips and verified payment state.
- Credits/referrals are explicitly funded, capped, expiring and reversible for refunded/fraudulent qualifying trips.
- Family/trusted-contact sharing is consent-based and revocable.
- Service-recovery credits are human-reviewed and separate from refunds, insurance claims and safety cases.
- No permanent discount or guaranteed reward until contribution margin supports it.

Acceptance:
- Driver gross fare is never reduced to fund passenger rewards without explicit disclosed agreement.
- No reward ledger can issue duplicate qualifying awards or become negative.
- No incentive can be paid without a reconciled funding source.
- Passenger sees eligibility, value, expiry and appeal path before relying on a benefit.
- Metrics show repeat use, incremental contribution, redemption cost and fraud—not just points issued.

### Track F — business, fleet and institutional network
**Objective:** Add dependable repeat demand and compliant supply partners.

Build in order:
1. Fleet/vehicle-owner onboarding, ownership/authority evidence and fleet-member permissions.
2. Business passenger accounts with authorised bookers, traveller profiles, cost centres, receipts and monthly statements.
3. Scheduled recurring transport for employers and organisations with dispatch cutoffs and fallback rules.
4. Business parcel accounts, bulk shipments and waybills only after parcel licence and claims gates pass.
5. Verified service partner directory for mechanics, inspection, towing, insurers and fuel/energy providers.
6. School/child transport only after specialist safeguarding, guardian consent, handover controls, driver checks and legal approval.

Acceptance:
- Every partner has a named owner, verified legal identity, signed scope, price/SLA, insurance and complaint route.
- No partner receives more passenger/driver personal data than needed.
- Corporate charges reconcile to individual trips and authorised bookers.
- No lending, insurance underwriting or payment service is represented as TIMOVO-provided unless properly licensed and contracted.

### Track G — Nigerian-first reliability and human support
**Objective:** Make real journeys work under imperfect connectivity and real-world conditions.

Build and verify:
- Retry-safe requests and idempotent transitions; visible pending/offline states.
- Landmark/pickup-pin correction and both-party pickup confirmation.
- Clear cash, transfer and card states; verified payment status only.
- Low-data mode and graceful recovery from GPS loss, app backgrounding, low battery and network interruption.
- Human support case owner, severity, response target, evidence, escalation, outcome and reopen/appeal path.
- Yoruba/Pidgin and other language support only after professional translation and usability testing.
- Real incident staffing and partner escalation before publishing support hours.
- No video or masked-calling UI until a real secure provider, consent, abuse controls, retention and cost model are ready.

Acceptance:
- Dropped connection does not create duplicate bookings, duplicate charges or lost trip state.
- Support case can be followed from submission to resolution with an auditable owner and status.
- Emergency instructions never imply TIMOVO dispatches police/ambulance; users are told to contact Nigeria 112 directly where appropriate.
- Support availability shown in the app matches actual staffed coverage.

## 4. Six opportunity portfolio — priority and release conditions

| Opportunity | Priority | Build now | Must not activate until |
|---|---:|---|---|
| Trusted local rides | P0 | Complete end-to-end ride lifecycle, identity/vehicle display, pickup confirmation, support and dispute evidence | Local operator/vehicle permissions, insurance, verified supply, staffed support, recovery proof |
| Driver-first economics | P0 | Fare transparency, cost assumptions, driver ledger, no passenger bidding, payout security | Tested unit economics; live payout additionally needs atomic claim/reconciliation and explicit owner approval |
| Motorcycle parcels | P1 (core) | Chain-of-custody UX, proof, claims, restricted-goods, admin evidence and city gates | Written CLRD classification/licence, state/local permits, insurance, approved riders/bikes and claims staffing |
| Scheduled/corporate mobility | P1 | Scheduled journey reliability, business account roles, statements and service policies | Verified driver density, contracts, support SLAs, billing and local approvals |
| Fleet and partner ecosystem | P1 | Partner verification, fleet vehicle authority, maintenance/insurance referral directory | Signed contracts, verified providers, consumer disclosures and partner support |
| Nigerian-first reliability | P0 | Offline/retry safety, pickup correction, case ownership, low-data UX and reconciliation | Measured field test results and actual staffed service coverage |

Priority describes dependency order, not a claim that a feature is absent. Existing foundations must be audited and completed rather than duplicated.

## 5. Local network operating model

A network cell is one defined operating zone × service type × time window. Example: Ado-Ekiti car rides during weekday daytime. Each cell has its own supply, demand, compliance and support evidence.

Record for each cell:
- Approved drivers and vehicles; eligible drivers online by 30-minute window.
- Requests, eligible offers, match rate, time to match and pickup ETA accuracy.
- Completion and cancellation by party/reason.
- Driver gross fare, platform fee, driver-reported costs and estimated net per online hour/km.
- Passenger first-to-second-trip conversion and 30/60-day repeat rate.
- Safety reports, support acknowledgement/resolution time and unresolved case count.
- Payment/refund/payout reconciliation exceptions.
- Parcel: first-attempt success, recipient verification, loss/damage, claims and resolution time.
- Contribution margin after payment fees, insurance, support, incentives and operations.

Do not invent universal numerical launch thresholds before a real pilot baseline exists. Set thresholds from documented pilot data, risk tolerance, insurer/regulator requirements and staffed capacity. Registrations cannot substitute for active eligible drivers.

### Density flywheel
1. Recruit a small verified cohort in one contiguous zone.
2. Secure real anchor demand from passengers/employers/businesses.
3. Match reliably and keep driver net economics viable.
4. Resolve early failures quickly and learn from each case.
5. Retain supply through predictable rules, clear earnings and useful partners.
6. Add the next service only when its separate compliance and operating gates pass.
7. Expand to a contiguous zone only after repeat use and service levels are stable.

## 6. Market rollout and independent gates

Current planning sequence:
1. Ado-Ekiti — first controlled car-ride pilot candidate.
2. Akure — second.
3. A bounded Lagos operating area — third.
4. Abuja/FCT — fourth.

This is not launch permission. Prepare all markets in parallel, but enable each city × service mode independently. A city cleared for car rides is not cleared for parcel delivery.

For every city × service combination, retain:
- Authority name and written classification.
- Permit/licence reference, scope, issue and expiry dates.
- Evidence object reference and verification event history.
- Insurance carrier, policy, covered activity/geography, limit and expiry.
- Driver/rider, vehicle and required local registration status.
- Safety plan, emergency response and customer-support coverage.
- Named reviewer, review date and immutable approval/suspension/revocation events.

Expired, suspended, revoked, missing or unverified evidence blocks new offers and first assignment. Existing trips require a separately documented safe-continuation/cancellation procedure; never silently strand a passenger or rider.

## 7. Cross-cutting technical controls

- Database/RPC/Edge Function enforcement is authoritative; browser flags are presentation only.
- RLS must be tested for passenger, driver, fleet member, business booker, support and admin roles.
- Every financial mutation is idempotent and auditable; reconcile against provider truth.
- External provider timeouts are ambiguous until status is queried; never blindly retry a charge, refund or payout.
- Private location and parcel evidence use least privilege, appropriate retention and auditable access.
- Admin actions require active session, appropriate MFA and role allow-list.
- Service-mode feature flags default OFF and cannot override missing compliance.
- Avoid collecting sensitive attributes or inferring identity traits. Matching preferences must be explicit, optional and legally reviewed.
- Every migration needs forward/replay validation, permission tests, regression tests and a documented rollback/forward-fix strategy.
- Do not merge branches wholesale where they contain unrelated/divergent commits; review exact diff and merge base and rebuild narrowly.

## 8. Required regression suite

Before a controlled pilot candidate is considered, automated tests must cover:

1. Passenger booking: request, edit/cancel, fare display, offer expiry, accept/decline and history.
2. Driver: onboarding, no-owned-vehicle arrangement, document expiry, vehicle change, location staleness, offline/online and one-active-trip enforcement.
3. Fare: driver-set quote, FairFare bounds, passenger acceptance, locked fare and adjustment consent; reject passenger-first counteroffer paths.
4. Dispatch: city/service compliance missing, expired, suspended and approved cases; concurrent offer/assignment race.
5. Trip: pickup PIN, arrived/start/completion, stale location, cancellation and no-show evidence.
6. Parcel: sender/rider/recipient ownership, prohibited goods, custody, recipient PIN, lockout, failed delivery, return, evidence privacy and claims.
7. Payments: checkout idempotency, webhook signature, provider reconciliation, refunds, partial refunds, payout single-use claim, concurrent admins and ambiguous timeout.
8. Support: case ownership, participant access, evidence privacy, escalation, resolution and appeal.
9. Rewards/incentives: completed-trip eligibility, prefunding, caps, duplicate/refund reversal and ledger integrity.
10. Recovery: restore identity, records, RLS, Storage objects and provider configuration in an isolated environment.
11. Mobile/resilience: iPhone Safari and supported app shells, low bandwidth, GPS loss, background/foreground, repeated taps and stale sessions.
12. Accessibility/language: contrast, keyboard/screen-reader labels and professionally reviewed translations.

Static source assertions do not replace database integration tests, provider sandbox tests or real device journeys.

## 9. Release gates and prohibited actions

Until explicitly authorised and all prerequisites pass:
- Do not deploy to production or merge a branch that triggers Cloudflare Pages production deployment.
- Do not run production migrations, seed compliance approvals or change service-area flags.
- Do not enable live Paystack charges, refunds or driver payouts.
- Do not execute live provider transfers or submit regulatory payments/applications.
- Do not activate public ride or parcel dispatch.
- Do not claim full disaster recovery before isolated restore proof.
- Do not expose real customer data to a test environment without approval and minimisation.
- Do not turn on rewards, incentives, women-for-women matching, video calls or other gated features just because UI/schema exists.

## 10. Immediate engineering queue

Execute in this order, each as a narrowly scoped branch from freshly checked main:
1. **Recovery completeness:** Auth/Storage/configuration inventory and isolated restore proof. Hard gate for safe production evolution.
2. **Compliance lifecycle:** structured evidence, effective/expiry dates, append-only verification events, suspension/revocation, and server-side checks at driver online, offer, assignment and trip start.
3. **Ride marketplace integration:** full real passenger + driver test journey, concurrency and stale-state coverage; reconcile fare and payment lifecycle.
4. **Payout/refund controls:** close atomic claims, exact provider identifiers, concurrency, ambiguous timeout and lookup-only recovery; no live calls.
5. **Parcel operating model:** obtain written CLRD classification; complete evidence/claims/waybill and state rider controls while dispatch remains off.
6. **Driver/passenger economics:** finish ledgers, cost assumptions, rewards funding and transparent receipts.
7. **Business/fleet partners:** permissions, contracts, billing and support.
8. **Reliability/support:** mobile resilience, staffed case workflow, operational dashboards and measured service-level reporting.

## 11. Change record and verification

For every implementation slice record:
- Main SHA and feature branch base SHA.
- Exact files and migrations changed.
- Tests added and commands/workflow run IDs.
- Results and any untested boundary.
- Whether change is repository-only, preview-only or production-impacting.
- Explicit confirmation that production secrets, customer data, payments, dispatch and compliance approvals were not changed.

A feature is complete only when its user journey, server/database enforcement, security permissions, failure states, automated tests and operational owner are verified. Documentation alone is not implementation, and passing static tests alone is not launch readiness.
