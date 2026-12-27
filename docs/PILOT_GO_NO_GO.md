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

## Pilot operating control sheet — complete before inviting passengers

This section converts the launch gates into an auditable operating checklist. Blank fields are blockers; do not invent a person, contact, permit, policy or approval.

### Accountable people and contact routes

| Responsibility | Required record | Current state |
|---|---|---|
| Legally accountable operator | Registered entity name, registration number and registered address | **Unconfirmed** |
| Pilot operations lead | Named person, reachable phone and staffed hours | **Unassigned** |
| Driver onboarding approver | Named reviewer and evidence-review checklist | **Unassigned** |
| Safety/incident lead | Named primary and backup, escalation route and incident log | **Unassigned** |
| Customer support | Published phone/email/in-app route, staffed hours and response target | **Not demonstrated** |
| Privacy contact | Data-controller identity and privacy-request contact | **Unconfirmed** |
| Payment reconciliation owner | Named person and daily reconciliation sign-off | **Unassigned** |

Do not publish a personal phone number without the person's agreement. Use a company-controlled contact route where possible. Do not advertise 24/7 support unless coverage is staffed and tested.

### Before each pilot operating session

- Confirm the exact approved city and service mode in the service-area compliance register.
- Confirm every scheduled driver and vehicle remains approved and all evidence is unexpired.
- Confirm the operations, safety and support leads are on duty and their contact routes work.
- Confirm the app's booking, dispatch, location, cancellation and support paths have passed the current release smoke test.
- Confirm Paystack remains in test mode until the separate live-payment release gate is approved.
- Confirm no parcel or motorcycle-delivery booking can be accepted.
- Record the session start, responsible operator and any temporary restrictions.

If any check fails, do not open bookings for that session.

### Incident and complaint handling

For every safety report, accident, harassment allegation, lost property, payment dispute, privacy complaint or suspected account compromise:

1. Create a support/incident record with a unique reference, timestamp, category, severity and assigned owner.
2. Prioritize immediate personal safety. Direct users to local emergency services where appropriate; TIMOVO support is not a substitute for emergency responders.
3. Pause the affected trip, driver, vehicle, account or booking path where necessary to prevent further exposure. Preserve relevant records; do not erase evidence.
4. Notify the safety lead and the accountable operations lead using the documented escalation route.
5. Record actions, user communications, evidence references, resolution and who authorized closure.
6. Escalate unresolved, serious or legally reportable incidents to the appropriate authority or insurer with qualified advice.
7. Review the cause and document corrective action before restoring the affected service.

Set actual response targets only after support coverage is staffed and tested. Never promise a response time the team cannot meet.

### Daily close and reconciliation

- Reconcile every completed test/pilot trip against its booking, provider transaction reference, amount, status and any refund.
- Record cancellations, failed dispatches, driver no-shows, complaints and safety incidents.
- Confirm no payment difference or unresolved safety case is hidden by manual status edits.
- Review driver/vehicle document expiries and suspend eligibility where evidence is expired or withdrawn.
- Record the day's operating decision: continue, restrict or pause.
- Retain a dated sign-off by the operations lead and payment reconciliation owner.

### Current evidence-based blockers

The 27 December 2026 production snapshot recorded zero service-area approvals, zero approved drivers, zero approved vehicles, zero completed trips, zero payment attempts and no demonstrated live support operation. The operator identity and formal privacy contact also remain unconfirmed in the operational record. These are real launch blockers, not fields to fill with assumed values.

**Release rule:** this control sheet is not complete until every responsibility has an accountable person, a working contact route and evidence of actual coverage. A completed document alone does not grant legal permission to operate.
