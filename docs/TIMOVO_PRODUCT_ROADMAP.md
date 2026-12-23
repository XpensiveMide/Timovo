# TIMOVO Product Roadmap and Build Record

Last updated: 14 December 2026

## Product identity

TIMOVO is one nationwide Nigerian mobility and delivery platform.

**Slogan:** Every Move, Elevated.

Build a stronger, fairer and safer alternative by combining useful strengths found in Bolt and inDrive without copying either product. TIMOVO must preserve working accounts, bookings, driver applications, verification records and operational data. Product changes are upgrades, not destructive rebuilds.

## Product principles

1. Passenger choice among eligible driver-set fares must coexist with intelligent matching.
2. Drivers set their route fare; passengers compare offers and accept or decline. Do not introduce passenger-first counteroffers. The driver minimum fare remains private and protected.
3. Only verified, eligible drivers and currently approved vehicles may receive dispatch opportunities or start trips.
4. AI may interpret and prepare requests, but must not invent availability, prices, routes, drivers or confirmations, and must never silently book or dispatch.
5. Safety, privacy, consent and clear human escalation take priority over growth.
6. Show real service availability by town. Nationwide recruitment does not mean nationwide live dispatch.
7. Keep Paystack in test mode until the full payment/refund/reconciliation path passes end-to-end tests and the owner explicitly approves live mode.
8. Do not fake drivers, trips, reviews, verification approvals, earnings or service coverage.

## Pillar 1 — Smart Marketplace

### Implemented
- Passenger booking and driver fare offers.
- Driver-set fare offers; passengers compare eligible offers and accept or decline.
- Driver minimum-fare protection in private database storage.
- Driver, vehicle, service-area and document eligibility checks before dispatch.
- Scheduled booking windows and trip lifecycle controls.
- **TIMOVO Balanced Pick:** recommends an eligible offer using a rating prior and fare competitiveness; the passenger remains free to choose another eligible offer.
- Lowest available fare remains visibly distinct from Balanced Pick.

### Still to build
- Reliable road-route ETA and distance estimates.
- Matching that considers driver destination preferences, service category, acceptance/completion reliability and current position.
- Clear fare transparency, including any future platform fee and driver net amount.
- Better cancellation recovery and re-matching rules.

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

### Still to build
- Driver earnings ledger showing gross fares, platform fees, adjustments, refunds and actual payouts separately.
- Driver goals and weekly/monthly performance insights.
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

### Planned — not yet implemented
- **TIMOVO Passenger Rewards:** earn points only after eligible completed trips; show the points earned, balance, expiry rules and redemption value clearly.
- **Ride credits:** introductory and campaign credits with explicit eligibility, expiry and maximum-use rules.
- **Refer and earn:** reward the inviter only after the invited passenger completes the qualifying trip or trips; prevent self-referrals, duplicate accounts and referral farming.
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


## Market rollout decision — 23 December 2026

### First-wave markets

TIMOVO's first launch wave is limited to three Nigerian markets:

1. **Ekiti State — first controlled pilot, beginning in Ado-Ekiti.**
2. **Ondo State — second rollout, beginning in Akure.**
3. **Lagos State — third rollout, beginning with a deliberately limited operating area.**

These three states are the first-wave market priorities for both core product lines: car ride-hailing and motorcycle parcel delivery. Product, onboarding, operational playbooks and market-readiness work should be prepared for all three; actual public service activation is sequential, not simultaneous. Expand from each starting city only after its service-level readiness is demonstrated.

### Later expansion

- **Abuja FCT** moves to the next expansion wave. Keep its existing city directory, recruitment records and historical data intact; do not delete or deactivate the Abuja location merely because it is no longer in the first wave.
- Other existing directory locations remain available for recruitment/planning as currently configured. A directory entry or is_active flag is not proof that rides or parcel delivery are approved or live.

### Non-negotiable activation gates

- Do not change service-area compliance records to approved without genuine, documented evidence and authorized review.
- Keep server-side dispatch gates in force. No new driver offers or first trip assignments until the specific city and service mode pass the compliance snapshot.
- Car rides and motorcycle parcel delivery require separate readiness checks in each market, including applicable state/local permissions, insurance, driver/rider and vehicle verification, safety procedures, customer support and incident handling.
- Confirm NIPOST's written position on courier licensing for the three-state plan before enabling third-party parcel delivery. Do not infer that a regional licence alone satisfies every other state or local requirement.
- Keep payments and payouts in test/disabled mode until the full payment, refund, reconciliation and settlement controls are verified and explicitly approved.
- The Control Tower must report each city/service independently. A first-wave label is a planning priority, not a launch approval or promise of availability.

### Execution order

1. Prepare Ado-Ekiti's car-ride and motorcycle-parcel operating packs; validate driver supply, documents, vehicles, support and local approvals.
2. Complete a controlled Ado-Ekiti pilot only after all relevant gates pass; review reliability, safety, support outcomes and driver economics.
3. Repeat the readiness process in Akure, then a bounded Lagos operating area. Do not assume evidence or approvals transfer automatically between states.
4. Bring Abuja into a later wave after the first three markets have stable operations and Abuja-specific approvals and supply are ready.

## Next build order

1. Validate pickup PIN, live-trip link and payment visibility end-to-end with separate passenger/driver accounts and test payment events.
2. Build route anomaly detection and road-route ETA / distance using a reliable routing provider.
3. Strengthen matching with driver destination preferences and trip reliability.
4. Build driver earnings ledger and transparent payout accounting.
5. Complete courier, intercity and freight verticals.
6. Build incident operations, lost-property and support tooling.
7. Run full release tests before any public launch or live payment activation.


## Release record — 23 December 2026

- Fixed recipient parcel PIN attempt persistence. A wrong PIN now returns a structured `PIN_MISMATCH` response after incrementing the counter, allowing PostgreSQL to commit the failed attempt instead of rolling it back with an exception.
- Five failed recipient PIN attempts now return `PIN_LOCKED` and require TIMOVO support intervention. The PIN is never returned to the driver.
- Updated the driver handover UI to show remaining attempts and the lockout message.
- Added the motorcycle parcel regression test to push and pull-request CI paths; the workflow now executes it.
- CI run 2383 passed all checks, including inline-JavaScript syntax, infrastructure headers, driver supply readiness, launch readiness, city/service dispatch gates and parcel PIN lockout checks.
- Applied the parcel PIN persistence migration to the production Supabase project and verified the live function returns JSONB with the structured mismatch/lockout branches.
- Updated project documentation to reflect Cloudflare Pages + GitHub + Supabase. Netlify is not part of TIMOVO's deployment workflow.

## Competitor parity work still required

These are product gaps, not claims of shipped functionality:
- Demand heat maps and safe driver repositioning suggestions based on real aggregated demand.
- A full itemised driver ledger: gross fares, platform fees, tips, adjustments, refunds, payout batches and actual settlement reconciliation.
- Funded driver incentives and transparent eligibility; fuel/maintenance partner offers only after real partners exist.
- Women-for-women matching only where a sufficient verified driver cohort and privacy-safe matching controls exist.
- Automated unusual-stop and route-deviation detection, safe SOS escalation, trusted-contact notifications and a genuinely staffed incident operation.
- Complete courier operations: concurrent jobs, photo/signature proof, parcel condition evidence, claims/damage workflow and a verified courier support process.
- Intercity routing and distance-based pricing, driver return-trip preferences and destination-market compliance.
- Freight capacity, vehicle/fleet management and corporate accounts.
- Passenger loyalty, referrals, service-recovery credits and family/group tools with funded rules and anti-fraud controls.
- Scheduled-booking reminders, missed-pickup handling, rescheduling and fair cancellation/refund recovery.
- Masked in-app calling, secure voice notes/video calls where feasible, accessibility, low-data resilience and Yoruba/Pidgin/local-language support.
- Clear two-sided conduct rules, cancellation protections, case ownership and measurable support response times.

The driver-set-fare model remains the product decision; inDrive-style passenger-first negotiation is not to be added without an explicit product change. Do not enable financial rewards without a funded budget and published terms. Do not claim 24/7 safety response until staffing and escalation are operational.

## Driver earnings statement release — 23 December 2026

- Added a driver-only earnings statement RPC. It returns only the signed-in driver's payout ledger and trip-earnings transfer activity; anonymous execution is revoked.
- Driver dashboard now separates verified gross fares, platform fees and confirmed net payouts. Prepared, pending, failed and reversed transfers are labelled as activity, not money paid.
- The statement reads verified payout records from the Paystack reconciliation ledger. No fabricated earnings, tips, bonuses, rewards or pending payouts are counted as paid.
- This improves payout transparency but does not activate Paystack transfers or create an operational payout promise. The live transfer process remains subject to verified funding, recipient checks and admin controls.

## Driver local demand pulse — 23 December 2026

- Added a driver-only local demand RPC based on recent booking volume in the driver's saved operating city and state.
- Demand is grouped into broad levels over a six-hour window. Counts below three are suppressed to reduce the risk of identifying an individual passenger from sparse demand.
- The driver dashboard now shows this area-level pulse, with separate car-ride and motorcycle-parcel request counts only when each category meets the minimum threshold.
- The response deliberately excludes passenger names, pickup/destination text, exact coordinates and individual booking identifiers. It is an aggregate indicator, not a live heat map or guaranteed demand forecast.
- The RPC requires an authenticated registered driver, excludes administrator accounts, and is not executable by anon.

## Passenger rewards account visibility — 23 December 2026

- Added an authenticated passenger-only rewards summary. It verifies the signed-in account is a customer profile and rejects driver and administrator accounts.
- The passenger dashboard now shows programme status and, only if the programme is enabled, the passenger's own points balance, lifetime totals and recent ledger activity.
- The programme remains disabled. While disabled, the UI explicitly states that no points or credits are issued or redeemable; it does not show a fabricated balance or promise monetary value.
- The read model returns only the current passenger's records, and anonymous execution is revoked. Rewards activation still requires approved programme rules, funding, redemption controls and fraud safeguards.

## Private parcel evidence and chain of custody — 23 December 2026

- Added a private-only storage bucket for parcel evidence photos (JPEG, PNG, WebP and HEIC; maximum 5 MB). It is not publicly readable.
- Assigned drivers can record collection, parcel-condition and recipient-handover evidence while their express booking is assigned and in an active handover/travel state.
- Each evidence record stores the booking, uploader, evidence type, private object path, MIME type, byte size, SHA-256 digest and timestamp.
- Trip participants can read evidence for their own booking. Administrator access to stored photos requires an allow-listed admin account, an active TIMOVO session and MFA (AAL2).
- The driver dashboard now supports taking/selecting a photo, hashing it locally and uploading it to private storage before recording metadata. If metadata recording fails, the client attempts to remove the just-uploaded object.
- This is evidence capture, not a complete claims adjudication, recipient signature, insurer integration or guaranteed chain-of-custody service. Public parcel dispatch remains blocked pending required local approvals and operational readiness.

## Structured parcel claims — 23 December 2026

- Added a structured claims record for missing parcels, damage, wrong recipient, late delivery, handover disputes and other parcel issues.
- A passenger or assigned driver can open a claim only for an Express booking involving their own account. Cancelled bookings are excluded; completed deliveries have a 14-day claim window.
- Claim creation opens a linked TIMOVO support case, records the claim type and description, and raises priority for missing, damaged, wrong-recipient and handover-dispute cases.
- A claimant can have only one unresolved claim per delivery. Updates and replies continue through the existing support case thread; case status changes synchronise to the structured claim status.
- Claim records are readable only by the involved trip participants and an allow-listed administrator with MFA. Direct client-side claim insertion is not granted; creation is through the ownership-checking RPC.
- This creates an auditable intake and support workflow, not an automatic refund, insurance payout, liability decision or guarantee of staffed 24/7 response.

- Eligibility is checked against the authoritative private parcel delivery state, not a guessed or lagging booking status. Claims may be opened once a rider is assigned and while pickup/transit is in progress; the 14-day limit runs from the confirmed `delivered_at` timestamp.

## Accountable urgent safety triage — 23 December 2026

- Added an explicit acknowledgement timestamp and administrator identity for open trip-safety reports marked immediate danger.
- An MFA-verified, allow-listed administrator can acknowledge an open urgent report through a server-side function. Acknowledgement is idempotent and does not resolve or dismiss the report.
- The Control Tower now shows the count of urgent reports awaiting acknowledgement and provides an acknowledgement action on each urgent open report.
- This is an internal accountability marker only. It does not contact emergency services, dispatch responders, guarantee a human response time, or create a staffed 24/7 safety operation. The dashboard continues to direct active emergencies to Nigeria's 112 emergency number.
