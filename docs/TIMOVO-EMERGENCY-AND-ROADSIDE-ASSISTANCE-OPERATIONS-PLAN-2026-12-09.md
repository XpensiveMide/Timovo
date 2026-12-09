# TIMOVO Emergency and Roadside Assistance Operations Plan

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Proposed operating plan; not staffed, contracted, published or active  
Scope: Nigeria-first controlled pilot; each city and service requires separate approval  
Change boundary: Documentation only. No code, database, user, driver, booking, payment, support case, partner account, service-city setting or production deployment was changed.

## 1. Purpose and non-negotiable truth

This plan defines how TIMOVO should respond when a passenger or driver experiences a road emergency, crash, vehicle breakdown, medical distress, threat, unsafe pickup or other urgent incident.

TIMOVO must distinguish three different services:

1. **Public emergency services:** the appropriate emergency responders and medical services in the incident location. A person in immediate danger should contact them directly.
2. **TIMOVO safety coordination:** a trained, staffed TIMOVO person who can receive a report, preserve relevant trip details, communicate with the affected person and make authorized escalations.
3. **Roadside assistance:** a verified external provider that may offer towing, tyre help, battery assistance, fuel delivery or vehicle recovery under a defined service agreement.

These are not interchangeable. A support ticket is not an emergency call. A map location is not a dispatched responder. A roadside contractor is not an ambulance or police service.

**Current capability:** the reviewed app's SOS control opens the phone's local emergency dialler (112). It does not call a TIMOVO control room, transmit a verified incident alert to responders, dispatch an ambulance, contact police or arrange a tow. No staffed 24/7 response rota or contracted roadside network has been verified.

Do not advertise emergency dispatch, live safety monitoring, guaranteed rescue, ambulance access, police response or roadside assistance until the relevant people, contracts, technology and tests actually exist.

## 2. Operating principles

- Human life and immediate safety take priority over trip completion, fares, ratings and vehicle recovery.
- Direct people in immediate danger to local emergency services first; never make them wait for an in-app form.
- Do not ask a person to confront, chase, restrain or investigate another person.
- Do not promise that TIMOVO can locate a phone or person when location sharing may be unavailable, stale or disabled.
- Do not assume that a driver or passenger is safe because a trip status says “ongoing” or “completed.”
- Use calm, neutral and trauma-aware communication.
- Collect the minimum necessary information and restrict access.
- Record actions and handovers; do not silently overwrite an incident history.
- Do not charge a person merely to report an emergency.
- Never make an insurance, compensation, medical, police or legal outcome promise that TIMOVO cannot authorize.

## 3. Incident categories

The reporting and operations workflow should support:

1. Road collision — no known injury.
2. Road collision — injury or possible serious injury.
3. Medical distress during a trip.
4. Fire, smoke or suspected vehicle hazard.
5. Vehicle breakdown or immobilization.
6. Tyre damage, battery failure or fuel shortage.
7. Threat, assault, harassment or attempted robbery.
8. Unsafe pickup, wrong driver or wrong vehicle.
9. Driver or passenger cannot be reached / unexpected route concern.
10. Flooding, road closure, severe weather or unsafe road conditions.
11. Passenger or driver stranded in an unsafe location.
12. Lost property after an incident.
13. Other urgent safety concern.

The first question should be whether anyone is in immediate danger or needs urgent medical help. If yes, display emergency-service guidance before asking for routine case details.

## 4. Immediate user guidance

### 4.1 Universal emergency message

The app should communicate, in plain language:

> **If anyone is in immediate danger or seriously injured, contact local emergency services now. Do not wait for TIMOVO support. Move to a safer place only if you can do so without increasing danger. TIMOVO's in-app report does not dispatch emergency responders.**

The emergency number shown must be validated for the user's current country/area and reviewed periodically. The existing Nigeria dialler control opens 112; this must not be described as a confirmed connection or guaranteed response. If the call cannot connect, users should use another locally recognized emergency route where available.

### 4.2 Collision or injury

- Contact emergency services for injury, suspected serious injury, fire, immediate danger or blocked hazardous roadway.
- If safe, move away from traffic and secondary collision risk.
- Do not move a seriously injured person unless remaining there presents an immediate greater danger.
- Do not attempt medical procedures beyond one's training; follow emergency-dispatch instructions.
- Do not argue about fault or negotiate payment at the scene.
- Share the incident location with emergency services directly; do not assume TIMOVO has transmitted it.
- Once safe, report the booking reference and a brief factual account to TIMOVO.

### 4.3 Threat, violence or robbery

- Prioritize getting away from the threat if safe.
- Do not confront or pursue the other person or attempt to recover property.
- Contact emergency services when safe.
- If the device is unsafe to use, stop communicating and seek a safe place/person.
- TIMOVO must not send an untrained staff member to confront an alleged offender.

### 4.4 Fire, smoke or vehicle hazard

- Stop using the vehicle and move away from the hazard if safe.
- Contact emergency services for fire, smoke, injury or immediate danger.
- Do not ask a passenger or driver to inspect a dangerous vehicle or handle hazardous components.
- Do not resume the trip until the vehicle has been assessed by an appropriately qualified person.

### 4.5 Breakdown without immediate danger

- Move to a safe place away from moving traffic if possible.
- Use hazard warning devices only where safe and lawful.
- Do not stand in a live traffic lane or attempt risky roadside repairs.
- Contact TIMOVO through the verified support channel once safe.
- Roadside assistance may only be offered if a verified provider covers that location and service.

These are general safety prompts, not a substitute for local emergency instructions, professional medical care or qualified vehicle repair.

## 5. TIMOVO incident response workflow

### Stage A — Receive and identify risk

The future app should provide a prominent “Safety / Emergency” route distinct from ordinary help. It should:
- Explain that the button does not itself call emergency services unless it explicitly launches the phone dialler.
- Ask whether there is immediate danger or injury.
- Offer the local emergency-call action.
- Offer an optional TIMOVO incident report after the emergency guidance.
- Show whether a human safety operator is actually on duty.

Do not label a button “Get emergency help” if it only opens a generic support form.

### Stage B — Create a durable incident record

When a user submits a TIMOVO report:
- Generate a unique reference on the server.
- Store the booking reference if applicable, reporter, incident category, timestamp and minimum description.
- Store any shared incident location only with clear disclosure and access/retention controls.
- Return a receipt and status reference.
- Ensure notification delivery failure does not erase or roll back the report.

The existing review found that report creation and notification insertion can share a transaction, so a notification failure may prevent report creation. The target design must use a durable outbox/retry mechanism so the case is saved even when an alert cannot be delivered.

### Stage C — Triage and ownership

A trained reviewer should classify:
- Immediate threat to life / urgent injury.
- Serious safety allegation or credible threat.
- Breakdown / stranded user.
- Non-urgent service issue.

Every open incident must have a named role owner and a backup during staffed hours. If no human operator is on duty, the app must say so and direct immediate emergencies to public emergency services.

### Stage D — Escalate and coordinate

The safety lead may, within approved authority:
- Contact the affected user through their chosen safe channel.
- Preserve relevant trip, driver assignment and report records.
- Notify the designated internal operations lead.
- Provide verified public emergency-service or roadside-provider contact details.
- Contact a contracted provider only when the service agreement and incident conditions allow it.
- Record who was contacted, when, why and the result.

TIMOVO staff must not impersonate police, emergency dispatchers, medical professionals or insurers.

### Stage E — Follow up and close

- Confirm whether the affected person is safe to communicate.
- Record any referral or handover without claiming the external service accepted or completed it unless confirmed.
- Provide a case status and next step.
- Keep the reporter's identity and sensitive details restricted.
- Record the outcome and closure reason.
- Offer an appeal or correction route where a platform decision affects an account.

## 6. Roadside assistance service model

### 6.1 Services that may be considered

Only after provider verification and a written service agreement:
- Towing and vehicle recovery.
- Tyre replacement or repair.
- Battery jump-start or replacement.
- Fuel delivery.
- Mechanical inspection at a safe location.
- Safe transport onward for stranded passengers, where a verified provider is available.

Do not describe roadside contractors as emergency medical responders. Do not include ambulance or security dispatch in the offer unless independently verified, legally appropriate and operationally contracted.

### 6.2 Provider due diligence

Before listing a provider:
- Verify business identity and accountable contact.
- Verify service area and actual operating hours.
- Verify qualifications, equipment and staff capability for each advertised service.
- Confirm pricing, call-out charges, waiting charges, cancellation and payment method in writing.
- Confirm insurance and liability allocation with legal review.
- Check worker safety procedures and complaint history where lawfully available.
- Agree response and escalation expectations based on evidence, not marketing claims.
- Define customer consent before sharing trip or contact details.
- Test a controlled call-out before showing the provider to users.
- Establish suspension and removal rules for safety complaints or failed service.

A provider's presence in a directory does not mean it is available, nearby or guaranteed to respond.

### 6.3 Customer price transparency

Before a user accepts a paid roadside service, show:
- Provider identity.
- Exact service requested.
- Call-out fee and estimated charges, if known.
- Which charges may change and why.
- Cancellation terms.
- Who receives payment.
- Whether TIMOVO receives a disclosed commission, if applicable.

Do not invent a quote. If the provider has not confirmed a price, label it “quote pending” and obtain explicit acceptance before charging.

### 6.4 Coverage and dispatch

Coverage must be provider-specific and city-specific. A provider serving Akure does not imply coverage in Ado-Ekiti, Lagos, Ibadan, Osogbo or Benin City. Do not use an active `service_cities` flag as proof of roadside availability.

For each service area, maintain:
- Verified provider and service list.
- Verified coverage boundary.
- Operating hours and last confirmation date.
- Dispatch contact and backup.
- Actual quote/acceptance process.
- Cancellation and complaint route.
- Evidence of test call-out and operational review.

If no verified provider is available, say so and show the user the safe next step; do not simulate a dispatch.

## 7. Driver and passenger distress protocols

### 7.1 Passenger

- The passenger may refuse a vehicle that does not match the booking.
- The passenger must not be pressured to enter or continue in an unsafe vehicle.
- If the driver behaves threateningly, the passenger should prioritize safety and contact emergency services when safe.
- TIMOVO must not disclose the passenger's home address or live location to the driver outside the minimum legitimate trip function.
- A passenger may request a safe communication method or no further direct contact from the other party.

### 7.2 Driver

- Drivers may stop a trip when continuing would be unsafe.
- Drivers should not be penalized automatically for a genuine safety stop or emergency report.
- Drivers must not be pressured to continue into a dangerous area or operate an unsafe vehicle.
- A driver may report passenger threats, assault, non-payment or unsafe conduct through the same protected incident path.
- Driver location should not be treated as continuously available if GPS permission, connectivity, browser background execution or device power is unavailable.

### 7.3 Mutual protection

Safety rules apply to both parties. Reports must be assessed on evidence and risk, not gender, popularity, rating, account age or who submitted first. Temporary protective restrictions should be proportionate, documented and reviewed. Provide an appeal path where appropriate.

## 8. Location, check-ins and trip monitoring limits

The current app uses browser geolocation and map display, but a web page may lose location updates when a phone is locked, backgrounded, disconnected, low on battery or permission is revoked. A last-known coordinate may be stale.

Before introducing any safety check-in:
- Explain exactly when location is collected, shared and stopped.
- Display the timestamp and freshness of any last location.
- Show a clear “location unavailable / last updated” state.
- Do not describe stale location as live.
- Never promise continuous tracking or guaranteed recovery.
- Limit access to authorized trip participants and safety staff with a valid incident reason.
- Avoid exposing a user's exact home or destination to unnecessary staff or providers.
- Record access to sensitive location data.
- Define retention and deletion rules with privacy/legal review.

A missed check-in can prompt a user-visible “Are you okay?” request or a staff review during staffed hours. It must not automatically be described as proof of an emergency or as a substitute for emergency dispatch.

## 9. Staffing, authority and operating hours

Required roles before a pilot:
- Safety operations lead.
- On-duty incident reviewer.
- Backup reviewer / handover owner.
- Driver operations contact.
- Roadside provider coordinator, if that service is offered.
- Privacy owner for sensitive records and data requests.

A small team may combine roles only where access and decision conflicts are controlled. The person who is on duty must be identifiable internally, with a tested escalation route.

Before publishing hours:
- Assign real people to each shift.
- Confirm availability and backup.
- Test alert delivery and acknowledgement.
- Define out-of-hours wording.
- Publish only the hours that can be reliably staffed.

No 24/7 promise until there is a real 24/7 rota, backup coverage, monitored alert delivery and tested incident handover.

## 10. Incident record, privacy and evidence

The target incident record should contain:
- Unique incident ID and linked booking ID where applicable.
- Incident category and priority.
- Reporter and affected-party references.
- Event timestamps and status history.
- Assigned owner and handover history.
- Necessary contact and escalation attempts.
- Evidence references, not public file URLs.
- Decision, rationale and closure code.
- Appeal reference, if any.

Security requirements:
- Private-by-default database and evidence storage.
- Server-side authorization for every read/write.
- Least-privilege roles and access logging.
- Append-only event history for material actions.
- File type, file size and content validation on the server.
- Short-lived, purpose-limited access to evidence.
- No incident details in public profiles or ordinary push notifications.
- No personal-document collection through staff personal messaging accounts.
- Documented retention schedule, legal hold and deletion process.
- Tested database and evidence backup/restore.

Do not collect medical records, identity documents, private conversations or photographs unless necessary, lawful, disclosed and protected. Never circulate incident evidence in informal group chats.

## 11. Coordination with external services

For each pilot location, operations should verify:
- Relevant public emergency-service contact routes.
- Local hospital/medical facility information only for referral information, not as a claim of partnership.
- Roadside provider contact and coverage, if contracted.
- Police or other authority contact procedure for lawful reporting.
- Insurance contact and claim requirements where relevant.

TIMOVO should not send sensitive user information to an external party without an appropriate lawful basis, user consent where required, and a documented need. Record what was shared, with whom, by whom and why.

External organizations remain responsible for their own response. TIMOVO must not promise their arrival time or outcome.

## 12. Training and rehearsals

Before pilot operations, staff and participating drivers should rehearse synthetic scenarios:
- Collision with injury.
- Breakdown in a safe and unsafe location.
- Wrong vehicle at pickup.
- Passenger reports a threat.
- Driver reports a threat.
- Phone loses connectivity during a trip.
- SOS dialler fails to connect.
- Report saved but notification fails.
- Roadside provider does not answer.
- Two reports describe the same incident.
- Reporter requests privacy or safe contact.
- Staff member has a conflict of interest.

Record what worked, gaps, owner and corrective action. Do not use real passenger/driver personal data for drills.

## 13. Technical implementation requirements

Do not implement an SOS button that merely looks operational. A future implementation should include:

1. Separate emergency dialler action and TIMOVO incident-report action.
2. Clear disclosure of what each action does.
3. Durable server-side incident creation and unique reference.
4. Reliable outbox with retry and delivery status.
5. Human assignment, priority, escalation and handover.
6. Reporter-facing incident status and safe contact preferences.
7. Append-only event history and audit.
8. Privacy-protected incident location with freshness timestamp.
9. Provider registry with verified coverage and hours, if roadside assistance is enabled.
10. Explicit quote acceptance and payment controls for paid roadside work.
11. Safe degraded mode for poor connectivity.
12. Automated tests for authorization, duplicate submissions, notification failure, location staleness and incident status transitions.

Emergency response must not depend on an AI model. AI may help explain categories or collect a concise report, but it must not diagnose, determine that someone is safe, dispatch a responder, make an emergency decision or override a human safety operator. In an emergency flow, show direct emergency instructions immediately and keep AI optional.

## 14. Stop-service and incident escalation criteria

Pause new bookings in an affected service area, where operationally authorized, if:
- There is no available accountable safety contact during the advertised staffed period.
- A critical alert path is broken or unmonitored.
- A serious vehicle safety defect is identified.
- A driver/vehicle identity mismatch cannot be safely resolved.
- A roadside provider is falsely represented as available or repeatedly fails safety obligations.
- Location status is materially misleading.
- A serious privacy/security incident exposes sensitive incident data.
- The incident system cannot reliably save reports or preserve case history.

The operations lead must document the reason, affected service area, start time, user communication and criteria for resuming. Do not deactivate or reactivate service areas automatically based on an unverified alert.

## 15. Metrics and review

Measure in aggregate:
- Critical/high incidents by category and area.
- Time to first human acknowledgement during declared staffed hours.
- Successful emergency guidance display and dialler launch events (not proof that a call connected).
- Incident report creation and notification delivery/retry rates.
- Time to assign and close cases.
- Roadside provider acceptance, cancellation and completion rates.
- Complaints about providers and repeat failures.
- Location freshness and unavailable-state frequency.
- Appeal rates and decisions changed.
- Privacy incidents and access-log anomalies.
- Outcomes of scenario rehearsals and corrective actions.

Do not publish personally identifiable incident details or use low report counts as proof that an area is safe.

## 16. City-by-city activation checklist

For each city and each service separately:
- [ ] Named safety lead and backup.
- [ ] Published and staffed operating hours.
- [ ] Emergency guidance verified for the area.
- [ ] Tested report creation, assignment and notification.
- [ ] Incident status visible to the reporter.
- [ ] Safe vehicle identity and substitution workflow.
- [ ] Verified driver and vehicle onboarding controls.
- [ ] Tested location freshness and failure states.
- [ ] Verified roadside providers and written terms, if offered.
- [ ] Payment/quote handling tested, if paid assistance is offered.
- [ ] Staff and driver scenario rehearsal completed.
- [ ] Privacy, insurance and legal review completed.
- [ ] Backup and isolated restore completed.
- [ ] Stop-service authority and communications tested.

An active city setting or a driver account alone is not proof that emergency or roadside services are ready.

## 17. No-cost preparation sequence

1. Keep this plan and the support playbook as internal drafts.
2. Do not advertise emergency dispatch or roadside assistance before people and providers are verified.
3. Identify potential local partners only when there is capacity to vet them; do not imply a partnership from a conversation or directory listing.
4. Rehearse scripts using fictional cases only.
5. Keep all real reports, driver documents and personal information out of informal spreadsheets and group chats.
6. Complete the full database, Auth and Storage backup and isolated restore before operational data or support workflows are expanded. The founder plans to use their own computer when available; no borrowed computer or paid infrastructure is assumed.
7. Implement future changes on the development branch and test before any release.
8. Start with one city and only the services that pass all relevant gates.

## 18. Public wording — only after implementation and staffing

> **Safety during a TIMOVO trip**
>
> If anyone is in immediate danger or seriously injured, contact local emergency services directly. Do not wait for TIMOVO support.
>
> The in-app safety report sends information to TIMOVO only when the report is successfully submitted. It does not itself call an ambulance, police or other emergency responder.
>
> TIMOVO support is available during the operating hours shown in the app. Any roadside assistance option will show its verified provider, coverage, price and availability before you accept.

Do not publish this wording until the relevant in-app features and staffed support channel exist. Do not imply that a roadside service is available in every city.

## 19. Decision and change record

This is a proposed operating plan, not a live emergency-response or roadside-assistance service. It does not establish a contract with an emergency service, hospital, insurer, tow operator or roadside provider. It does not certify legal compliance or guarantee emergency response.

No emergency call was placed. No person or provider was contacted. No incident report or user record was accessed. No booking, payment, driver, database, Storage, code, service-city setting or production deployment was changed.

**Decision:** use this plan as the design and readiness checklist for future safety and roadside operations. Until staffing, verified partners, secure case handling, tested alert delivery, legal review and city-specific readiness are complete, TIMOVO must not claim to provide emergency dispatch or roadside assistance.
