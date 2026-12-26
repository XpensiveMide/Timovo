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
