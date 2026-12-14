# TIMOVO Product Roadmap and Build Record

Last updated: 14 December 2026

## Product identity

TIMOVO is one nationwide Nigerian mobility and delivery platform.

**Slogan:** Every Move, Elevated.

Build a stronger, fairer and safer alternative by combining useful strengths found in Bolt and inDrive without copying either product. TIMOVO must preserve working accounts, bookings, driver applications, verification records and operational data. Product changes are upgrades, not destructive rebuilds.

## Product principles

1. Passenger and driver choice must coexist with intelligent matching.
2. Drivers set an initial fare; passengers may counteroffer; drivers may respond. The driver minimum fare remains private and protected.
3. Only verified, eligible drivers and currently approved vehicles may receive dispatch opportunities or start trips.
4. AI may interpret and prepare requests, but must not invent availability, prices, routes, drivers or confirmations, and must never silently book or dispatch.
5. Safety, privacy, consent and clear human escalation take priority over growth.
6. Show real service availability by town. Nationwide recruitment does not mean nationwide live dispatch.
7. Keep Paystack in test mode until the full payment/refund/reconciliation path passes end-to-end tests and the owner explicitly approves live mode.
8. Do not fake drivers, trips, reviews, verification approvals, earnings or service coverage.

## Pillar 1 — Smart Marketplace

### Implemented
- Passenger booking and driver fare offers.
- Passenger counteroffers and driver counter-responses.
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

## Next build order

1. Validate pickup PIN, live-trip link and payment visibility end-to-end with separate passenger/driver accounts and test payment events.
2. Build route anomaly detection and road-route ETA / distance using a reliable routing provider.
3. Strengthen matching with driver destination preferences and trip reliability.
4. Build driver earnings ledger and transparent payout accounting.
5. Complete courier, intercity and freight verticals.
6. Build incident operations, lost-property and support tooling.
7. Run full release tests before any public launch or live payment activation.
