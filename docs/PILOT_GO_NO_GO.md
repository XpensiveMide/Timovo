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
