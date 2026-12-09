# TIMOVO Fleet Onboarding, Pilot Activation and First-Trip Launch Readiness Standard

**Date:** 2026-12-09  
**Branch:** feature/timovo-live-trip-map  
**Status:** Readiness and release-gate specification — no fleet or city is activated by this document

## 1. Objective

Provide a controlled path from an interested fleet owner to a fleet that is verified, contractually ready, operationally staffed and permitted to accept its first TIMOVO booking.

A signup, uploaded document, approved profile or configured city does not by itself mean the fleet is ready. Readiness is a set of independently evidenced gates. The system must show exactly which gates passed, which remain pending and who is authorized to approve them.

## 2. Onboarding stages

1. Interest registered
2. Owner identity and business authority submitted
3. Fleet account reviewed
4. Commercial model and agreement accepted
5. Vehicle assets submitted
6. Vehicle identity and compliance reviewed
7. Driver identities verified independently
8. Driver-to-vehicle access accepted
9. Vehicle/service eligibility confirmed
10. Operations and safety contacts verified
11. Payment and settlement model approved for the pilot
12. Training and operating rules acknowledged
13. Controlled pilot authorization granted
14. First booking readiness rechecked
15. First trip completed and reconciled
16. Pilot review and continued activation decision

Each stage must have a named responsible role, required evidence, status, timestamp and reason for rejection or return. Do not skip a stage by manually changing a dashboard badge.

## 3. Fleet owner onboarding

Collect only what is necessary for the chosen legal/commercial model:
- owner's legal identity and contact channel;
- business/legal entity details where applicable;
- evidence that the person may act for the business or vehicle owner;
- operating territory and proposed services;
- fleet size and asset list;
- commercial model (owner-driver, rental, employed/engaged drivers, managed fleet);
- authorized representative and escalation contact;
- acceptance of platform terms and privacy notice.

Verify the person and authority using an approved process before granting owner powers. Do not treat possession of a phone number, email address or uploaded image as proof of business ownership.

If the applicant is an individual vehicle owner, do not force a company registration field unless legally required for the service. Requirements must be reviewed for the applicable jurisdiction.

## 4. Vehicle and driver onboarding

### Vehicle
For each physical vehicle:
- create one canonical asset record;
- capture registration identity, make/model, type, colour and exterior images;
- collect required private evidence for the specific territory and service;
- check duplicate/identity mismatch signals;
- review ownership or lawful-use authority;
- record service-specific eligibility and expiry;
- record reviewer and decision history.

A vehicle submitted by an owner must not be treated as a driver's approved vehicle until the relevant access relationship and eligibility checks are complete.

### Driver
- driver creates or uses their own TIMOVO account;
- driver completes independent TIMOVO identity and licence checks;
- driver reviews the specific vehicle and commercial agreement;
- driver accepts or declines access;
- system records scope, start/end, services and revocation terms;
- driver receives clear safety and passenger-conduct training.

An owner or manager cannot create a driver's consent or approve TIMOVO driver verification on the driver's behalf.

## 5. Commercial and legal readiness

Before pilot approval, document:
- chosen commercial model and parties;
- platform commission/fee policy and effective date;
- owner-driver rental or compensation terms, if applicable;
- who contracts with passenger or business customer;
- fare, cancellation, refund and dispute rules;
- payment collection, reconciliation and payout responsibilities;
- insurance and statutory compliance responsibilities;
- data processing and evidence retention;
- complaints, appeals and termination.

If a material term is undecided, mark the relevant capability unavailable. Do not use a generic “accepted” checkbox to conceal missing terms.

## 6. City and service activation gates

TIMOVO must activate city/service combinations individually. A city appearing in a database list or marketing graphic does not prove operational coverage.

For each proposed city and service:
1. confirm applicable licensing and statutory requirements;
2. verify a sufficient number of eligible vehicles and drivers;
3. verify service areas and realistic pickup coverage;
4. validate route, geocoding and ETA provider behavior;
5. test booking, driver offer, passenger acceptance and cancellation;
6. test vehicle identity display and passenger approval;
7. confirm payment collection/refund and driver/owner settlement model;
8. verify customer support and safety escalation coverage for advertised hours;
9. confirm emergency and roadside guidance;
10. run test bookings and controlled real-world pilot checks;
11. approve a named operating owner and launch date;
12. publish only the exact service areas and services that passed.

Do not claim “available across Nigeria” while only a subset of cities or service types is actually operational. National expansion is a sequence of validated local launches.

## 7. Operational staffing and support

Before accepting public trips, define:
- who monitors onboarding and compliance queues;
- who handles passenger and driver support;
- who owns safety incident triage;
- who may place and clear dispatch holds;
- who handles payment reconciliation and disputes;
- advertised operating hours;
- escalation contacts and backup cover;
- response targets supported by actual staffing.

If no staffed support is available, disclose self-service limits and do not advertise 24/7 assistance.

## 8. First-trip readiness gate

Immediately before a booking is allowed to proceed, the server must recheck:
- city and service are activated;
- booking details are complete and within service scope;
- driver is verified, eligible and available;
- vehicle is approved, current and not held;
- driver has active consented access to that exact vehicle;
- vehicle is bound to the booking;
- no conflicting active vehicle/driver assignment exists;
- driver offer is current and valid;
- passenger has accepted the exact fare;
- passenger has seen and approved the exact vehicle identity;
- payment method and status are valid for the pilot's approved payment model;
- required safety/support controls are active.

The check must be authoritative and transactional. A stale frontend badge or prior approval cannot replace a current server-side decision.

## 9. First-trip operating checklist

Before pickup:
- passenger can see driver identity and approved vehicle details;
- passenger can report a mismatch or decline the vehicle;
- driver sees the agreed pickup and service scope;
- both parties have access to safe trip communication;
- no private identity documents are exposed.

At pickup:
- driver confirms arrival through the supported workflow;
- passenger confirms the vehicle matches;
- trip cannot start if the vehicle approval gate is unresolved;
- any vehicle substitution requires fresh identity review and passenger approval.

During trip:
- location and trip status are shown only where supported and consented;
- no fabricated ETA or support response is displayed;
- safety and breakdown reporting remains accessible;
- changes to fare/scope require explicit consent and audit.

After trip:
- completion is server-confirmed;
- payment and refund status remain distinct from trip status;
- driver and owner statements reflect only reconciled ledger entries;
- rating/review flow follows eligibility and anti-abuse rules;
- any incident or defect is linked to the correct trip and vehicle.

## 10. Pilot limits and controlled growth

The first pilot should have a deliberately small, named fleet and a clearly bounded service area. Expansion requires evidence from completed trips, customer support, safety, payment reconciliation and driver retention.

Pilot limits should specify:
- maximum active vehicles and drivers;
- exact operating hours;
- exact pickup/service zones;
- enabled service types;
- payment methods;
- support coverage;
- escalation thresholds;
- stop/pause authority;
- review cadence and success criteria.

Do not use an arbitrary fleet-size target as proof of safety or product-market fit. Select limits based on actual staffing and operational capability.

## 11. Launch dashboard and audit record

The launch console should show separate gates:
- owner authority;
- vehicle identity/compliance;
- driver verification;
- driver-vehicle consent;
- service eligibility;
- commercial agreement;
- payment/settlement readiness;
- support/safety readiness;
- city/service authorization;
- technical acceptance tests.

Each gate needs status (not started, pending, passed, failed, expired, waived with authorized reason), evidence reference, approver and timestamp. A waiver must be exceptional, scoped, time-limited and auditable; legal/safety-critical gates must not be waived by a fleet owner.

## 12. Stop-launch and rollback triggers

Pause new bookings in the affected scope if:
- critical safety defect or compliance failure is discovered;
- vehicle identity or driver access cannot be verified;
- payment/refund reconciliation is materially inconsistent;
- passenger vehicle approval is bypassed;
- support/safety coverage is unavailable contrary to advertised promise;
- unauthorized access or serious privacy incident occurs;
- dispatch, location or booking integrity fails;
- a regulator, insurer or payment provider requires suspension.

A pause must not strand passengers already on trips. Active-trip safety and communication need a separate controlled response. Record who paused service, reason, scope and restart authorization.

## 13. Acceptance tests

1. Owner cannot activate a fleet without verified authority.
2. A vehicle cannot be dispatched based only on upload completion.
3. Driver verification is independent of fleet owner approval.
4. Driver must accept exact vehicle access and terms.
5. City/service remains unavailable until all required launch gates pass.
6. Configured city rows are not automatically presented as live coverage.
7. Driver offer cannot be accepted if vehicle or driver eligibility changed.
8. Passenger must approve the exact booking-bound vehicle.
9. Vehicle substitution requires new approval.
10. Fare cannot change silently after passenger acceptance.
11. Payment success is not confused with driver payout.
12. Support hours and response claims match actual staffing.
13. A failed critical gate blocks activation.
14. Revoked access or expired evidence is rechecked at dispatch.
15. Stop-launch action affects only the intended city/service/fleet scope.
16. Active trips receive safe handling during a pause.
17. Every approval, waiver, pause and restart is auditable.
18. Existing customer and driver workflows remain compatible.

## 14. Current project readiness assessment

Based on the read-only reviews already recorded for the development branch:
- Owner/fleet dashboard and fleet entities are design-stage only.
- Vehicle owner/member/access model is not implemented.
- Vehicle approval, booking-bound vehicle identity and passenger confirmation are not implemented end-to-end.
- Complete database/Auth/Storage backup and successful restore have not been demonstrated.
- No approved isolated restored environment exists.
- Payment checkout/webhook exist, but complete refunds, owner/driver ledger and payout settlement were not verified.
- No integrated roadside provider or staffed safety desk was verified.
- City configuration rows do not prove live operational coverage.
- Routing/geocoding/ETA capability remains incomplete.
- A feature-branch PWA shell repair was committed, but browser runtime and real-device tests remain outstanding.

Therefore this is a readiness standard, not a declaration that TIMOVO is ready to launch.

## 15. Explicit non-actions

**NO-GO for activating a fleet, city, service or public launch solely from this document.**

No legal approval, insurer, payment-provider payout, roadside partner, support staffing, operating city or fleet has been invented or marked live. No SQL, database, RLS, RPC, frontend, storage, payment, notification or deployment changes were made. Production branch and live user records remain untouched.
