# TIMOVO unified mobility operating model — Bolt + inDrive benchmark

**Prepared:** 26 December 2026  
**Branch:** `fix/compliance-evidence-lifecycle`  
**Purpose:** Convert the strongest operating lessons from Bolt (including Bolt Drive car-sharing) and inDrive into one coherent TIMOVO system. This is an implementation direction, not a claim that every capability is already live.

## 1. Financial benchmark — distinguish revenue, gross bookings, profit and cash

### Bolt group (not Bolt Drive segment)

- Bolt's 2025 annual report figures reported publicly: revenue €2.27bn; operating profit €19.5m; net profit €0.92m; operating cash flow approximately €77m.
- Simple annual / 12 averages: revenue approximately €189.2m/month; operating profit approximately €1.625m/month; net profit approximately €76,700/month; operating cash flow approximately €6.42m/month.
- Net margin is approximately 0.04%. The first profitable year is meaningful, but revenue scale must not be mistaken for a large net margin.
- Bolt's December 2025 company profile separately advertised a €12bn+ GMV run-rate and a €3bn revenue run-rate. Run-rate is not the same as audited full-year revenue.
- Bolt does not publish a standalone Bolt Drive segment monthly revenue or profit in the sources reviewed. Do not attribute group revenue to car-sharing.

### inDrive group

- inDrive's March 2026 company announcement / Reuters report gives preliminary unaudited 2025 revenue of $601.6m, up 31%, and gross bookings of $6.4bn, up 30%; it reported positive profitability but did not disclose a precise net-profit amount in that announcement.
- Simple annual / 12 average: revenue approximately $50.13m/month; gross bookings approximately $533.3m/month. These are arithmetic averages, not reported monthly accounts.
- Gross bookings are the total completed ride/delivery value before driver earnings, incentives, refunds and other adjustments. They are not company revenue or profit.
- A later interview reported an ambition to raise non-ride-hailing revenue share and described driver financial services and advertising as ecosystem/retention extensions. Treat those as strategic directions, not guaranteed Nigerian features or earnings.

### Comparability limits

- Bolt figures are in EUR; inDrive figures are in USD. No currency conversion is made here.
- Company scope and reporting bases differ. Bolt figures are annual-report-based; inDrive's cited 2025 results are preliminary and unaudited.
- Neither disclosed reliable public monthly Nigerian city-level contribution profit, driver net income, or Bolt Drive segment profit in the sources reviewed.
- TIMOVO must build its own city/service-level management accounts from verified trips, deliveries, platform fees, refunds, incentives, payment costs, support, insurance, fraud, and operating costs.

## 2. The combined product thesis

TIMOVO is one mobility and logistics marketplace with:
1. A fast, low-friction instant booking path.
2. Driver-controlled pricing and passenger choice.
3. An optional no-negotiation quick path using a driver's pre-set route price / offer; no passenger counter-bidding and no hidden platform-imposed driver fare.
4. A deterministic dispatch and eligibility engine; AI assists but never invents drivers, availability, routes, prices, safety status or confirmations.
5. One identity, trust, wallet/payment ledger (when approved), support, rewards and reputation system across rides and parcels.
6. Car ride-hailing and motorcycle parcel delivery as core service lines in Ekiti, Lagos, Ondo and Abuja/FCT, activated city by city only after legal, insurance, safety and operational gates.
7. Partner-fleet car rental / car-sharing as a later opt-in service, not a requirement to buy and operate a large TIMOVO-owned fleet.

## 3. What TIMOVO already has versus gaps

### Existing or staged foundations (not all production-verified)

- Driver-set fare offers and passenger choice; private driver minimum-fare protection.
- TIMOVO Balanced Pick recommendation, with passenger free to choose another eligible offer.
- Eligibility gates for driver, vehicle, documents and service area.
- Scheduled bookings and trip lifecycle controls.
- Six-digit pickup PIN, trusted contacts and expiring trip-share architecture (the public trip-share cutover is still gated on Edge Function deployment and verification).
- Driver application and owned / partner / rental / vehicle-arrangement onboarding paths.
- Basic 30-day gross trip performance summary; not a complete take-home earnings statement.
- AI journey-intent parsing with passenger review and explicit booking submission; no autonomous booking or dispatch.
- FairFare foundations and passenger/driver role boundaries.
- Passenger rewards ledger foundation exists but programme remains disabled; no points value or rewards promises are live.
- Private evidence/document storage and compliance foundations.

### Build or complete next

1. **Driver true-net earnings ledger:** per trip show agreed gross fare, platform fee, promotions, adjustments, refunds, payment fee if applicable, verified payout, and estimated operating costs separately. Never call gross fare take-home pay.
2. **Weekly/monthly driver intelligence:** online hours, completed jobs, net earnings per online hour and kilometre (only where reliable distance exists), acceptance/completion reliability, downtime, fuel/maintenance estimate, goals and downloadable statement.
3. **Demand and supply intelligence:** privacy-safe live demand zones, predicted demand with confidence, driver repositioning guidance, destination preference and service-type preference. No fake heat maps or guaranteed earnings.
4. **Fast + choice booking:** passenger can use the best eligible driver-set instant offer or compare multiple offers. Driver can create route presets. Keep negotiation optional and bounded; agreed fare locks after acceptance, changes only by documented mutual consent.
5. **Passenger value:** trip reliability, clear vehicle/driver details, loyalty after eligible completed trips, referral safeguards, service-recovery credits and support transparency. Rewards remain off until funding, accounting, refund reversals and abuse tests pass.
6. **Driver welfare:** opt-in partner discounts for fuel, tyres, maintenance, health cover, phone/data and emergency assistance; any credit/loan product must be delivered by a regulated partner with transparent terms, never hidden debt or coercive deductions.
7. **Safety intelligence:** route deviation and unusual-stop signals, risk triage, SOS escalation, safe-driving mode, lost property and appeals. Alerts need false-positive controls and staffed response, not just an AI score.
8. **Parcel chain of custody:** sender/recipient identity, prohibited-item rules, verified rider/vehicle, recipient OTP, live tracking, proof of delivery, exception handling, claims and insurance. Motorcycle parcel delivery is core but cannot activate in a market without legal and operational clearance.
9. **Bolt Drive-inspired car access:** partner-owned vehicle inventory, verified vehicle condition, licence/driver eligibility, time/distance/day pricing, deposits and damage evidence, insurance and roadside support. Launch only where local licensing, insurance, fleet controls and economics are proven; do not assume Bolt Drive's European model transfers directly to Nigeria.
10. **Business/fleet accounts:** multi-user corporate profiles, cost centres, scheduled staff journeys, delivery orders, receipts, spending controls and monthly invoices after payment controls are proven.
11. **Operational intelligence:** city/service contribution margin, driver supply gaps, cancellation causes, refunds, claims, incident response time, payment reconciliation, fraud and customer retention. A management dashboard must distinguish actual, estimated and forecast values.
12. **Energy and vehicle efficiency:** transparent fuel-cost estimation, efficient route suggestions, maintenance reminders, EV/hybrid partner readiness and charging partnerships only where local infrastructure supports them. Never promise fuel savings without measured data.

## 4. Intelligence, judgement and operating discipline

- **AI concierge:** understands natural language and languages/voice where supported; asks only for missing facts; creates a reviewable request.
- **Rules engine:** validates service area, driver/vehicle status, route, fare, price floor, availability, safety, payment and legal permissions. Deterministic rules outrank model output.
- **Marketplace engine:** balances ETA, price, reliability, service type, destination preferences and fair opportunity without discriminating on protected traits.
- **Forecasting:** estimates demand and supply with confidence intervals; displays uncertainty; does not fabricate certainty.
- **Trust engine:** uses verified evidence and explainable signals; never automatically convicts or permanently penalizes from one unverified report.
- **Human operations:** safety incidents, payment disputes, appeals, claims and exceptional refunds have accountable escalation and audit trails.

## 5. Monthly economics TIMOVO must measure

For each city, service line and cohort, report:
- Completed paid trips / deliveries; gross bookings; recognized platform revenue; driver/courier payouts; refunds and incentives.
- Contribution margin after payment processing, support, insurance/claims, fraud losses, incentives and variable infrastructure.
- Driver/courier net earnings per online hour and active kilometre, with estimated vehicle costs clearly separated from verified cash payouts.
- Passenger repeat rate, successful fulfilment, ETA accuracy, cancellations, complaints, safety incidents and refund time.
- Active supply, demand coverage, idle time, jobs per active driver hour and service-area density.
- Cash flow, receivables/payables and payout liabilities; never use GMV as cash available to spend.

**Core discipline:** do not subsidize every ride blindly. Set city-level contribution targets and capped experiments. Keep driver pay transparent, passenger prices fair, and platform fees visible. A city/service should scale only when reliable fulfilment, safety, legal readiness and positive or deliberately budgeted contribution economics are demonstrated.

## 6. Delivery sequence and release gates

### Stage A — finish current safety and financial foundations
- Complete the protected payout OTP claim/idempotency fix only with explicit authorization for the protected handler.
- Deploy and verify the new public trip-share Edge Function before applying the gated RPC retirement migration.
- Complete real-identity storage integration tests, file-signature validation and retention controls.
- Enable and verify leaked-password protection through an authorized Supabase Auth settings change.
- Complete payment/refund/reconciliation and driver payout tests; keep Paystack test mode until explicit live approval.

### Stage B — driver and passenger economics
- Implement the true-net earnings ledger and weekly/monthly statements.
- Implement demand intelligence and safe route/price preset support.
- Finish passenger rewards only after funding, reversal and abuse controls are complete.
- Add driver partner benefits only through verified partners and clear eligibility/terms.

### Stage C — integrated service network
- Complete motorcycle parcel custody, delivery proof, claims and market-specific compliance.
- Add fleet/business accounts and partner car rental only after legal, insurance, fleet and unit-economics validation.
- Expand city by city; recruitment coverage is not live service coverage.

### Stage D — intelligence and scale
- Add explainable forecasting, anomaly detection, safety triage and city contribution dashboards.
- Add language/voice enhancements and low-bandwidth resilience.
- Run real-device, weak-network, operational drills and full release tests.

## 7. Non-negotiable controls

- Preserve existing accounts, trips, applications, verification, payment and operational records.
- No fake drivers, bookings, reviews, earnings, insurance, rewards or live coverage.
- No production payout transfer, live Paystack mode, production migration, permissions change or main-branch deployment without its release gate and explicit approval where required.
- Do not modify the protected `admin-finalize-driver-payout/index.ts` without explicit permission.
- Do not activate parcel or car-sharing services without local regulatory, insurance and operating readiness.
- TIMOVO remains one product and one account; all additions must fit the existing architecture rather than fragmenting the brand.

## 8. Public evidence references

- Bolt company overview and December 2025 scale / GMV run-rate: https://bolt.eu/en/company/
- Bolt 2025 annual result reporting: https://tradewithestonia.com/bolt-profit-2025/
- Bolt Drive official service description: https://bolt.eu/en/drive/
- inDrive 2025 company results: https://blog.indrive.com/article/2025-a-year-of-growth-for-indrive
- Reuters on inDrive 2025 revenue and profitability statement: https://www.reuters.com/world/asia-pacific/ride-hailing-app-indrive-says-revenue-up-31-2025-2026-03-16/
- Bolt Nigeria driver earning tools and benefits: https://bolt.eu/en-ng/driver/earn/nigeria/
- inDrive Nigeria driver benefits and courier services: https://indrive.com/en-ng/earn-services
- inDrive Nigeria driver welfare investment reporting: https://punchng.com/indrive-invests-n1bn-to-boost-nigerian-drivers-welfare/


## 9. TIMOVO's 20-year Nigerian prosperity compact

**Mission:** TIMOVO exists to make everyday movement and delivery safer, fairer, more dependable and more economically empowering for Nigerians. Drivers, riders/couriers and passengers are stakeholders whose welfare is part of the operating model—not disposable inputs to growth.

This is one integrated product and one account. Do not split these promises into unrelated mini-brands, disconnected wallets or fragmented programmes.

### A. Fair prices that understand Nigerian roads

- Build a route-cost and road-condition model using verified route distance, expected travel time, road surface/quality, pothole and flood risk, traffic, tolls where applicable, vehicle class, fuel/energy cost and service urgency.
- Use road-condition data as an operational estimate, not a claim of perfect knowledge. Allow drivers and passengers to report hazards; validate repeated reports and time-decay stale reports.
- Show the passenger a clear fare breakdown and why a difficult route may cost more. Show the driver the agreed gross fare, platform fee and estimated trip economics before acceptance.
- Keep driver minimum fare private and protected; do not expose a driver's confidential floor to passengers or use it to manipulate bids.
- The driver sets the offered route fare within transparent safety and marketplace guardrails. Passenger may compare and accept/decline. No compulsory passenger counter-bidding.
- Provide a fast path using a driver's pre-set route price, alongside the choice path. Never create a fake instant price where no eligible driver has supplied one.
- Poor roads must not become an excuse for arbitrary pricing. The route model must explain its estimate, identify uncertainty and permit a dispute.
- Monitor affordability by route and income-sensitive service patterns without discriminatory profiling. Provide lower-cost shared/scheduled options only where safe and operationally viable.

### B. Driver and courier livelihood

- Measure actual net earnings, not only gross fares: verified payout less platform fees, payment deductions, refunds/adjustments and separately disclosed estimated operating costs.
- Show daily, weekly and monthly statements; online hours; completed work; idle time; net earnings per online hour; distance-based economics only when distance is reliable.
- Give drivers control over availability, service types, preferred destinations and whether to accept a job. Do not punish safe declines or force unprofitable trips.
- Build transparent, funded bonuses for reliability, safety, service quality, peak coverage and long-term contribution. Publish eligibility, calculation, caps, funding source, expiry and appeal rules before a campaign begins.
- Gifts, birthday/holiday recognition, milestone awards, education support, family support and emergency assistance may be introduced through a defined welfare budget and verified eligibility—not discretionary promises that can disappear without explanation.
- Offer opt-in verified partner benefits for fuel, tyres, repairs, health cover, accident support, data and vehicle maintenance. No hidden deductions, compulsory loans or coercive exclusivity.
- Create a driver development pathway: onboarding and road-safety learning, customer service, basic vehicle care, digital/financial literacy, mentoring and access to legitimate partner opportunities.
- Build a fair complaints and appeals process. Drivers must be able to see the reason for account restrictions and submit evidence; safety-critical temporary restrictions may be applied while a prompt human review is arranged.
- Never claim TIMOVO can guarantee a driver's income, employment, financing or wealth.

### C. Passenger value and protection

- Transparent total fare before confirmation; clear distinction between driver fare, platform charge, tolls and optional extras.
- No hidden price changes after agreement. A route, stop or waiting-time change must be disclosed and mutually accepted through the app, except necessary emergency action.
- Show verified driver identity, vehicle type, colour, registration plate and relevant vehicle information before pickup.
- Provide pickup PIN, live trip sharing with consent, trusted contacts, emergency escalation, privacy-protected calling/chat and accessible support.
- Provide clear cancellation, no-show, lost-property, fare-dispute, refund and complaint processes.
- Compensation for qualifying failures must be prompt, proportionate, evidence-based and funded. Separate service-recovery credits from statutory refunds, insurance claims and safety investigations.
- Passenger rewards, referrals, milestone gifts and family/group benefits must have clear value and terms, and must never be funded by secretly reducing driver pay.
- Design for accessibility, older passengers, families, people carrying goods and passengers with limited digital literacy; keep human support available for exceptional cases.

### D. Road, weather and vehicle-condition protection

- Add route risk indicators for potholes, unpaved roads, flooding, steep or restricted roads, poor lighting and unsafe pickup/drop-off points where reliable data exists.
- Match vehicle capability to route conditions. Do not send a low-clearance vehicle onto a route flagged as unsuitable without informed driver/passenger review.
- Give drivers pre-trip vehicle inspection prompts for tyres, brakes, lights, seatbelts, mirrors, documents and visible damage; store only proportionate evidence with privacy and retention limits.
- Let drivers flag unsafe roads, vehicle faults, flooding and blocked access; use verified reports to warn later trips.
- Weather and road alerts must be time-sensitive and confidence-labelled. If the system cannot establish safety, it must not pretend the route is safe.
- Do not incentivize speeding or unsafe driving through countdowns, acceptance pressure or bonus targets.

### E. One transparent benefits and recognition system

Create one TIMOVO Benefits layer shared across passenger and driver experiences, with separate ledgers and eligibility rules:
- Passenger loyalty and service-recovery credits.
- Driver/courier performance and welfare rewards.
- Referral and community-growth rewards.
- Milestone recognition and gifts.
- Partner-funded discounts and support.
- Emergency assistance and approved claims support.

Every benefit must have a named funding source, budget cap, eligibility, expiry, accounting treatment, fraud controls and appeal route. Do not activate cash-equivalent points, credit, insurance, medical or financial promises without the relevant legal, partner, funding and operational approvals. Never mix passenger reward liabilities with driver payout liabilities.

### F. A business designed to last 20 years

- Manage each city and service line using contribution margin, cash flow, service reliability, driver livelihood and passenger affordability—not growth alone.
- Maintain a rolling multi-year financial model, cash runway, tax and statutory obligations, insurance/claims reserves, customer refund liabilities, driver payout liabilities and a contingency reserve.
- Stress-test fuel-price shocks, currency movements, inflation, payment outages, road/flood disruptions, fraud, regulatory changes, cyber incidents and sudden drops in demand.
- Diversify revenue carefully across rides, parcels, scheduled mobility, fleet/business accounts, partner car access and logistics, without forcing customers into unnecessary services.
- Avoid predatory commissions, unsustainable permanent subsidies, opaque driver debt, customer lock-in and dependence on one payment provider or one major fleet partner.
- Keep data portable and auditable, maintain tested backups and disaster recovery, document critical systems, rotate access securely and plan for leadership succession.
- Publish an annual transparency and impact report with audited or clearly labelled metrics: driver net-earnings distribution, passenger affordability, safety, complaints, compensation, service reliability, emissions/energy where measurable, and company financial health.
- Establish a stakeholder feedback council with driver/courier and passenger representation. Record feedback, decisions and outcomes; do not present consultation as decision-making power unless governance grants it.
- Review the compact annually with public change history. Core safety, privacy, fair-pay and transparency principles cannot be weakened silently.

### G. Guinness-level ambition, evidence-first

TIMOVO may pursue exceptional, independently verified achievements—for example, a record-scale verified mobility network, measurable driver livelihood improvement, service reliability or safe delivery performance. No record title, award, ranking or impact claim may be advertised until the relevant independent body validates the exact category, evidence and rules. Build something genuinely useful first; recognition must follow measurable public benefit.

## 10. Acceptance standard for every new feature

A feature is not complete merely because its screen or database table exists. It must pass all applicable checks:
1. **Driver benefit:** does it improve safety, fairness, earning clarity, autonomy or welfare without shifting hidden costs onto drivers?
2. **Passenger benefit:** does it improve affordability, safety, reliability, accessibility or recourse without hidden charges?
3. **Nigerian reality:** does it work with local roads, fuel costs, connectivity, payment behaviour, languages, regulations and city operations?
4. **Financial durability:** is there a real funding source and positive or explicitly budgeted contribution over time?
5. **Trust:** are consent, privacy, security, eligibility, evidence, appeals and human escalation addressed?
6. **Operational proof:** are real-user tests, monitoring, support procedures, recovery and measurable outcomes in place?
7. **One-platform coherence:** does it fit the existing TIMOVO account, product and ledgers rather than creating another disconnected service?

If a feature fails a critical safety, legal, funding or trust gate, keep it disabled until corrected. The promise is long-term benefit—not the illusion that every benefit can be switched on immediately.
