# TIMOVO — Driver Onboarding & Controlled Pilot Runbook

**Status:** Pre-pilot preparation only. This runbook does not authorize live dispatch, payment activation, public bookings, or a production deployment.

## 1. Driver application intake

For every applicant, operations must confirm:

- The applicant controls the TIMOVO account being used and the account role is `driver`.
- Legal name and contact details are complete and consistent across submitted records.
- Identity evidence has been reviewed by an authorized reviewer; record the decision and review timestamp, not document images in ordinary support notes.
- A current, valid driver/rider licence is reviewed for the correct class and expiry date.
- The applicant's operating city/state is selected and matches the market they are applying for.
- The applicant understands that submitting an application does not grant approval or permit access to dispatch.

Never approve an applicant solely because a profile is complete, an account is old, or a document was uploaded.

## 2. Vehicle access and eligibility

Record exactly one supported arrangement:

- **Own:** applicant is the registered/authorized vehicle user.
- **Partner:** record owner name and contact, and verify explicit permission to use the vehicle.
- **Rented/leased:** record the provider and verify a valid agreement or authorization.
- **No vehicle:** application may be received, but the driver must remain ineligible for online dispatch until a vehicle arrangement and approved vehicle are completed.

For each proposed vehicle, verify registration/ownership authority, make, model, type, colour, plate number, roadworthiness and required insurance. Confirm the documents are current and correspond to the exact vehicle record. A different vehicle must not inherit another vehicle's approval.

## 3. Separate service-mode checks

Do not treat approval for one service as approval for another.

### Car rides
- Confirm the city-specific operator/platform, driver, vehicle and insurance requirements in writing.
- Verify passenger and third-party liability cover.
- Verify driver training, conduct expectations, incident reporting and emergency escalation.
- Verify the city/service-area compliance record is independently approved by an authorized MFA-protected reviewer.

### Motorcycle parcels
- Obtain written CLRD classification of TIMOVO's actual marketplace/contracting model and licence category; do not launch third-party parcel delivery until the required CLRD operator licence and geographic scope are confirmed and obtained. The published Special SME category is own-customer delivery only and excludes third-party courier services for a fee.
- Confirm state/FCT rider registration, rider permit, motorcycle documents and permitted operating hours.
- Verify motorcycle-specific third-party and goods-in-transit/liability cover.
- Train riders on prohibited/restricted items, parcel inspection, recipient privacy, PIN handover, failed-PIN lockout and proof-of-delivery.
- Do not accept parcels or dispatch riders until every legal, insurance, rider, safety and service-area gate is approved.

A driver approved for car rides must not be assumed eligible for motorcycle parcel work, or vice versa.

## 4. Final eligibility check before enabling online status

The operations reviewer must confirm all applicable items in the live system:

1. Driver account is approved and not suspended.
2. Identity and current licence are approved.
3. Vehicle arrangement is valid and supported by required owner/provider evidence.
4. Exact assigned vehicle is approved and its documents are current.
5. Service area is active and has a separate, current compliance approval.
6. Requested service mode is approved for that city.
7. Insurance, local permits and safety evidence are current.
8. Driver has completed training and understands passenger/recipient conduct, cancellations, incidents and support escalation.

The platform's automated eligibility checks are an additional safeguard, not a substitute for document review or regulatory approval. If any item is missing, expired, uncertain or inconsistent, keep the driver offline.

## 5. Controlled pilot prerequisites

A city may enter a closed pilot only after all of the following are evidenced:

- CAC incorporation certificate issued for TIMOVO MOBILITY LIMITED, with the final registered business objects checked to confirm they cover the intended passenger-transport, technology-platform and courier/logistics activities. A name reservation or payment receipt alone is not proof of incorporation.
- Written legal/regulatory confirmation for the platform and selected service mode.
- Appropriate operator, driver/rider and vehicle permits, including any required state vehicle-inspection certificate for each vehicle.
- Any required business-premises permit for TIMOVO's actual occupied/operating premises in the pilot market; confirm treatment of home/shared/virtual addresses with the authority rather than assuming an exemption.
- Valid insurance and liability cover explicitly covering TIMOVO's actual operating model, service mode, vehicles/riders and relevant passenger/third-party or parcel risks.
- At least the minimum operationally viable number of independently approved drivers for the planned pilot hours.
- A named operations lead and staffed customer-support/escalation coverage.
- Emergency response instructions, incident log and escalation contacts.
- FairFare cost inputs independently verified; no invented fuel prices or fare claims.
- Payment provider business activation, webhook verification, sandbox reconciliation and payout finalization security sign-off.
- Route provider privacy/licensing/billing approvals before any provider is enabled.
- Successful end-to-end tests for booking, driver acceptance, arrival, trip start, completion, cancellation, refund visibility, complaints and account recovery.
- A rollback/stop procedure and an explicit decision log authorizing the pilot.

## 6. Pilot execution and stop conditions

Start with a small, invited cohort and a tightly bounded service area. Use test accounts and sandbox payments wherever possible. Do not use real customer trips to discover basic workflow defects.

Immediately pause new offers in the affected city/service mode if any of these occurs:

- Permit, insurance or driver/vehicle approval expires or is challenged.
- A driver is dispatched outside an approved service area or in an unapproved service mode.
- Location, identity, vehicle or recipient information is exposed to an unauthorized person.
- Payment, refund or payout reconciliation is uncertain.
- A serious safety incident occurs or emergency escalation cannot be reached.
- Support coverage is unavailable or a critical booking/dispatch defect appears.

Preserve the incident record, protect affected people, follow emergency instructions and investigate before resuming. Do not automatically impose driver penalties or make unsupported safety guarantees.



## 7. First-wave market evidence matrix

Maintain separate evidence for each service mode in each market. A checked item means an authorised reviewer has inspected current documentary evidence and recorded its source, date, validity period and decision in the compliance register; it does not mean the item is approved merely because a document exists.

| First-wave market | Car rides | Motorcycle parcels |
|---|---|---|
| Ekiti — Ado-Ekiti | [ ] Operator/platform requirements confirmed in writing. [ ] Driver and vehicle permits verified. [ ] Passenger/third-party insurance verified. [ ] Service-area compliance approved. | [ ] Late registration route confirmed after the 18 July 2026 deadline. [ ] Each rider's current Ekiti biometric registration and permit independently verified. [ ] TIMOVO's third-party marketplace model classified in writing by CLRD. [ ] Required CLRD operator licence and geographic scope obtained; Special SME own-customer-only category not assumed to cover TIMOVO. [ ] Motorcycle and goods-in-transit cover verified. [ ] Service-area compliance approved. |
| Ondo — Akure | [ ] Operator/platform requirements confirmed in writing. [ ] Driver and vehicle permits verified. [ ] Passenger/third-party insurance verified. [ ] Service-area compliance approved. | [ ] Current motorcycle operating-hours directive confirmed in writing. [ ] Rider and motorcycle permits verified. [ ] TIMOVO's third-party marketplace model classified in writing by CLRD. [ ] Required CLRD operator licence and geographic scope obtained; Special SME own-customer-only category not assumed to cover TIMOVO. [ ] Motorcycle and goods-in-transit cover verified. [ ] Service-area compliance approved. |
| Lagos — bounded pilot area only | [ ] Operator-level e-hailing requirements confirmed in writing. [ ] Driver and commercial vehicle requirements verified. [ ] Passenger/third-party insurance verified. [ ] Exact bounded service-area compliance approved. | [ ] Courier/logistics operator and territory requirements confirmed. [ ] Applicable state/local rider and motorcycle permits verified. [ ] TIMOVO's third-party marketplace model classified in writing by CLRD. [ ] Required CLRD operator licence and geographic scope obtained; Special SME own-customer-only category not assumed to cover TIMOVO. [ ] Goods-in-transit cover verified. [ ] Exact bounded service-area compliance approved. |
| Abuja FCT — bounded pilot area only | [ ] FCTA e-hailing/passenger operator category confirmed and obtained. [ ] Driver and vehicle requirements verified. [ ] Passenger/third-party insurance verified. [ ] Exact bounded service-area compliance approved. | [ ] FCTA Goods & Services Courier/Logistics requirements confirmed and obtained. [ ] NIPOST CLRD scope and any dual-licence requirement confirmed in writing. [ ] Rider, motorcycle and operating-area conditions verified. [ ] Goods-in-transit cover verified. [ ] Exact bounded service-area compliance approved. |

**Common hard gates for every market and mode:** CAC certificate issued and registered objects checked; service-specific insurance policy wording accepted; approved support and emergency coverage; verified cost inputs; safe booking/dispatch/incident tests; payment and payout controls independently signed off; written pilot authorization. No cross-market or cross-mode approval is implied.

A missing, ambiguous, expired or disputed item remains unchecked and blocks that market/mode. The matrix is a tracking aid, not a legal opinion or regulatory approval.

## Ekiti regulatory reference

Use `docs/EKITI_REGULATORY_GATES.md` for the current Ekiti rider-registration deadline, vehicle-inspection certificate, courier licensing and passenger-platform questions. The 18 July 2026 rider-registration deadline has passed; do not assume late registration is available.

## 8. Evidence log — complete for each driver and market

Record only the minimum operational evidence:

- Internal driver ID and review owner.
- Market, service area and service mode.
- Document type, masked reference where appropriate, expiry date and review result.
- Vehicle ID and arrangement type; owner/provider authorization result.
- Insurance/permit type, issuer, validity dates and verification source.
- Training completion date and reviewer.
- Online eligibility decision, timestamp and reason.
- Any suspension, expiry, incident or re-review event.

Keep identity-document images and sensitive evidence in approved private storage with least-privilege access and retention rules. Never paste identity numbers, licence numbers, document images, access tokens or payment secrets into GitHub issues, public logs or ordinary chat.

## 9. Current TIMOVO status

- Automated driver eligibility and vehicle-arrangement safeguards exist.
- Admin driver-supply visibility distinguishes applicants, approved drivers, dispatch-ready drivers and online drivers.
- Expired documents and ineligible online drivers are subject to automated offline safeguards.
- Service-area compliance has a separate MFA-admin verification gate.
- No real driver document review, live-phone operational test, city permit approval or pilot authorization is evidenced by this code runbook.
- Payout finalization remains a separate security blocker; do not activate live payouts or payments until it is resolved and independently tested.
- Public launch remains **NO-GO** until the market-specific evidence and pilot prerequisites above are complete.
