# TIMOVO Competitor Gap Audit — 12 December 2026

## Scope and evidence rules

This is a code-and-production-schema audit against Bolt and inDrive's publicly documented Nigeria-facing features. It distinguishes:
- **Live foundation**: code/schema exists in the current production branch/database.
- **Branch only**: code/migrations exist in PR #5 but are not in production.
- **Partial / not operational**: UI or a foundation exists, but the service, integration, response team, or end-to-end production path is not proven.
- **Missing**: no implementation evidence found in the inspected app code/schema.

Audited repository: `XpensiveMide/Timovo`
Production branch: `main`, deployed commit `48c3d1a025b131b1b131ebc792dd3c69b4462e8f`
Development branch: `feature/live-driver-discovery-fair-fares`, audited commit `dea8b933f003332ff71286fe9ab07d12a99fd518`
PR #5 remains open, draft and unmerged: https://github.com/XpensiveMide/Timovo/pull/5

Production database inspection was read-only. No production rows, schema, settings, payments, deployments or access controls were changed.

## Executive assessment

TIMOVO has a meaningful booking, driver/vehicle verification, scheduled booking, trip messaging, reviews, safety-reporting and AI-assistance foundation. PR #5 adds a substantial driver-discovery/fare and financial-control layer, but those migrations are not present in production.

The largest competitive gap is not another service tile or AI feature. It is the operational safety and reliability layer: verified pickup, trusted contacts, shareable live trip, privacy-preserving calls, a staffed incident process, and tested payment/refund/payout operations.

## Feature-by-feature status

| Capability | TIMOVO evidence | Status | Gap / decision |
|---|---|---|---|
| Driver identity and vehicle document review | Production has drivers, vehicles, driver/vehicle document tables and guarded MFA admin review | Live foundation | Add recurring selfie/liveness checks and operational re-verification; validate in real onboarding |
| Driver discovery / nearby availability | `driver_presence` and `customer_find_nearby_drivers` are in PR #5; absent from production | Branch only | Reconcile production migration safely, then prove real GPS freshness and dispatch on real devices |
| Driver-set offers / passenger chooses | Existing bookings/offers plus branch offer flow and atomic acceptance safeguards | Partial / branch enhancement | Validate driver can see route and submit/counter a fare, passenger can compare ETA/vehicle/fare, and no fare changes after acceptance without consent |
| Route visibility before accepting | Booking records contain pickup/destination and driver offer flow uses booking context | Partial | Test the exact driver screen and prevent acceptance when route details are incomplete |
| Fair-fare guidance | `customer_get_fair_fare_guide` in PR #5; absent from production | Branch only | Release only after migration reconciliation; use exact-route completed-trip comparables and clearly say when sample size is insufficient |
| Scheduled rides | Production scheduled-booking foundation and concurrency safeguards exist | Live foundation | Real-device dispatch-window, driver confirmation, cancellation and no-show tests still required |
| Vehicle make/model/colour/plate before pickup | Production vehicle records and branch passenger offer summaries | Partial | Confirm the assigned vehicle is always the verified vehicle and is displayed before pickup; test mismatches |
| Ratings and reviews | Production `trip_reviews` table and app review queries | Live foundation | Add abuse/fraud moderation, response/appeal process and review-quality monitoring |
| Trip chat / notifications | Production `trip_messages`, `notifications`, `trip_updates`; branch adds realtime/fallback behavior | Live foundation / branch enhancement | Test delivery, unread state, retention and failure fallback on physical devices |
| Safety incident reporting | Production `trip_safety_reports` and account reporting flow | Live foundation | Needs staffed triage, severity levels, response SLA, evidence preservation, escalation and closure |
| SOS / emergency assistance | Current UI only offers a phone dialler link to Nigeria 112 and explicitly says TIMOVO does not contact emergency services or dispatch responders | Partial, not equivalent to Bolt/inDrive response | Build an actual monitored incident workflow before advertising in-app emergency response |
| Trusted emergency contacts | No verified in-app contact management/notification workflow found | Missing | Add contact verification, consent, alert delivery and testable failure handling |
| Pickup PIN / trip-start verification | No pickup-code implementation found | Missing | Add a one-time, booking-bound PIN; require correct PIN before trip start; protect against replay |
| Shareable live trip link | Driver location records exist, but no verified public, expiring, access-controlled share-link workflow found | Missing / unproven | Build expiring, revocable, privacy-minimised trip sharing; do not expose stable driver identifiers |
| Masked in-app calling | No verified masked-call provider integration found | Missing | Choose provider, verify Nigerian coverage/cost, then implement call relay and abuse controls |
| Voice/video calls | No voice or video call implementation found | Missing | Defer video; consider masked voice only after provider and safety review |
| Ride anomaly / route-deviation alerts | No proven automated ride-check workflow found | Missing | Add after reliable GPS and incident operations; avoid false reassurance from GPS alone |
| Passenger/driver mutual safety profiles | Reviews and verification foundations exist | Partial | Add clear profile verification state, conduct reporting and driver ability to report unsafe passengers |
| Payments | Paystack return/reconciliation code and payment-attempt records exist; branch adds secure ledger/payout foundations | Partial / branch only | Production checkout, webhook, refunds, settlement and payout end-to-end tests remain release blockers |
| Driver earnings transparency | Branch commission/ledger and payout design exists; production ledger tables are absent | Branch only | Show gross fare, platform commission, adjustments and net payout before acceptance and in statements |
| Human support / 24-7 response | Support and reporting references exist; no verified staffed 24/7 operational service or SLA evidence | Not operationally proven | Establish support ownership, hours, escalation and incident rota before claiming 24/7 support |
| Women-focused ride option | No verified women-only matching/driver supply controls found | Missing | Do not launch as a label only; require opt-in controls, adequate female driver supply, privacy and incident safeguards |
| TIMOVO AI journey assistant | Public text-based journey assistant and driver-help assistant are present; AI safety tests exist | Partial / development | Verify booking handoff and failure handling; voice booking is not implemented |
| Express / parcel / logistics | Service tiles and roadmap references exist | Marketing/UI foundation only | Need separate order lifecycle, courier/vehicle eligibility, pricing, proof of delivery, claims and live operator supply |
| Corporate / business transport | Product direction exists, but no proven complete corporate account, invoicing and fleet-management workflow found | Missing / roadmap | Defer until core rides and support are stable |
| Nationwide availability | Town directory contains 233 towns; only 31 towns across 24 states and FCT were designated active in the current operations record | Limited coverage | Market active service towns only; expand when approved driver supply and support are ready |

## What Bolt and inDrive make table-stakes

Public product pages and Nigeria-facing information show:
- Bolt documents pickup codes, trusted contacts, emergency assist, share location, masked calls, 24/7 support and Women for Women (availability can vary by market).
- inDrive documents driver choice, fare offers/counteroffers, route visibility, verified drivers, trip sharing, emergency contacts, emergency calling and 24/7 support.
- inDrive's Nigeria help page says drivers can accept or counter a passenger's initial fare and that the accepted fare cannot be increased during the ride.
- Bolt Nigeria's published interview describes driver vetting, emergency features for drivers and tracked incident handling.

References:
- Bolt safety: https://bolt.eu/en/rides/safety/
- Bolt Nigeria safety interview: https://businessday.ng/interview/article/we-are-committed-to-setting-high-safety-standard-for-ride-hailing-bolt-nigerias-md/
- inDrive Nigeria city rides: https://indrive.com/en-ng/city-rides
- inDrive Nigeria passenger safety: https://indrive.com/en-ng/safety/passengers
- inDrive Nigeria fare rules: https://indrive.com/en-ng/help/passengers/how-fares-are-calculated
- inDrive Nigeria driver offer model: https://indrive.com/en-ng/driver

## Prioritised delivery backlog

### P0 — Required before a responsible public ride launch
1. Complete and reconcile PR #5 migrations with production without resetting existing vehicle approvals or assuming migration filenames equal applied versions.
2. Run physical iPhone passenger-to-driver journey tests: signup/sign-in, nearby discovery, fare offer, passenger selection, acceptance, arrival, trip start, completion, cancellation and reconnect.
3. Add pickup PIN and require it before trip start.
4. Build trusted contacts and an expiring, revocable live-trip share link.
5. Turn safety reports into a staffed incident workflow with severity, ownership, timestamps, escalation, evidence retention and closure.
6. Finish Paystack sandbox checkout, webhook signature verification, duplicate-event handling, refunds, reconciliation and payout tests; no live money movement until separately approved.
7. Establish a real support channel, operating hours, escalation owner and incident rota. Do not advertise 24/7 support until it exists.
8. Verify active service towns, actual driver supply, vehicle approvals and local operating requirements; keep other towns marked coming soon.

### P1 — Strong competitive parity
1. Add masked in-app voice calling after provider feasibility and Nigerian number coverage are confirmed.
2. Add repeat selfie/liveness verification and vehicle re-checks.
3. Add driver and passenger safety profiles, fair cancellation/no-show rules, appeals and abuse controls.
4. Add driver earnings statement and fare breakdown showing commission and net amount.
5. Add ride anomaly/route-deviation detection only after reliable GPS and human incident handling exist.
6. Improve fare guidance and ETA reliability using enough local trip data.

### P2 — Differentiation after core rides are reliable
1. Voice AI booking with explicit confirmation before creating a booking.
2. Women-focused matching only when sufficient verified driver supply and safeguards exist.
3. Express delivery with courier assignment, tracking and proof of delivery.
4. Logistics and corporate transport with separate operational workflows.
5. Video calls only if customer research demonstrates a real need and privacy/safety review approves it.

## Release and communication rules

- Do not describe branch-only features as live.
- Do not advertise 24/7 human support, live emergency dispatch, insured trips, women-only matching, masked calling, pickup codes or live share links until they are implemented, contracted where needed, and tested.
- Do not claim nationwide live service from a town directory.
- Keep the current production website and production database unchanged until the user explicitly approves a release.
- Do not use real user accounts as test fixtures.
- No paid staging project, paid plan, production migration, production deployment or real payment without explicit approval.

## Recommended next engineering task

The best next task is a **Safety & Trust foundation**: implement a booking-bound pickup PIN, verified emergency contacts, and a secure expiring live-trip share link, with database policies and isolated tests. In parallel, define the human incident-response process. Do not start with video calling or more service tiles; the safety workflow closes a more important gap against both competitors.


## Follow-up implementation update — 12 December 2026

The branch-only Safety & Trust foundation now addresses several previously identified gaps:
- Pickup PIN verification is implemented in the passenger and driver interfaces and guarded by the database before trip start.
- Expiring, revocable trip-share links and a limited public viewer are implemented.
- Passengers and drivers can save up to three private emergency contacts, but the records are unverified and no alerts are delivered yet.

These are development-branch features, not production capabilities. The isolated schema replay and local Auth integration suite must pass before the branch can be considered release-ready. Phone OTP verification, automatic contact alerts, staffed emergency dispatch and masked calls remain outstanding.


## 12 December 2026 — Safety triage implementation update

A new branch-only migration, `20261212000700_safety_report_triage.sql`, adds:
- Priority levels: low, normal, high and critical.
- Assignment to an allow-listed administrator.
- Acknowledgement, first-response and closure timestamps.
- An MFA-protected administrator RPC that validates the assignee, updates triage state and notifies the reporter.

The Control Tower safety queue now displays priority, assignment and response timestamps, and allows an administrator to assign a report to themselves. Status changes use the new triage RPC.

This is an internal case-management foundation only. It does not create a staffed response rota, emergency dispatch, guaranteed response SLA or 24/7 support. The migration remains branch-only until the full disposable schema replay and release review pass.
