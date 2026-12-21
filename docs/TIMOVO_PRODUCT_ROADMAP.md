# TIMOVO Product Roadmap and Build Record

Last updated: 21 December 2026

## Product identity

TIMOVO is one nationwide Nigerian mobility and delivery platform.

**Slogan:** Every Move, Elevated.

Build a stronger, fairer and safer alternative by combining useful strengths found in Bolt and inDrive without copying either product. TIMOVO must preserve working accounts, bookings, driver applications, verification records and operational data. Product changes are upgrades, not destructive rebuilds.

## Product principles

1. Passenger and driver choice must coexist with intelligent matching.
2. **TIMOVO pricing rule: the driver sets the route price.** Passengers compare available driver-set prices and accept or decline; passengers do not bid, counteroffer, or negotiate the driver's price. Any minimum fare or pricing floor remains private and protected. The current main-branch frontend contains no passenger counteroffer control. The live database audit confirmed that legacy passenger/driver counteroffer RPCs have no EXECUTE permission for anon, authenticated or PUBLIC, and the `timovo_driver_set_fares_only` trigger clears negotiation and counterfare fields on offer writes. The current database therefore enforces driver-set pricing; retain these protections in future migrations and regression tests.
3. Only verified, eligible drivers and currently approved vehicles may receive dispatch opportunities or start trips.
4. AI may interpret and prepare requests, but must not invent availability, prices, routes, drivers or confirmations, and must never silently book or dispatch.
5. Safety, privacy, consent and clear human escalation take priority over growth.
6. Show real service availability by town. Nationwide recruitment does not mean nationwide live dispatch.
7. Keep Paystack in test mode until the full payment/refund/reconciliation path passes end-to-end tests and the owner explicitly approves live mode.
8. Do not fake drivers, trips, reviews, verification approvals, earnings or service coverage.

## Pillar 1 — Smart Marketplace

### Implemented
- Passenger booking and driver-submitted route-price offers.
- The current front-end driver offer flow submits a driver-entered quote. The live database acceptance path uses the original driver quote as the agreed fare; legacy negotiation RPCs are not executable by client roles and a database trigger clears counterfare fields.
- Driver minimum-fare protection in private database storage.
- Driver, vehicle, service-area and document eligibility checks before dispatch.
- Scheduled booking windows and trip lifecycle controls.
- **TIMOVO Balanced Pick:** recommends an eligible offer using a rating prior and fare competitiveness; the passenger remains free to choose another eligible offer.
- Lowest available fare remains visibly distinct from Balanced Pick.
- Passenger previous-trip recovery: cancelled and completed bookings offer **Book this route again**, which prefills the existing booking form with the previous route, journey type and vehicle. Old schedule and map pins are cleared; the passenger must review current details and manually submit. No automatic booking or dispatch occurs.

### Still to build
- Reliable road-route ETA and distance estimates.
- Matching that considers driver destination preferences, service category, acceptance/completion reliability and current position.
- Clear fare transparency, including any future platform fee and driver net amount.
- Re-matching rules after driver cancellation and automatic recovery of a cancelled request when a replacement driver is not available.

## Pillar 2 — Safety Shield

### Implemented
- Driver identity, current licence and vehicle-document checks.
- Driver and vehicle eligibility rechecked before a trip starts.
- Passenger access to assigned driver/vehicle details and trip location when shared.
- Trip chat and emergency guidance, including Nigeria emergency number 112.
- Trip-linked safety reports with incident categories and restricted administrator review.
- **Six-digit pickup PIN:** generated when a driver is assigned; shown only to the passenger; required by the database before the driver can move a trip from arrived to in-progress. Five incorrect attempts trigger a 15-minute lock. The PIN is stored in a private schema with no direct client table access.
- **Trusted contacts:** passengers can save up to five private contacts, call them, or manually open a WhatsApp trip-share draft. The message can include a recent one-time driver-location snapshot; the passenger reviews and sends it.
- **Expiring live-trip sharing:** passenger-controlled bearer links use 256-bit random tokens stored only as SHA-256 hashes. Links expire in 60 minutes by default (15–120 minute supported window), are revocable, and stop resolving when the trip ends. A public viewer can see the route/status and only a driver location updated within the last 120 seconds. No passenger account or unrelated trip data is exposed.

### Still to build
- Route deviation / unusual-stop alerts with configurable thresholds and false-positive safeguards.
- Secure contact notifications when a passenger explicitly chooses to share, with delivery confirmation and opt-out.
- Trip anomaly detection for unusual stops or route deviations, with false-positive safeguards.
- Stronger in-app SOS escalation and a staffed incident-response workflow.
- Lost-property, complaints, appeals and insurance-provider integrations where available and lawful.

## Pillar 3 — Driver Advantage

### Implemented
- Driver application, identity and licence verification.
- Owned, partner, rental and vehicle-arrangement paths.
- Driver availability, service-area selection and live presence controls.
- Driver active-trip workflow and passenger ratings.
- **Driver performance summary:** completed trips, gross agreed-fare volume and average gross fare for the last 30 days. It is explicitly not represented as take-home pay or a payout statement.
- **Completed-trip payment visibility:** drivers can see only the latest online payment state for trips assigned to them, including verified, pending, failed and refunded outcomes. It does not expose payment references or payer details. Cash collection is explicitly not represented as tracked.
- **Weekly driver goals:** drivers can set a weekly completed-trip target and a gross-agreed-fare target, then track real completed trips against the current Nigeria-time week. Gross fare is clearly separated from take-home earnings and payouts.

### Still to build
- Driver earnings ledger showing gross fares, platform fees, adjustments, refunds and actual payouts separately.
- Monthly performance insights and configurable destination/service preferences for matching.
- Demand heat maps based on real, privacy-safe demand.
- Tips, driver rewards and fuel/maintenance partner offers.
- Transparent payout history and dispute resolution.
- Driver destination and preferred-service controls for matching.

## Pillar 4 — Nationwide Mobility Network

### Implemented
- Nationwide location directory and driver recruitment coverage.
- Ride, motorcycle, executive, business, van and truck-oriented service choices in the current booking experience.
- Scheduled rides.
- Town-level activation rules that distinguish rides-enabled locations from recruitment-only locations.

### Still to build
- Full courier and parcel workflows, including recipient handoff confirmation.
- Intercity rides with clear long-distance pricing and driver return-trip preferences.
- Freight and logistics booking, vehicle capacity and delivery proof.
- Fleet and business accounts.
- Shipment tracking and operational support for each service vertical.

## Pillar 5 — AI Concierge

### Implemented
- Cloudflare Pages Function at `/api/ai/chat` using the production Workers AI binding.
- Natural-language journey interpretation.
- Multi-turn journey draft context, with server-side sanitization and allow-listed service/vehicle values.
- Browser speech input/output where supported, with text fallback.
- Explicit passenger review and ordinary booking submission; AI does not create or dispatch bookings.

### Still to build
- Road routing and reliable ETA integration.
- Live driver discovery from verified database results.
- Fare guide retrieval and explicit uncertainty handling.
- Authenticated passenger-only booking-status answers.
- Better language support and voice UX.
- Shared rate limiting, monitoring and privacy-safe operational metrics.

## Pillar 6 — Passenger Benefits and Loyalty

### Available passenger protections and value today
- Passengers can compare driver-published fares and choose which eligible offer to accept; the accepted fare is the driver's original quote.
- Passengers have trip-linked safety reporting, six-digit pickup PIN protection, trusted-contact tools, revocable/expiring trip sharing, trip ratings and access to assigned driver/vehicle details.
- These protections are not a points or cash-rewards programme. A live Supabase audit found no passenger rewards, loyalty, referral, promotion-credit or coupon tables; no points, credits or discounts are currently issued.

### Implemented on the development branch — not live until reviewed and migrated
- **TIMOVO Passenger Rewards foundation:** passenger points balance, lifetime points, tier, referral code and latest 20 points-ledger entries.
- Eligible completed rides earn 1 point per ₦100 of agreed fare, capped at 5,000 points per ride. Referral inviter earns 250 points after the referred passenger completes their first eligible ride.
- Rewards/referral endpoints require a signed-in customer role; the ledger is owner-scoped and client roles cannot write balances or award points directly. The migration is staged in PR #54 and has not been applied to production.
- No cash or discount redemption, ride credits, points expiry, funded campaigns or payout value are active. The points programme is not yet redeemable and must not be advertised as cash-equivalent.
- **Cancelled-trip recovery:** passengers can copy the pickup, destination, journey type, town and vehicle from a cancelled booking into a fresh booking form. The schedule and map coordinates are cleared; the passenger must review details and submit manually. This does not silently create a new booking.

### Still to build
- **Ride credits:** introductory and campaign credits with explicit eligibility, expiry and maximum-use rules, funded by a disclosed promotion budget.
- **Frequent-traveller benefits:** milestone rewards and carefully budgeted offers for repeat passengers.
- **Family and group travel:** passenger-controlled trip sharing and family-friendly booking tools, with clear consent and privacy boundaries.
- **Service recovery:** transparent, human-reviewed credits for qualifying service failures, separate from safety investigations and refunds.
- **Passenger support priority:** clear routes for lost property, cancellations, fare disputes, payment issues and safety reports.

### Financial and fairness safeguards
- Keep passenger rewards separate from the driver's agreed fare; never silently deduct rewards from driver earnings.
- Fund credits from an explicit TIMOVO promotion budget or a disclosed, approved platform-funded offer.
- Set per-user, per-campaign and total-budget caps before activating any reward.
- Award referral and loyalty points only after the qualifying trip is completed and payment status is appropriately verified.
- Publish understandable terms, expiry dates, reversal rules for refunded or fraudulent trips, and a support appeal path.
- Start with modest, measurable campaigns; do not promise permanent discounts or rewards before unit economics support them.
- Measure repeat-trip rate, redemption cost, contribution margin, fraud rate and passenger satisfaction before expanding.

## Driver Safety — SafeDrive Mode

### Planned — not yet implemented
- Do not show actionable booking cards or accept/decline controls while the driver is moving.
- Queue incoming requests and provide at most one brief notification: “A new request is waiting. Stop safely to review.”
- Require a reliable parked/safe state before revealing request details and enabling acceptance. A speed reading of zero by itself is not proof that a vehicle is safely parked.
- Do not allow voice acceptance, typing or reading passenger messages while moving; hands-free voice must not become a way to accept bookings while driving.
- Suppress new booking offers while the driver has an active trip, except for emergency and operational communications.
- Keep emergency/SOS access available without requiring the driver to browse or type.
- If movement status is unavailable, stale or uncertain, fail safely by keeping requests queued.
- Permit turn-by-turn navigation and concise safety-critical prompts; avoid distracting promotional or repeated alerts.
- Provide short preset passenger updates only when legally and safely usable; otherwise prompt the driver to respond after stopping.

### Implementation and validation requirements
- Browser geolocation speed is not sufficiently reliable to be the sole safety gate. Evaluate native iOS motion/activity signals and Android activity recognition when native apps are developed.
- Validate false-positive and false-negative movement detection, device permission denial, GPS loss, background operation and low battery.
- Review local road-safety and distracted-driving requirements before enabling voice or vehicle-integrated controls.
- Do not describe SafeDrive as active until the client and server-side dispatch gates, tests and operational monitoring are shipped.

## Payments and launch controls

- Paystack integration remains in test mode.
- No live charges, driver payouts or production settlement claims until end-to-end checkout, webhook verification, refund and reconciliation tests pass.
- Driver recruitment and product development can continue before real drivers are available.
- Public ride operations must not launch until local driver coverage, document approval, dispatch monitoring, customer support and incident response are ready.

## Development follow-up — 21 December 2026

- Passenger and administrator support replies now capture the active user and role before sending, then discard stale UI responses after an account or workspace switch. Network ambiguity prompts a refresh before retrying rather than implying a reply was delivered.
- Added a dedicated regression test to the GitHub Actions workflow for both support reply paths.

## Release record — 14 December 2026

- Added multi-turn context to AI journey drafts.
- Updated the AI booking implementation record.
- Added private pickup-code storage and server-side driver verification.
- Updated passenger booking history to load asynchronously in a valid async loop.
- Added driver 30-day gross-fare activity summary without misrepresenting it as payout income.
- Added private trusted-contact management and passenger-controlled WhatsApp trip snapshots.
- Added secure live-trip share tokens, expiry/revocation controls, a public read-only trip viewer and 15-second polling for fresh location updates.
- Added a driver-scoped database RPC and completed-trip UI for verified online payment outcomes, separate from gross agreed fares.\n- Added private weekly driver-goal storage and authenticated RPCs, with real completed-trip and gross-agreed-fare progress in the driver dashboard.
- Production hosting: Cloudflare Pages at `https://timovo.pages.dev`; deployment status is verified through the Cloudflare project record.
- Automated inline-JavaScript syntax workflow passed for the driver fare-summary commit `b16858881d492004e5114c026302e6fccab082cf`.
- Pickup-code storage was verified in the private schema with RLS enabled and no direct authenticated table SELECT privilege.

## Integrated platform delivery gate

TIMOVO is to be delivered as one connected product, not as disconnected feature releases. The passenger experience, driver experience, dispatch, route pricing, verification, trip lifecycle, safety, payments, notifications, support and administration must share consistent data and state transitions.

### Non-negotiable project constraints
- Keep the existing GitHub repository, Cloudflare Pages hosting and Supabase project; do not use Netlify.
- Preserve existing accounts, profiles, bookings, driver applications, verification records and operational data. Upgrade in place; do not perform a destructive rebuild.
- Use free tiers and existing resources only while the owner has no development budget. Do not add paid maps, SMS, hosting, AI, monitoring or other subscriptions.
- Keep Paystack in test mode. Do not make live charges, payouts, production schema changes or production deployments without explicit owner approval.
- Build and test against isolated synthetic/local fixtures wherever hosted staging is unavailable. Never call a local/synthetic test a production or hosted end-to-end test.
- Do not claim a feature is complete because a screen, table, RPC or workflow exists; verify the whole passenger-to-driver journey and failure paths.

### One integrated acceptance gate
The complete platform is ready for controlled launch only when all of these work together in an isolated test environment:
1. Passenger and driver accounts can register, authenticate, recover access and retain profile changes after refresh.
2. Drivers can complete identity/licence and vehicle verification; only eligible drivers with an approved vehicle can go online or receive a request.
3. A passenger can request an available service; dispatch finds only eligible, online drivers in an actually activated town.
4. Drivers publish their own route price; passengers can compare driver-set prices and accept or decline without passenger bidding or counteroffers.
5. Acceptance binds the exact driver, approved vehicle, agreed fare and booking; stale or competing offers cannot create duplicate assignments.
6. Driver and passenger can complete the trip lifecycle with authoritative status, pickup PIN, vehicle details and consent-based location sharing.
7. Cancellations, timeouts, network failures, unavailable drivers, safety reports and support escalation recover without false success messages or orphaned trips.
8. Cash and Paystack test payments, webhook verification, refunds and reconciliation behave correctly; no live payment mode is enabled by default.
9. Admin review, auditability, privacy, row-level security and document access are tested across passenger, driver and administrator roles.
10. The same test run verifies the connected web experience on a phone-sized screen and desktop; no public launch claim is made until driver supply and human support are operational in the first activated towns.

### Current known release blockers
- Live Supabase security advisors (read-only check, 21 Dec 2026) report leaked-password protection disabled, one anonymous SECURITY DEFINER trip-share RPC, 50 authenticated-callable SECURITY DEFINER RPCs requiring function-by-function authorization review, five private-schema RLS/no-policy notices, and 43 unused-index notices. These are recorded in [SECURITY_HARDENING_REGISTER.md](SECURITY_HARDENING_REGISTER.md). No broad revocations, policies, index removals, or Auth setting changes are safe without individual review and regression tests.
- GitHub Actions returned no workflow run for the current PR head at the time of the check. The PR is not CI-verified until a current run completes successfully.
- The 11 December operational snapshot recorded one approved driver and zero approved drivers marked available; refresh live counts before any launch decision.
- The repository's staging plan says a separate hosted Supabase staging project is not confirmed and the full hosted passenger/driver/payment test has not been performed.
- Verify the database RPC contract and all passenger-facing surfaces enforce driver-set pricing with no passenger bidding or counteroffers.
- Paystack remains test-only; payment/refund/reconciliation and hosted webhook behavior still require full validation.
- A successful local synthetic recovery drill does not certify hosted Supabase disaster recovery.

The owner has no development budget. Do not block safe code review, local tests, documentation, or synthetic CI on paid services; do not create a paid dependency to complete this gate.

## Next build order

Work toward the single integrated acceptance gate above. Fix architectural and workflow mismatches together, validate the complete passenger-to-driver journey on isolated test data, and keep all changes unmerged and production-safe until the full gate passes.


## Trip safety-report hardening — 21 December 2026

- Added a lost-property / missing-item choice to the trip safety report form, mapped to the existing supported `other` category so it remains compatible with the live database CHECK constraint. The passenger or driver should describe the item and circumstances in the report text; no database schema change was made.
- Safety-report history loading now catches network exceptions and displays a clear refresh/retry message instead of leaving the history indefinitely loading.
- Safety report submission and history responses are bound to the initiating user **and** workspace role. If the same account switches between passenger and driver workspaces while a request is in flight, the stale response is discarded.
- Added `scripts/test_trip_safety_report_contract.mjs` and wired it into both push and pull-request CI path filters and steps.
- Read-only live Supabase inspection confirmed the server allow-list and reporter/booking-participant authorization. No production database, customer data, deployment, or settings were changed.


## Passenger booking workspace isolation — 21 December 2026

- The passenger booking-history loader now captures the initiating user and workspace role. It checks both after every asynchronous database/realtime step, including booking, offer, payment, refund, driver identity, pickup-code and location reads.
- If the user switches from the passenger workspace to another workspace while a request is in flight, stale passenger data and errors are discarded instead of being rendered into the other workspace.
- The outer realtime-sync wrapper applies the same identity, role and request-sequence guard, preventing stale retries and duplicate loader definitions.
- Extended `scripts/test_cancelled_booking_recovery.mjs` to assert passenger-only access and repeated identity/role checks throughout the loader.
- GitHub Actions run #50703092885 passed: inline JavaScript syntax and all six regression test steps succeeded.
- This is a frontend race-condition fix, not a replacement for database RLS/RPC authorization. No production data or settings were changed.


## Passenger saved places — 21 December 2026

- Added an account-backed saved-place panel to the passenger account area. Passengers can save up to 10 named locations, review them, remove them, and reuse them in the booking form.
- Saved pickup locations populate the pickup address and pickup state/town selectors. Saved destinations populate the destination address; state/town selectors are populated when the passenger is booking an intercity journey. The passenger must review the form and submit manually.
- The staged Supabase migration uses owner-scoped RLS, authenticated CRUD only, a database-enforced ten-location limit, and a database-side check that the owning profile is a passenger/customer account.
- UI asynchronous actions are bound to the initiating user and passenger workspace. The saved-place migration is not applied to production, and the live website has not been deployed with this change.
- Added migration and UI regression tests and wired both into push and pull-request CI. GitHub has not reported a workflow run for the latest development head yet; passing status is therefore unverified.
