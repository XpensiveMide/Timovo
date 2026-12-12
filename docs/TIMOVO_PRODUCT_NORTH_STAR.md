# TIMOVO product north star and competitive roadmap

**Brand:** TIMOVO  
**Slogan:** Every Move, Elevated.  
**Product ambition:** Build a trusted, affordable, premium-feeling Nigerian mobility and logistics platform that can compete with Bolt and inDrive, then expand internationally. The goal is to outperform them through execution, fairness, safety, reliability and breadth of service—not by copying their screens or making unsupported claims.

This is the enduring product brief. Treat it as the project source of truth when planning new work. Preserve working accounts, bookings, messages, verification and data. Upgrade, do not destroy.

## 1. Positioning and principles

- Balanced, driver-friendly marketplace; driver welfare and passenger value both matter.
- Drivers set their own fare offers. Passengers compare available offers and choose; do not turn TIMOVO into a passenger bidding app.
- Proposed starting commission: 10% of completed, non-refunded trip fare, charged on the driver side. No separate passenger platform surcharge in this model.
- Fair-fare guidance is based on real completed comparable trips, not fabricated market prices. If there is insufficient data, say so.
- Transparent pricing, clear fees, honest service-area availability and no hidden deductions.
- Reliability and safety before growth; support for both passengers and drivers.
- Respectful conduct, professional service, clear expectations and fair dispute handling.
- Premium, accessible experience: polished but usable on lower-cost phones and inconsistent networks.

## 2. Services

Build one app, one website, one account and a consistent identity across services:

1. Passenger rides (everyday/standard).
2. Express motorcycle delivery and parcel pickup/drop-off, where local law permits.
3. Parcel and business logistics, with clear size/weight and vehicle suitability.
4. Executive rides.
5. Corporate/business transport and account workflows.
6. Later: scheduled journeys, intercity services, fleet tools and broader logistics.

Service availability must be explicitly enabled by area, service and approved driver/vehicle capacity. The national location directory is for expansion/recruitment; it must never be presented as proof of live dispatch coverage.

## 3. Marketplace experience

### Passenger
- Enter pickup and destination; choose service and vehicle.
- Request driver offers and compare fare, ETA/distance where available, verified driver profile, vehicle type, make/model, color and plate.
- Select the driver based on value, safety, suitability and rating—not only lowest price.
- Show full trip fare before acceptance. Explain any optional charges and cancellation terms.
- AI booking by natural language and voice, with a clear confirmation step before a booking is submitted.
- Booking status, notifications, trip details, safety tools and access to support.
- Voice calls, voice notes and video-call capability only when implemented with appropriate privacy, consent and safety controls.
- Share trip/live location with trusted contacts and show the assigned driver's live trip location where permissions allow.

### Driver
- Real identity and driver's licence verification.
- Real vehicle registration, insurance and other required documents; independently approve each driver and vehicle.
- Ability to declare own, partner, rented/leased or no-vehicle arrangement; only dispatch a driver with an approved, eligible vehicle.
- Set fare offers and see the proposed 10% fee / estimated 90% earnings transparently.
- Online/offline control, service-area eligibility, eligible booking queue, accepted-trip details and passenger contact tools.
- Clear earnings, payout status, fees, cancellation/dispute reasons and support.
- Driver can reject unsuitable trips without coercion; maintain fair acceptance and safety policies.

### Trust and safety
- Verify passenger and driver roles; no admin accounts operating as drivers.
- Only approved driver/vehicle pairs can receive dispatch offers.
- Before pickup show the assigned driver and approved vehicle details.
- Booking-specific chat and location access only for trip participants.
- SOS/emergency process, trusted contacts, trip sharing, incident reporting and human support escalation.
- Protect phone numbers and personal data where possible; use consent, least privilege, retention limits and Nigeria Data Protection Act compliance.
- Do not expose stable driver account IDs or precise location before assignment; stale/offline locations must expire.
- Admin review must use MFA and audited actions.

## 4. Differentiation against Bolt and inDrive

TIMOVO should combine strengths customers already value while fixing common pain points:

- Driver-set offers + passenger choice, with data-backed fair-fare guidance.
- A clear, proposed 10% driver-side commission rather than opaque or surprise deductions.
- Reliable driver availability and transparent service-area status.
- Vehicle and driver identity shown before acceptance.
- One platform for rides, delivery, parcel logistics and corporate transport.
- AI-assisted booking as an optional shortcut, not a barrier; users can always book normally.
- Safety features for both sides and responsive human support.
- Driver earnings transparency, fair policies, professional conduct and predictable payout operations.

Never claim TIMOVO is safer, cheaper, faster or larger than a competitor without measured evidence. Build metrics and compare actual outcomes.

## 5. Money model and controls

- Proposed commission: 10% of completed, paid and non-refunded fare.
- Driver share: 90% before fuel, maintenance, insurance, tax and other costs.
- No fee on sent offers, unaccepted offers, cancelled trips or incomplete trips.
- Integer-kobo calculations on the server; client calculations are display-only.
- Append-only double-entry financial ledger; immutable fare/commission snapshots; idempotent payment/refund/payout events.
- Hold driver payable balances until trip completion and payment verification; refunds, chargebacks and disputes must be reconciled.
- Start with an admin-reviewed payout queue. Automate transfers only after sandbox tests, reconciliation and approval.
- Potential later revenue streams: corporate accounts, logistics fees, delivery services, subscriptions/fleet tools and optional value-added services. Do not add hidden driver charges.

## 6. Rollout strategy

1. Build and verify the core booking/offer/acceptance/trip lifecycle and safety foundation.
2. Recruit genuine drivers and approve real documents/vehicles in a small initial operating cluster around Ondo/Ekiti; expand only when there is real supply and support.
3. Run a controlled pilot; measure completion rate, pickup ETA, cancellations, repeat usage, driver net earnings, passenger satisfaction, incidents, refunds and support response.
4. Expand state by state across Nigeria based on verified driver capacity and local regulatory readiness.
5. Add delivery/logistics and corporate transport in areas with operational capability.
6. Consider international markets only after Nigerian operations, finance, compliance and support are dependable.

## 7. Product and engineering roadmap

### Foundation already present in the project (verify each release)
- Supabase Auth and user profiles with customer/driver roles.
- Driver applications, private document upload and verification foundation.
- Vehicle records and verification foundation.
- Booking requests, driver-set fare offers, passenger acceptance and driver reservation.
- Trip lifecycle, booking-bound chat, notifications and trip location sharing.
- National town/state directory with active vs recruitment/coming-soon distinction.
- Paystack checkout and signed webhook/refund reconciliation foundation.
- Admin MFA enforcement and role/security controls.

### Active development branch (not production)
- Live driver presence and approximate nearby-driver discovery.
- Data-backed fair-fare guide using at least 10 comparable completed trips in the last 90 days.
- Proposed 10% commission estimate and driver earnings preview.
- Integer-kobo server calculation and refund allocation helper with automated tests.
- Financial ledger and driver payout design specification.

### Next build priorities
1. Isolated staging database and repeatable CI for SQL, Edge Functions and browser flows.
2. Immutable settlement snapshots, append-only double-entry journal and idempotent payment/trip-completion reconciliation.
3. Refund, chargeback, cancellation and dispute reversals.
4. Driver bank-account verification, provider recipient management, payout queue and reconciliation.
5. AI booking with explicit user confirmation, voice/text accessibility and safe fallback.
6. Complete nearby-driver discovery, fair-fare guidance and real-time trip map after staging validation.
7. Passenger/driver safety centre, trusted contacts, incident escalation and service support.
8. UX redesign after the owner confirms the visual direction; do not reintroduce rejected colors or unwanted stock imagery.
9. Corporate and logistics workflows.
10. Metrics and staged geographic expansion.

## 8. Launch blockers and non-negotiable rules

- No fake drivers, passengers, vehicles, bookings, bank accounts or test identities in production.
- Do not call a feature live until deployed, configured and verified in the actual environment.
- Do not claim nationwide ride availability while approved driver supply is absent.
- Legal operator details, final Terms and Privacy Policy, age/consent capture and data-protection contact must be finalized before public registration.
- Enable Supabase leaked-password protection and complete the outstanding security review.
- Authenticated staging tests must cover signup, document upload, approval, GPS permission/stale location, offers, acceptance, trip completion, payments, refunds, chat, safety and payouts.
- Production migrations and deployments require explicit owner approval. Draft PRs and previews do not change the live site.
- Preserve current working accounts, listings, messages, verification and database records. Never perform destructive rewrites as a shortcut.

## 9. Product success measures

Track and improve:
- request-to-offer time and offer coverage;
- passenger offer acceptance and trip completion rates;
- pickup ETA accuracy and cancellation rates by cause;
- repeat bookings and passenger satisfaction;
- driver net earnings per active hour and weekly retention;
- safety incidents and resolution time;
- payment success, refund and chargeback rates;
- payout accuracy and on-time rate;
- support first-response and resolution times;
- active approved driver/vehicle coverage by service area.

The ambition is to become a leading platform by delivering measurably better outcomes for drivers and passengers—not by declaring victory in advance.
