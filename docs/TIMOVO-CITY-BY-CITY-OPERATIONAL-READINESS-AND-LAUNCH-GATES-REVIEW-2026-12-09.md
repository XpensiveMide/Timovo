# TIMOVO City-by-City Operational Readiness and Launch-Gate Review

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Read-only operational review and launch-gate plan  
Change boundary: No driver, vehicle, service-city, booking, payment, account, storage, code, schema, secret or deployment was changed.

## 1. Executive decision

**NO-GO for public ride operations at this time.** TIMOVO must not treat the current city directory or active service-city flags as proof of operational coverage.

A fresh aggregate-only read of the production Supabase project found:
- 1 driver record in total.
- 1 approved driver record.
- 0 drivers marked available.
- The only driver record has no operating state and no operating city.
- 0 approved-and-available driver records with an operating area.
- No driver/vehicle records matched any configured service-city pair in the city-level aggregate.

The service-city table contains a national location directory with active and inactive entries. The active flag is configuration only; it does not verify a driver cohort, approved vehicles, support coverage, local demand handling or the ability to fulfil a booking.

This is a database snapshot at the time of this review, not a statement about applications or recruitment activity outside the database.

## 2. What must be true before a city is called operational

A city must pass every applicable gate below for each service type. Passing Ride does not automatically activate Parcel, Bike, Logistics, Executive or Business.

### Gate A — Local operations owner
- A named, accountable city operations lead is appointed.
- The lead has a documented escalation path and authority boundaries.
- The city has defined launch zones, operating hours and service restrictions.
- A realistic daily support and incident response rota exists.
- A backup contact is available when the primary lead is unavailable.

Do not publish a support promise, response time or 24/7 coverage unless it is staffed and rehearsed.

### Gate B — Driver supply
- A sufficient pilot cohort has completed the full application and eligibility process.
- Each driver has passed the required identity and document checks.
- Driver operating state and city are recorded and validated against the exact active service-area row.
- Driver has completed service-specific training and accepted the current conduct and safety standards.
- Driver has demonstrated app operation, offer handling, pickup verification, cancellation and emergency escalation.
- Availability is based on a fresh online session/heartbeat, not a permanent boolean alone.
- There is backup capacity for breaks, connectivity failures and driver cancellations.

The required number of drivers must be determined by a measured pilot demand forecast, operating hours, service zones and realistic driver supply. Do not invent a universal driver-count threshold.

### Gate C — Vehicle and service capability
- The exact vehicle used for each trip is inspected and approved individually.
- Required documents are valid for that vehicle and service class.
- Vehicle make, model, colour and plate are verified and visible to the passenger before pickup.
- The vehicle is bound to the offer and booking; passenger confirms it.
- Substitution requires a new approval and passenger reconfirmation.
- Capacity, parcel/freight restrictions and service-specific legal requirements are documented.
- A registered vehicle alone is not proof of roadworthiness or service eligibility.

### Gate D — Dispatch and connectivity
- One-driver/one-active-trip invariant is enforced server-side.
- Availability and location freshness are enforced, with stale/offline states visible.
- Offer expiry, retry and cancellation paths are tested.
- Booking and offer operations are race-safe and idempotent.
- Driver app foreground/background limitations are disclosed; no false background-delivery promise.
- Operations can see failed, unacknowledged and stuck requests and has a tested recovery process.

### Gate E — Customer support and safety
- A real monitored support channel is operational during declared service hours.
- Incident ownership, acknowledgement, escalation and closure procedures are tested.
- Emergency wording accurately explains what TIMOVO does and does not do.
- Driver and passenger conduct rules are published and accepted.
- Complaints, safety reports, payment disputes and appeals have defined owners and fair review.
- Staff practice a lost-phone, lost-network, accident, harassment, wrong-vehicle and missing-driver scenario.

### Gate F — Payments and finance
- Duplicate payment attempts and cancellation/payment races are fixed and tested.
- Refunds, failed payments, receipts, commissions and driver payouts have reconciled records.
- Customer and driver payment terms are published.
- Test-mode end-to-end evidence exists before any real-money activation.
- Finance reconciliation and dispute handling are assigned to a responsible operator.

### Gate G — Privacy, legal and customer communications
- Privacy notice, terms, consent and retention rules are published and reviewed for Nigeria.
- Data minimisation and access controls are verified.
- Driver document handling and deletion/retention are defined.
- Location sharing, map provider disclosure and phone-number visibility are explained.
- Marketing claims match the actual service zones, hours, vehicle classes and support capability.

### Gate H — Controlled pilot and sign-off
- Full backup and isolated restore rehearsal is completed.
- Pilot uses synthetic data first, then a small, explicitly approved cohort.
- A written test plan covers successful trips and failure scenarios.
- Launch owner, safety owner, technical owner and finance owner sign off.
- A rollback/stop-service procedure is available and rehearsed.
- Expansion is blocked until pilot evidence is reviewed.

## 3. City readiness status from current evidence

The current service-city configuration contains city entries across Nigeria. Some entries are flagged inactive; many are flagged active. This review did not interpret an active flag as live coverage.

| Pilot city | State | Service-city flag | Driver supply evidence |
|---|---|---|---|
| Akure | Ondo | Active | No driver with matching operating city/state found |
| Ado-Ekiti | Ekiti | Active | No driver with matching operating city/state found |
| Osogbo | Osun | Active | No driver with matching operating city/state found |
| Ibadan | Oyo | Active | No driver with matching operating city/state found |
| Lagos | Lagos | Active | No driver with matching operating city/state found |
| Benin City | Edo | Active | No driver with matching operating city/state found |

**Status for all six proposed initial cities: NOT OPERATIONALLY VERIFIED.** This does not mean no interested drivers exist; it means the inspected database does not currently evidence an eligible, available, locally assigned driver cohort.

## 4. Recommended launch order

Do not activate all cities at once. Begin with one compact pilot zone, prove the entire customer-to-driver journey, then expand.

Suggested sequence for planning only:
1. **Akure pilot zone** — use as the first controlled test area only after recruiting and verifying a real local driver cohort and support owner.
2. **Ado-Ekiti** — second, after the first city's pilot evidence and support workload are understood.
3. **Osogbo / Ibadan** — separate city readiness assessments; do not assume one city's drivers or operations cover another.
4. **Benin City / Lagos** — launch independently after local supply, legal, support and service economics are verified.

This is a sequencing proposal, not approval to activate any city. The first city should ultimately be selected based on actual verified driver supply, support capacity, demand and operational readiness—not founder preference alone.

## 5. Required city launch scorecard

Use one scorecard per city and per service category:

| Area | Evidence required | Pass condition |
|---|---|---|
| Local operations | Named owner, hours, escalation contacts | Rehearsed and staffed |
| Driver supply | Approved driver roster and fresh availability | Enough for planned pilot demand |
| Vehicle | Vehicle-specific approval and passenger-visible identity | Every pilot vehicle approved |
| Service legality | Current local requirements reviewed | Written approval/checklist |
| Dispatch | Concurrency, stale GPS, expiry and retry tests | All critical tests pass |
| Customer support | Monitored channel and case workflow | Successful rehearsal |
| Safety | Incident drill and emergency wording | Safety owner signs off |
| Payments | Test-mode charge/refund/reconciliation evidence | Finance signs off |
| Privacy | Notice, consent, retention and access review | Privacy/legal sign-off |
| Recovery | Verified backups and rollback plan | Restore rehearsal passes |
| Pilot | Small cohort, monitoring and stop criteria | Pilot review accepted |

Do not use a single overall percentage to hide a failed critical safety, payment, legal or backup gate. Critical gates are pass/fail.

## 6. Immediate work that can proceed at zero cost

While the founder is phone-only and full backup tooling is not available:
1. Keep recruitment informational; do not promise earnings, guaranteed trips or a launch date.
2. Prepare a city operations checklist and driver application/orientation materials.
3. Identify a prospective local operations lead and support contact for the first pilot zone.
4. Collect expressions of interest without collecting sensitive identity documents in WhatsApp or public forms.
5. Keep all service-city flags and driver availability unchanged until the owner explicitly authorises a reviewed change after backup/restore.
6. Continue read-only audits and feature-branch documentation.
7. When a computer becomes available, complete the full database/Auth/Storage backup and isolated restore before any live schema repair.

## 7. Stop conditions

Pause new bookings or suspend a pilot zone if:
- No eligible driver is actually available.
- A driver/vehicle identity cannot be confirmed.
- Location is stale or the driver cannot be contacted.
- Support is not staffed during the advertised hours.
- A serious incident cannot be escalated.
- Payment status is uncertain or refunds cannot be handled.
- Duplicate assignments or duplicate charges are detected.
- Privacy, legal or insurance requirements are unclear.
- The system cannot reliably distinguish request received from driver confirmed.

A stop condition is a safety mechanism, not a failure of the business.

## 8. Limitations and change record

This review used aggregate counts only and did not inspect driver names, phone numbers, identity documents, booking content or precise location. It did not test driver applications, recruit drivers, change service-city flags, toggle availability, create bookings, charge payments, deploy code or change production configuration.

The counts are a point-in-time read. Recheck before any operational decision. The review cannot certify local legal compliance, insurance coverage, driver competence or staffed support; those require real-world evidence and qualified local review.

## Related documents
- `TIMOVO-DRIVER-RECRUITMENT-VERIFICATION-AND-TRAINING-ACADEMY-2026-12-08.md`
- `TIMOVO-DISPATCH-SERVICE-AREA-AND-LIVE-LOCATION-REVIEW-2026-12-09.md`
- `TIMOVO-DRIVER-DISPATCH-AND-BOOKING-RELIABILITY-REVIEW-2026-12-09.md`
- `TIMOVO-SAFETY-EMERGENCY-AND-INCIDENT-RESPONSE-REVIEW-2026-12-09.md`
- `TIMOVO-PAYMENT-CANCELLATION-AND-REFUND-SAFETY-REVIEW-2026-12-09.md`
- `TIMOVO-PRIVACY-NOTICE-CONSENT-AND-USER-CONTROL-GAP-REVIEW-2026-12-09.md`
