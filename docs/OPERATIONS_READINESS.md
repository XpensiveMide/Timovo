# TIMOVO operational readiness snapshot — 27 December 2026

Read-only review of the hosted TIMOVO project and its connected launch-readiness evidence. No production records, secrets, service-area approvals, migrations or deployments were changed during this review.

## Live project snapshot

| Area | Current production evidence |
|---|---:|
| Active service-city directory entries | 31 across 25 states |
| Service-area compliance approvals | 0 |
| Registered drivers | 1 |
| Approved drivers | 0 |
| Registered vehicles | 1 |
| Approved vehicles | 0 |
| Driver verification documents | 0 |
| Vehicle verification documents | 0 |
| Bookings | 1, cancelled |
| Driver offers | 0 |
| Driver location rows | 0 |
| Trip updates / completed trips | 0 / 0 |
| Payment attempts / refund requests | 0 / 0 |
| Payout recipients / transfers / ledger rows | 0 / 0 / 0 |
| Express parcel bookings / parcel evidence / claims | 0 / 0 / 0 |
| Support cases / privacy requests | 0 / 0 |
| Confirmed accounts / profiles | 2 / 2 |

An active city-directory flag is not an operating approval. The live service-area compliance register has no rows, so no city/service mode is approved for dispatch. A draft code change now checks those approvals before accepting a booking, but that change is not deployed to production.

## Operational decision

**Not ready for public launch.** There are no approved drivers or vehicles, no submitted verification documents, no service-area approvals, no completed trips, no payment or payout history, and no demonstrated live support operation.

The current production data must not be described as a successful pilot. No one should mark the existing driver or vehicle approved without reviewing the real evidence.

## Recommended launch sequence

1. **Passenger rides first, one state at a time.** Ado-Ekiti is the first controlled pilot in the current market checklist; Akure is second, after separate Ondo approvals.
2. Obtain written confirmation of the platform/operator permit and commercial vehicle requirements from the relevant state transport authorities. Ekiti approvals do not transfer to Ondo.
3. Complete all eight service-area checks for the exact city and service mode: legal authority, local permits, insurance/liability, driver verification, vehicle roadworthiness, safety plan, emergency response and customer support.
4. Recruit and verify a small real driver pool. Require identity, valid licence, vehicle ownership/authority, registration, insurance, inspection and current roadworthiness evidence.
5. Test the full journey with test accounts: customer request, eligible driver offer, passenger acceptance, pickup verification, trip start, completion, cancellation, support escalation and payment/refund.
6. Activate one city only after the service-area register, driver supply, support coverage and test evidence are signed off. Expand only after the first city is stable.

## Courier / motorcycle parcel decision

CLRD replied in writing on 23 December 2026. For the proposed four-market scope (Ekiti, Ondo, Lagos and the FCT), CLRD says TIMOVO requires a National courier licence. Its response lists ₦10 million minimum share capital, facilities in at least six states across the six geopolitical zones, goods-in-transit insurance and applicable bond requirements, plus a ₦3 million National licence fee and ₦20,000 application fee.

CLRD says software development and preliminary recruitment may continue before approval, but paid delivery operations and accepting parcels for delivery may not begin. Passenger ride-hailing is regulated separately by state/FCT transport authorities.

**Recommendation:** keep paid third-party parcel delivery disabled. Given the current no-budget position, do not start the paid National licence application. Obtain written clarification on whether an Ekiti-only parcel pilot could qualify for a State licence before revisiting the plan. The CLRD email is guidance, not a licence.

## Legal documents and consent

- `terms.html` still states that the operator's full legal name, registered address and formal contact details must be confirmed before commercial launch.
- `privacy.html` still identifies itself as an initial draft and says the data-controller identity and formal privacy contact are not confirmed.
- The Privacy Notice is version `timovo-privacy-2026-12-23`, while the two existing account-consent records still reference `timovo-privacy-2026-12-14`. A tested draft fix is in PR #130: it aligns signup, the database consent RPC and an existing-account re-consent gate. No consent rows have been changed.
- Obtain legal review of the Terms, Privacy Notice, data-retention schedule, location-sharing disclosures, provider agreements and complaints process before public launch.

## Safety, support and incident operations

The support-case and privacy-request tables exist, but there are currently no live support cases or privacy requests. The Terms currently direct users to in-app support; a real staffed contact route, escalation owner, incident response process and tested response coverage must be established before paid trips begin. Do not promise 24/7 emergency response unless it is actually staffed and tested.

## Payments and payouts

The production project currently has no payment attempts, refund requests, payout recipients, transfers or payout-ledger rows. Payment/refund and payout protections have passed isolated code/SQL regression checks in draft review branches, but no real Paystack transaction or payout has been performed. Keep live payments and payouts locked until test-mode end-to-end checks, reconciliation and an explicit release review are complete.

## Security and recovery

- Supabase health checks reported no health issues or critical security findings in this review.
- All 29 administrator SECURITY DEFINER RPCs exposed to authenticated users were checked for active-session, administrator-membership and MFA guards.
- The public trip-share RPC is intentionally token-based; it hashes the token, checks expiry/revocation and limits returned data to an active trip.
- Leaked-password protection is currently disabled. Enable it if the project's plan supports it; do not purchase an upgrade without a budget decision.
- The encrypted backup runbook still records backup export/restore as an unresolved operational task. A successful restore drill has not been verified. Do not claim disaster recovery is proven until a backup is restored into an isolated environment and checked.
- Performance advisor warnings include unindexed foreign keys and RLS init-plan opportunities. These are optimization tasks for the next scale stage, not reasons to enable public dispatch now.

## Change-control rule

All current launch-readiness changes remain in review branches/draft PRs. Do not merge, apply production migrations, deploy Edge Functions, change live Paystack mode, approve drivers/vehicles, or mark a city ready without a separate release review and explicit authorization.


# TIMOVO controlled pilot — go/no-go plan

**Current decision: NO-GO for public launch.** This plan defines the smallest safe first release. Passing code tests alone does not authorize live operations.

## Recommended pilot shape

- **First city:** Ado-Ekiti, Ekiti State.
- **Second city:** Akure, Ondo State, only after separate Ondo approvals and a successful first-city pilot.
- **First service:** passenger car rides only.
- **Deferred service:** paid third-party motorcycle parcel delivery. Do not accept parcels until CLRD licensing and all local permits are confirmed.
- **Pilot access:** invitation-only; no nationwide advertising, open public launch or expansion to other cities during the first pilot.
- **Pilot size:** start with a small, manually verified driver pool and invited riders. A practical first cohort is approximately 5 approved drivers and 10–20 invited riders; adjust only if the service can support it safely.

## Hard go/no-go gates

| Gate | Required evidence before GO | Current status |
|---|---|---|
| Legal operator | Confirmed legal entity, registered address, official support/privacy contact, reviewed Terms and Privacy Notice | **Blocked** |
| State operating authority | Written Ekiti determination/permit for the ride-hailing platform and commercial vehicles | **Blocked** |
| Service-area approval | All eight compliance checks approved for Ado-Ekiti car_ride | **Blocked — zero live approvals** |
| Driver and vehicle supply | Every pilot driver and vehicle approved with current identity, licence, ownership/authority, registration, insurance and roadworthiness evidence | **Blocked — zero approved** |
| Booking and trip lifecycle | Repeated end-to-end request → driver offer → acceptance → pickup verification → trip start → completion/cancellation tests | **Not proven in production** |
| Payments and payouts | Paystack test-mode charge, webhook, refund, reconciliation and payout tests; live mode remains separately locked until release approval | **Blocked — no live transaction history** |
| Safety and support | Named on-duty support owner, incident escalation, emergency response, complaints handling and tested contact route | **Blocked** |
| Recovery and monitoring | Verified backup restore drill, alert ownership, incident log and rollback plan | **Blocked — restore not verified** |
| Manual device acceptance | iPhone Safari smoke test and a second-device test for signup/login, booking, trip updates and notifications | **Pending** |

A single failed hard gate means **NO-GO**. Do not bypass a failed gate by manually changing a driver, vehicle, city or payment status.

## Closed-pilot test sequence

1. Complete the legal and state-permit checks for Ado-Ekiti.
2. Approve a small real driver/vehicle cohort only after reviewing every required document and expiry date.
3. Run internal test accounts through booking, driver offer, passenger acceptance, pickup verification, trip start, completion, cancellation and support escalation.
4. Complete Paystack test-mode payment, webhook, refund and reconciliation tests. Do not use live keys for test runs.
5. Run an invitation-only pilot during staffed operating hours, with a named person monitoring dispatch, support and safety incidents.
6. Review results daily. Pause new requests immediately if driver verification, vehicle eligibility, payments, location tracking or support fails.
7. Expand to Akure only after the Ado-Ekiti review is signed off and Ondo requirements are independently met.

## Proposed pilot success thresholds

These are internal operating targets, not legal standards:

- 100% of active pilot drivers and vehicles have current approved evidence.
- 100% of completed paid trips reconcile to the correct amount and provider reference.
- At least 95% of accepted trips complete or have a documented, correctly handled cancellation.
- Zero unresolved safety incidents, lost-parcel claims or unexplained payment differences.
- Every complaint has an owner, a recorded status and a documented resolution.
- Drivers can see the agreed fare and their earnings before accepting; no hidden deductions.
- Passenger and driver feedback is reviewed before the next city is opened.

## Stop conditions

Immediately pause new bookings if any driver or vehicle loses approval, a safety incident cannot be escalated, location or trip status becomes unreliable, payments cannot be reconciled, or support is unavailable during advertised operating hours.

Do not launch parcel delivery, passenger motorcycle rides, vans/trucks, or multiple states as shortcuts around missing approvals. Add each service mode only after its own legal, safety, insurance, driver, vehicle and service-area gates are complete.

## Current production evidence

As of 27 December 2026, production has one cancelled booking, zero completed trips, zero approved drivers/vehicles, zero service-area approvals, zero payment attempts and zero payout recipients/transfers. This is not a pilot. The PRs implementing additional booking, payout and consent controls remain drafts and are not deployed.
