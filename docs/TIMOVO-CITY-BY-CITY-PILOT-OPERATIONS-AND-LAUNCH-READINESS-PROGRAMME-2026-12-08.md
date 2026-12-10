# TIMOVO City-by-City Pilot Operations and Launch Readiness Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only operational assessment and proposed launch programme  
**Scope:** Nigeria-first pilot, with an expansion framework for other countries  
**Change boundary:** Documentation only. No application code, database schema, rows, accounts, bookings, driver records, service-city flags, storage objects, payment settings or deployments were changed.

## 1. Executive decision

TIMOVO should not launch all cities at once. It should prove a safe, reliable, affordable and supportable service in one tightly bounded operating area, then expand in controlled stages.

**Current recommendation: do not open public ride-hailing dispatch yet.** The read-only baseline shows that the platform is not operationally ready for a public pilot:
- The service-city directory contains 37 Nigerian city entries; 25 are currently marked active and 12 inactive.
- All six intended initial markets—Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City—are marked active in the directory. This is a configuration flag, not proof of available drivers, insurance, customer support or local operating readiness.
- The drivers table currently contains one driver record in total; it is approved but has no operating state or city recorded and is not available.
- The bookings table currently contains one booking, created in the last 30 days; there are no completed bookings and only one city represented in booking history.
- The current product is a request-and-driver-offer marketplace, not a proven automatic-dispatch operation.
- The Phase 0 backup and migration readiness gate remains blocked: complete migration provenance, database-plus-Storage backup and isolated restore evidence have not been established.

These are a snapshot of the connected project at the time of this review. They are not a forecast of future recruitment or demand. No user-level booking or driver data was inspected for this programme; the counts above are aggregate only.

**Launch principle:** an active city flag must never be treated as permission to advertise service or accept public bookings. A city can be enabled for public operations only after every relevant readiness gate is evidenced and signed off.

## 2. What TIMOVO is launching

The first operational release should be intentionally narrow:
- Passenger ride requests with driver-proposed fares and passenger choice.
- Only explicitly approved vehicle classes and verified individual vehicles.
- Defined pickup/drop-off service zones and operating hours.
- Human support and incident escalation during all advertised operating hours.
- Clear driver and passenger conduct rules.
- Reliable cancellation, trip completion, notification and complaint handling.
- Cash or other payment modes only where the applicable workflow is safe, reconciled and approved. Online payments remain blocked until the separate payment-integrity NO-GO findings are resolved.

Do not activate every service category (Express, Logistics, Executive and Business) simply because the interface displays them. Each service type requires its own operating procedures, pricing, vehicle requirements, insurance/legal review, customer support and acceptance tests. Launch the smallest safe service set first.

## 3. Read-only live baseline

### 3.1 Service-city directory

The live `service_cities` directory has 37 rows: 25 active and 12 inactive. The six intended launch cities are currently flagged active:
- Akure, Ondo State.
- Ado-Ekiti, Ekiti State.
- Osogbo, Osun State.
- Ibadan, Oyo State.
- Lagos, Lagos State.
- Benin City, Edo State.

The directory is a coverage selector and driver operating-area reference. It does not contain evidence of:
- Verified driver supply by zone and time.
- Passenger demand or trip conversion.
- City manager or duty support coverage.
- Local insurance and operating compliance.
- Pickup density, service boundaries or dispatch performance.
- Safe and reliable emergency escalation.

Do not change active flags as part of this document. Before a public launch, the city activation process must be tied to an approved readiness record, not just a boolean field.

### 3.2 Driver supply

Aggregate inspection of the current `drivers` table found one driver record. It is approved, unavailable and has no operating city or state recorded. There is no evidence in this baseline of a deployable driver network in any of the six launch cities.

This is not a reason to recruit indiscriminately. TIMOVO should recruit a small, verified cohort in the selected pilot zone, check actual availability and vehicle readiness, and only then invite a controlled group of passengers.

### 3.3 Booking history

The current aggregate booking baseline is one booking in total, one created in the last 30 days, zero completed bookings and one city with booking history. The sample is far too small to estimate demand, completion rate, average fares, driver utilization, cancellations or city economics.

Do not advertise a city as “live” based on a test booking or a service-city row. Demand and reliability must be measured during a controlled pilot.

### 3.4 Product and operational blockers

Previously verified project audits identify unresolved blockers:
- Driver approval is not the same as per-vehicle approval; exact vehicle identity is not yet fully bound immutably to each booking.
- Driver onboarding needs stronger vehicle-specific documents, expiry controls and operational standards.
- Live location has staleness/accuracy and reconnect limitations; foreground-only tracking is not sufficient for a robust production safety promise.
- The current emergency control opens the local 112 dialler; it does not dispatch TIMOVO responders.
- Safety reports generate in-app notifications but do not prove human acknowledgement or staffed response.
- The booking and offer flow still needs duplicate-submission/idempotency, expiry and concurrency acceptance tests.
- Payment attempts do not yet form a complete booking settlement, immutable ledger, refund and reconciliation system. Live online payments remain NO-GO.
- Full database and Storage backup/restore readiness remains unproven.

A city pilot cannot compensate for platform-level safety, data recovery or financial-integrity blockers.

## 4. City sequencing recommendation

The order below is a planning hypothesis, not a claim about market size or proven demand. Validate each choice with local driver recruitment, passenger interviews, trip corridors, competitor availability, operating costs and regulatory review.

### Pilot 1 — Akure, Ondo State

**Why consider it first:** it is one of the intended launch cities and offers a bounded starting point for validating the complete product and support workflow without initially taking on the complexity of a multi-zone megacity.

**Proposed pilot boundary:** a small number of agreed pickup/drop-off corridors and published operating hours. Do not claim citywide coverage until supply density supports it.

**Must prove:** enough approved drivers across the chosen zones and hours; reliable vehicle presentation; completed trips; safe support coverage; transparent fare acceptance; and a repeatable driver onboarding process.

### Pilot 2 — Ado-Ekiti, Ekiti State

Proceed only after Akure meets its expansion gates. Validate whether the operating playbook, driver recruitment, service-zone definition and support process transfer to a second city without relying on the first city’s team for every incident.

### Pilot 3 — Osogbo, Osun State

Use this stage to test cross-city operational consistency, driver availability by time, support handover and whether the product remains reliable when local operating conditions differ.

### Pilot 4 — Ibadan, Oyo State

Treat Ibadan as a larger and more complex expansion. Define sub-city zones, peak-hour supply, pickup access, traffic effects, support workload and incident escalation before increasing the operating footprint.

### Pilot 5 — Benin City, Edo State

Validate a separate operating network and local compliance. Do not assume that driver supply or support coverage from another state can service Benin City.

### Pilot 6 — Lagos, Lagos State

Treat Lagos as a major-scale readiness challenge, not an automatic first launch simply because it is a large market. Require stronger supply density, zone-by-zone operations, traffic-aware estimates, robust support staffing, insurance/legal review, incident coverage and payment reconciliation before opening.

**Sequencing rule:** if local evidence shows another city has stronger verified supply and lower operational risk, the order can change. The gates must not change.

## 5. Pilot recruitment and supply plan

### 5.1 Recruit for a defined service zone, not a city-wide headline number

A city launch needs drivers who are:
- Approved by the existing driver-verification process.
- Equipped with a vehicle that is independently checked and approved for the actual service.
- Legally licensed and insured for the service they perform.
- Available in the zone and time windows being advertised.
- Familiar with the driver app, fare offer process, conduct standards, cancellation rules and support pathway.
- Able to complete a test booking and demonstrate location, communication and safe pickup procedures.

Do not count pending applicants, unverified vehicles, drivers who have not completed orientation or drivers who cannot be reached as operational supply.

### 5.2 Supply measurement

Track by city, zone, vehicle class and time band:
- Applicants started.
- Applicants completing documents.
- Driver approval rate and reasons for rejection.
- Vehicle approval rate.
- Drivers who passed orientation and test booking.
- Drivers who explicitly opted into pilot availability.
- Drivers actually online and reachable.
- Drivers accepting requests and submitting offers.
- Offer response time and booking conversion.
- Driver cancellations, passenger cancellations and no-shows.
- Completed trips per active driver and driver net earnings.

Use actual active/reachable drivers rather than registered account totals. Do not pressure drivers to remain online or accept unprofitable requests.

### 5.3 Driver onboarding cohort

For each pilot cohort:
1. Explain the platform, service area, fare model and commission policy before activation.
2. Verify identity, licence, insurance and required documents.
3. Independently verify the specific vehicle and its documents.
4. Confirm vehicle arrangement and lawful authority to use it.
5. Explain respectful conduct, anti-harassment, anti-violence and non-retaliation rules.
6. Train on offer submission, pickup confirmation, exact vehicle display, cancellation, trip completion and incident reporting.
7. Complete a synthetic or controlled test booking before public eligibility.
8. Record driver consent to pilot terms and support contact information.
9. Confirm driver availability voluntarily, by operating zone and time.

No driver should be promised guaranteed income, trip volume or bonuses unless a funded and approved programme explicitly supports the promise.

## 6. Passenger demand and launch preparation

### 6.1 Demand discovery before public launch

For the proposed pilot area:
- Interview prospective passengers about common trip corridors, time-of-day needs, vehicle preferences and current transport pain points.
- Interview local businesses only if business delivery is in the planned service scope.
- Identify pickup points where safe stopping and passenger identification are practical.
- Test how passengers understand driver-proposed fares and compare offers.
- Validate affordability with real users; do not infer a fare from competitor marketing alone.
- Explain the pilot coverage area and operating hours accurately.

Avoid collecting unnecessary personal information during demand research. Do not scrape contact lists or send unsolicited bulk messages.

### 6.2 Passenger onboarding

Before the first public booking, passengers should understand:
- How to create and secure an account.
- Which service zones and hours are supported.
- How drivers submit fares and how passengers choose.
- Which vehicle and driver details they will see before pickup.
- How to identify the correct vehicle and driver.
- Cancellation, waiting and no-show rules.
- What payment methods are actually available.
- How to reach support and report unsafe conduct.
- That the emergency dialler does not mean TIMOVO has dispatched responders.

The first booking should be guided and predictable. Do not market a feature that has not passed end-to-end testing.

## 7. Minimum operational staffing

Before any public pilot, assign named people to the following responsibilities. One person may hold more than one role in a small pilot, but accountability and coverage must be explicit.

| Responsibility | Minimum evidence before launch |
|---|---|
| City operations owner | Named accountable person, published contact route, daily operating checklist |
| Driver onboarding/verification | Authorized reviewer, queue coverage, rejection/expiry process |
| Safety incident owner | Staffed escalation route during all advertised operating hours, backup and escalation procedure |
| Customer/driver support | Monitored inbox/queue, acknowledgement tracking, complaint ownership |
| Trip operations | Booking monitoring, cancellation and driver unavailability handling |
| Payments/reconciliation | Named financial owner; no live online payment until payment NO-GO blockers are closed |
| Technical incident response | Responsible engineer/operator, rollback plan and monitoring |
| Privacy/security | Access-control owner, incident/breach escalation and evidence retention policy |

Do not claim 24/7 support unless it is genuinely staffed, monitored and tested 24/7. Do not use an unmonitored phone number or a notification-only inbox as the safety response channel.

## 8. Service-zone and operating-hours design

Each city pilot must publish:
- Exact service boundary and any excluded areas.
- Supported vehicle/service categories.
- Operating hours by local time.
- Known pickup restrictions and safe meeting points.
- Whether trips may cross the boundary and how the return journey is handled.
- Support hours and urgent incident escalation route.
- What happens when no driver is available.

Start with a small, contiguous zone where drivers can reach requests predictably. Expand the boundary only when pickup times, driver availability and safe coverage are consistently acceptable.

Do not use a city-level active flag as a substitute for geospatial service-zone enforcement. The server must ultimately enforce the approved operating coverage; hiding a city option in the browser is not a security boundary.

## 9. Pilot readiness scorecard

Every item is a gate. A high average score cannot compensate for a failed safety, backup, payment or legal gate.

| Gate | Required evidence | Current assessment |
|---|---|---|
| Legal and regulatory | Written review of transport, insurance, data protection, tax, employment/contractor and consumer obligations | Not evidenced in this audit |
| Driver supply | Minimum viable cohort of approved, reachable drivers in the actual pilot zone and operating hours | Not ready; one approved driver record, no operating city, unavailable |
| Vehicle safety | Individual vehicle approval, valid documents, booking-bound vehicle identity and substitution control | Not ready; prior audits identify gaps |
| Passenger safety | Accurate identity/vehicle display, safe pickup flow and tested reporting | Not ready |
| Human support | Named staff, coverage, acknowledgement, escalation and appeal process | Not evidenced as operational |
| Booking reliability | Idempotency, offer expiry, concurrency, reconnect and end-to-end trip tests pass | Not ready; prior audits identify unresolved tests/gaps |
| Location integrity | Accurate freshness/accuracy display, reconnect and privacy tests pass | Not ready; prior audit identifies gaps |
| Payment integrity | End-to-end payment, webhook idempotency, ledger, refund, cancellation and reconciliation tests | NO-GO for live online payments |
| Backup and recovery | Exact migration provenance, full database and Storage backup, isolated restore rehearsal | BLOCKED / not evidenced |
| Driver economics | Real city cost inputs, disclosed deductions, viable net earnings and cancellation policy | Not validated |
| Passenger demand | Evidence of repeatable demand in the actual service zone | Not established; one booking in baseline |
| Technical operations | Monitoring, incident response, rollback and deploy verification | Not evidenced for a public pilot |

### Non-negotiable stop gates

Do not proceed to public rides if any of these are unresolved:
1. No verified backup and successful isolated restore.
2. No legal/insurance clearance for the proposed service and city.
3. No verified driver and vehicle readiness.
4. No staffed safety and support coverage for advertised hours.
5. Booking state, identity or location defects that could expose users to material risk.
6. No tested cancellation, incident and account restriction appeal process.
7. Any unresolved critical security finding.
8. Live online payment enabled before payment-integrity gates pass.

## 10. Controlled pilot stages

### Stage A — Internal product validation

Use synthetic test accounts and test data in an isolated environment. Test passenger, driver and admin journeys, including failures and network interruptions. Do not use real public passengers.

### Stage B — Closed operational rehearsal

Use a small invited cohort only after the safety, backup, legal, vehicle and support gates are met. Clearly identify the service as a controlled pilot. Use a lawful and approved payment arrangement; do not imply that payment is protected if it is not.

### Stage C — Limited public pilot

Open only the approved service zone and operating hours. Cap onboarding and demand to what the verified driver and support teams can safely handle. Review performance daily. Maintain a clear pause switch and incident escalation route.

### Stage D — Stabilization

Do not expand during unresolved severe incidents, payment mismatches, repeated failed pickups, unreliable location or overloaded support. Fix root causes and repeat the acceptance tests.

### Stage E — Next-city approval

The next city requires a written review of the previous pilot, fresh local compliance checks, new driver supply evidence, support staffing, local costs and a new signed readiness record.

## 11. Suggested pilot metrics and decision rules

Establish a baseline before choosing numerical public targets. During the controlled pilot, measure:
- Request-to-first-offer time.
- Request-to-accepted-driver time.
- Percentage of requests receiving at least one eligible offer.
- Passenger offer acceptance and abandonment.
- Driver arrival and pickup reliability.
- Completed trips / accepted bookings.
- Passenger and driver cancellation rates with reason categories.
- No-show rates.
- Median and 90th percentile pickup time.
- Location freshness and reconnect success.
- Support acknowledgement and resolution by priority.
- Safety incidents and time to human acknowledgement.
- Payment reconciliation exceptions (must be zero unresolved before online payment rollout).
- Driver net earnings per engaged hour after fuel, maintenance, vehicle costs, data and unpaid pickup/idle time.
- Passenger fare affordability and repeat usage.
- App crash/error rates and failed booking submissions.

Do not set arbitrary thresholds from guesswork. Before pilot start, the city owner must approve numeric targets based on the service model and available staffing. Safety, legal, backup and financial stop gates remain absolute even if commercial metrics are strong.

## 12. City economics and affordability

For each pilot city, collect actual, documented local inputs:
- Fuel/energy prices and consumption by vehicle class.
- Vehicle owner/rental/lease terms.
- Routine maintenance, tyres and repairs.
- Insurance and licensing costs.
- Data and connectivity costs.
- Driver time and unpaid pickup distance.
- Expected demand by time and zone.
- Payment processing and refund costs where applicable.
- Support staffing, safety operations and incident costs.

Calculate driver net earnings after realistic operating costs. Compare passenger total fare with local alternatives and user willingness to pay. Keep service-specific cost models separate for rides, motorcycles, vans and delivery vehicles.

Do not subsidize fares with unfunded promises. If TIMOVO funds an introductory promotion, record the subsidy source, duration, maximum liability and end date. Do not allow promotions to obscure the underlying fare or driver pay.

## 13. Communications and launch marketing

Marketing must match verified coverage:
- State the exact city, zones, services and hours available.
- Avoid “available everywhere” or “instant pickup” claims without evidence.
- Do not claim emergency dispatch, 24/7 support, insurance cover, verified vehicles or secure payments unless the specific feature and operating process have been verified.
- Explain the driver-proposed fare model honestly.
- Make it easy to report an issue and reach a human during published support hours.
- Give drivers clear, non-coercive recruitment information, including costs, fees, eligibility and expected work realities.

Start with local community and business partnerships that can be served reliably. Do not buy large-scale advertising before supply and support are stable.

## 14. Pause, rollback and incident rules

The city operations owner must be able to pause new booking intake for the affected zone if:
- Safety response coverage becomes unavailable.
- Verified driver supply falls below the approved operational minimum.
- A serious vehicle identity or verification issue is discovered.
- Booking state or location integrity becomes unreliable.
- A security incident may expose user data.
- Payment state is uncertain or duplicate charging is suspected.
- Support backlog exceeds safe handling capacity.

A pause should stop new demand without corrupting active bookings. Existing trips must be handled under an approved safe-completion/incident procedure. Never disable user access to their records or erase reports to make a dashboard look healthy.

Record incident time, decision owner, affected zone/service, user communications, active-trip handling, remediation and restart approval. Restart only after the cause is understood and relevant tests pass.

## 15. Governance and expansion approval

Each city should have a versioned launch record containing:
- City and exact service-zone map.
- Services and vehicle classes allowed.
- Operating hours and support hours.
- Legal/insurance review sign-off.
- Driver and vehicle cohort evidence.
- Safety and support staffing roster.
- Test results and unresolved known limitations.
- Pricing and driver net-earnings validation.
- Backup/restore and security gate status.
- Incident/pause plan.
- Approving owners and approval date.

A city launch approval must be explicit. No developer or admin should infer launch authorization from a database flag, code merge, successful deployment or marketing request.

## 16. Global expansion framework

After Nigeria pilots are stable, repeat the same framework in each new country:
- Local legal entity/partner and regulatory review.
- Country-specific transport and insurance requirements.
- Local currency, tax and payment-provider reconciliation.
- Local driver eligibility and vehicle standards.
- Local-language support and safety escalation.
- Data protection, residency and retention rules.
- Local fare economics and driver net earnings.
- Country-specific emergency information and staffed response.
- Separate readiness sign-off before each new city.

Do not copy Nigerian fare, commission, driver-document or legal assumptions into another jurisdiction.

## 17. Immediate next steps — no production changes

1. Keep all six intended cities as planning candidates; do not interpret their active flags as launch approval.
2. Select one pilot candidate only after comparing local recruitment and operational evidence.
3. Recover exact migration provenance and complete the database-plus-Storage backup/restore process on a trusted computer.
4. Close vehicle-level verification and booking-bound vehicle identity gaps.
5. Complete booking concurrency, idempotency, expiry and reconnect tests.
6. Establish actual staffed support and safety coverage, including a backup person.
7. Complete legal/insurance review for the first service and zone.
8. Validate driver earnings and passenger affordability with real local data.
9. Keep online payments disabled until payment-integrity controls and refund/reconciliation are proven.
10. Run synthetic end-to-end tests before any closed pilot.

## 18. Explicit change boundary

This programme is a read-only assessment and proposed operating plan:
- No service-city active flag was changed.
- No driver or passenger was contacted.
- No driver, booking or profile record was changed.
- No recruitment, marketing or public launch was initiated.
- No schema, source code, Storage, payment or deployment changes were made.
- No city is declared operationally ready by this document.

**Final decision:** TIMOVO should earn the right to expand. Prove the complete service in one bounded zone, protect both sides, measure real economics and support performance, and expand only when the evidence supports it.
