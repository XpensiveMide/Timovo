# TIMOVO Women, Family and Passenger Safety Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only safety programme and proposed product/operations specification — not implemented  
**Scope:** Nigeria-first pilot, with jurisdiction-specific localization before expansion  
**Change boundary:** Documentation only. No user, driver, booking, location, report, contact, notification, database, code, storage or production setting was changed.

## 1. Executive safety commitment

TIMOVO must make safety part of the entire journey: before a request, during matching, at pickup, throughout the trip, at drop-off and after an incident.

This programme is designed for:
- Women travelling alone, including at night.
- Families travelling together.
- Parents and guardians travelling with children.
- Older passengers and people with disabilities.
- Passengers unfamiliar with an area or travelling between cities.
- Passengers who need a discreet way to report discomfort or danger.
- Drivers who face threats, harassment, assault, discrimination or unsafe passenger behaviour.

The same dignity and safety standard applies to passengers and drivers. TIMOVO must not assume that a passenger is always vulnerable or that a driver is always responsible. Each report must be taken seriously, immediate danger prioritized, and any later finding made through a fair, evidence-led process.

**Core promise:** show the passenger who is coming, the exact approved vehicle, how to share the trip with a trusted person, how to seek help, and what TIMOVO can genuinely do. Never imply that an automated notification is a live human rescue response.

## 2. Existing safety baseline: verified, not assumed

A read-only review of the feature branch, relevant database schema, existing safety documentation and support programme found:

### 2.1 Existing safety reports
The existing `trip_safety_reports` flow:
- Is linked to a booking and the reporting participant.
- Derives the other participant from the booking.
- Allows the passenger or assigned driver to report the other participant.
- Supports categories including unsafe driving, harassment, identity mismatch, vehicle condition, payment dispute, property damage and other.
- Creates in-app notifications for the reporter and admin accounts.
- Has an administrator review RPC with statuses such as under review, resolved and dismissed.

Important limitation: the current flow's notification is not proof that a human has acknowledged the case. The current report record has a single current admin note/reviewer/time rather than a complete append-only case timeline. A full appeal and independent review workflow is not demonstrated.

### 2.2 Existing emergency interface
The app has an emergency control on active trip screens that can show a confirmation to call 112. This is useful as a shortcut, but it does not itself prove that emergency services were contacted, that a responder was dispatched, or that TIMOVO staff are monitoring the incident. The existing support audit identified that the interface can create in-app notification rows but does not establish human acknowledgement or responder dispatch.

### 2.3 Existing live location
The `driver_locations` schema stores driver ID, booking ID, latitude, longitude, accuracy, heading, speed and update timestamp. Existing location access is tied to active bookings and authorized participants.

Previously audited limitations include:
- Passenger map freshness is calculated when booking details load, not continuously.
- A stale marker can remain visible after a delayed-location warning.
- No robust continuous reconnect/freshness state is demonstrated.
- GPS is foreground-oriented and may stop updating when an app is backgrounded.
- Accuracy and implausible movement need stronger treatment.
- A third-party map embed may receive precise coordinates.

Location sharing must therefore be described as best-effort and visibly indicate stale, unavailable or inaccurate data. It must not be advertised as guaranteed real-time tracking or emergency monitoring.

### 2.4 Existing booking and identity limits
The inspected booking table stores pickup, destination, city, status, assigned driver and fare information. The current schema does not demonstrate a complete trusted-contact sharing lifecycle, emergency contact notification workflow, family trip management, guardian consent model or immutable booking-bound vehicle identity.

The previous vehicle audit found that passenger vehicle identity needs stronger colour/photo/VIN and booking-bound approval controls. This programme depends on that vehicle-verification work being completed before public launch.

### 2.5 Existing pilot readiness
The latest aggregate pilot baseline found one driver record, approved but unavailable and without an operating city recorded, and one booking with no completed bookings in the inspected baseline. The city directory's active flags do not prove actual safety staffing or operating readiness.

**Conclusion:** the current app contains useful safety building blocks, but TIMOVO must not market the full safety programme as live until the missing product, staffing, legal and operational capabilities have been implemented and tested.

## 3. Safety principles

1. **Equal protection:** passengers and drivers both have a right to dignity, privacy and physical safety.
2. **Safety first:** a person in immediate danger should contact local emergency services; do not wait for TIMOVO.
3. **Honest capabilities:** never claim live monitoring, dispatch or rescue unless a staffed and tested operation exists.
4. **Exact identity:** passenger sees the assigned driver and exact approved vehicle before pickup.
5. **Consent and control:** trusted-contact sharing is initiated and controlled by the user, with clear stop and revoke controls.
6. **Minimum necessary data:** share only the trip information needed by the chosen recipient.
7. **Privacy:** no public tracking links, unnecessary exposure of home addresses or permanent location history.
8. **Fair process:** a safety report is not an automatic finding of guilt.
9. **No retaliation:** reporting, declining an unsafe pickup or ending a trip for safety must not trigger retaliation.
10. **Accessibility:** safety controls must be understandable and usable with assistive technologies and low-bandwidth devices.
11. **Local relevance:** emergency numbers, child rules, safeguarding duties, data protection and insurance must be verified per jurisdiction.
12. **Human accountability:** serious reports require a named duty function, clear status and escalation—not merely an automated notification.

## 4. Before booking: passenger safety and informed choice

The booking experience should help passengers make a safe, informed decision without creating unnecessary friction.

Show:
- Service category and vehicle type.
- Fare offers and currency, with transparent fees.
- Pickup and destination before confirming.
- Clear cancellation and safety-support information.
- Whether the selected service is available in the selected area/time.
- Any service limitations that matter to the journey.

Do not imply that a driver has been selected or verified before the relevant assignment and verification have actually succeeded.

### 4.1 Safe pickup point guidance
Offer practical suggestions where supported:
- Choose a visible, well-lit, accessible pickup point.
- Avoid standing in a live traffic lane or isolated unsafe location.
- Use a nearby public entrance or staffed location where practical.
- Keep the app open enough to confirm driver and vehicle identity.
- Do not enter a vehicle that does not match the booking.

These are optional safety prompts, not blame. Never imply that a person who chooses a different pickup point is responsible for another person's misconduct.

### 4.2 Avoid exposing sensitive destinations
A home address, clinic, shelter, school or other sensitive destination must not be disclosed to a trusted contact or third party by default. Let the user choose whether the destination is shared. Minimize display of precise addresses in notifications and lock-screen previews.

## 5. Driver and vehicle identity at pickup

Before a passenger enters the vehicle, show:
- Driver's approved display name and photo where appropriate.
- Driver verification status, without exposing private identity documents.
- Vehicle class/type, make and model.
- Vehicle colour.
- Registration plate.
- Verified vehicle photo where available and privacy-reviewed.
- A booking-specific confirmation that the displayed vehicle is the one assigned to this trip.

Pickup checklist:
1. Passenger checks driver and plate against the app.
2. Driver checks the booking using approved in-app confirmation.
3. Both parties confirm the trip details.
4. Trip starts only through the authorized booking workflow.

If details do not match:
- Do not enter or start the trip.
- Use the in-app mismatch/report control.
- Move to a safer public place if needed.
- Contact local emergency services if there is immediate danger.
- TIMOVO support should review the mismatch and arrange a new verified assignment where possible.

### 5.1 No silent vehicle or driver substitution
A driver or vehicle change after passenger acceptance requires:
- A valid server-authorized reassignment.
- Fresh identity and vehicle approval checks.
- A new booking-bound vehicle snapshot.
- Passenger notification and clear acceptance before pickup.
- Preservation of the previous assignment and reason.

If a safe replacement is unavailable, allow the passenger to cancel without penalty. A driver must not be pressured to use an unapproved vehicle.

## 6. Trusted-contact trip sharing

A passenger should be able to share a trip with a person they trust. This feature should be opt-in, clear and revocable.

### 6.1 Sharing flow
- Passenger chooses a contact or securely enters a recipient.
- Passenger sees exactly what will be shared before sending.
- The recipient receives a private, time-limited trip link or notification.
- The passenger can stop sharing at any time.
- Sharing expires automatically after the trip reaches a terminal state plus a short, clearly disclosed grace period.
- The passenger can see whether sharing is active and whether the recipient opened the link, where technically supported.

### 6.2 Minimum shared information
Default share should contain only:
- TIMOVO trip identifier or safe reference.
- Driver display name and approved vehicle make/model/colour/plate.
- Pickup and destination only if the passenger explicitly chooses to include them.
- Trip status.
- Approximate/limited live location while the trip is active, where location service is functioning.
- A clear statement that location can be delayed or unavailable.

Do not include phone numbers, identity documents, private chat, payment details or the user's full account profile.

### 6.3 Link security
- Random, high-entropy, non-guessable token.
- No user ID or booking UUID exposed as an authorization secret.
- Expiry and revocation enforced server-side.
- Rate limiting and abuse protection.
- No indexing by search engines.
- No third-party analytics or advertising pixels on the tracking page.
- Avoid persistent browser caching of sensitive trip data.
- Audit access without collecting unnecessary recipient identity.
- Revoke when trip ends, booking is cancelled or user disables sharing.

Do not allow a recipient to control the booking, contact the driver directly or access unrelated trip history solely because they received a share link.

### 6.4 Driver privacy
The driver must be informed that the passenger may share trip progress. Only the minimum necessary driver and vehicle details should be shared. Do not expose the driver's private phone number, home address, identity documents or unrelated location.

## 7. Women travelling alone

TIMOVO should offer practical safety controls without making women responsible for preventing misconduct.

Recommended controls:
- Easy access to driver/vehicle identity and plate confirmation.
- Trusted-contact trip sharing.
- Clear emergency guidance and report controls on every active trip screen.
- A discreet way to report discomfort or suspected harassment.
- No forced phone call to report an incident; text-based reporting should be available.
- Clear option to cancel before pickup if identity or vehicle details do not match.
- A safe-trip completion check where technically and operationally justified.
- Privacy-conscious communication and no public display of passenger identity/location.
- Optional preference for a woman driver only if TIMOVO can lawfully support it and actual supply exists; never promise availability or delay a passenger in danger while searching.

Do not create a women-only badge that implies a driver is safer solely because of gender. All drivers must pass the same verification, training and conduct requirements.

Do not require women to share a trip with a family member or obtain permission to travel. Trusted-contact sharing is the passenger's choice.

## 8. Families, children and guardians

Family travel must be designed around the safety of every passenger, not merely the account holder.

### 8.1 Children travelling with a parent or guardian
- Clearly state that the responsible adult must supervise the child throughout the trip.
- Confirm passenger capacity and required child restraint rules under local law.
- Do not allow more passengers than approved seatbelts/seats.
- Provide a way to request an appropriate child seat only if the platform has actually verified supply.
- Do not advertise child-seat availability until a suitable vehicle and equipment are confirmed.
- Keep child names, ages, school and other sensitive details out of public driver notes unless strictly necessary.
- Never encourage a child to share a parent's account or payment credentials.

### 8.2 Unaccompanied minors
The initial pilot should not offer unaccompanied-minor transport unless a separate, legally reviewed safeguarding service is deliberately designed and staffed.

If a request indicates a child is travelling alone:
- Do not silently treat it as an ordinary adult booking.
- Follow a clear, legally reviewed refusal/escalation policy.
- Do not abandon a child who is already at a pickup point; prioritize immediate safeguarding and contact the appropriate responsible adult or local authority in accordance with law.
- Record only necessary information and restrict access.

Do not rely on a checkbox alone as proof of guardian consent or child identity.

### 8.3 Family account and shared booking
If family profiles are introduced:
- The account holder controls payment and booking administration, not another adult's personal autonomy.
- Each adult passenger receives clear trip and privacy information.
- Consent is obtained for sharing their personal data/location.
- A guardian may manage a minor's booking only within applicable law.
- Avoid revealing a family member's location to every account member by default.

## 9. Older passengers and passengers with disabilities

Provide:
- Clear pickup notes and accessible communication.
- Option to indicate mobility assistance needs without forcing disclosure of a diagnosis.
- Large, readable safety controls and screen-reader labels.
- A text-based alternative to voice support.
- Driver training on respectful assistance and asking before physical contact.
- Vehicle capacity/accessible features shown only when verified.
- No discriminatory cancellation or refusal based on disability where prohibited by law.

Do not promise wheelchair-accessible vehicles or specialist assistance unless there is a verified supply and operational process.

## 10. Night travel and unfamiliar routes

Night travel is not inherently suspicious and should not trigger discriminatory treatment. The product should make important information easy to access:
- Driver and vehicle details remain visible.
- Trusted-contact sharing can be activated before or during the trip.
- Passenger can report route concerns or unsafe behaviour.
- Driver can report unsafe pickup/drop-off conditions.
- Pickup and drop-off guidance encourages visible, lawful locations.
- Support coverage hours are clearly disclosed.
- Location freshness is visible; stale data must not look live.

Do not introduce arbitrary night surcharges or restrictions in the name of safety without transparent, lawful pricing review. Do not use route deviations alone as proof of wrongdoing; traffic, closures and passenger-requested changes must be considered.

## 11. In-trip safety controls

Every active trip screen should provide clear, reachable controls:
- View driver and exact vehicle details.
- View trip status and location freshness.
- Share trip with trusted contact.
- Contact the other party through approved in-app communication.
- Report a safety concern.
- Access local emergency guidance.
- Request human support where staffing exists.
- End or exit the trip safely through a designed workflow.

### 11.1 Discreet safety reporting
Offer a quick path with minimal typing:
- I feel unsafe.
- Harassment or threatening behaviour.
- Driver/vehicle mismatch.
- Unsafe driving.
- Passenger threatening or abusing driver.
- Vehicle breakdown or unsafe condition.
- Other urgent concern.

Allow a short optional description and later evidence submission. Do not force the user to complete a long form while in danger.

### 11.2 Safe exit
A safe-exit feature must be carefully designed:
- It must not falsely mark a trip complete while the passenger remains in the vehicle.
- It must not expose the passenger to additional danger through a loud alert or confrontation.
- It should let the user request a stop at a safe, lawful location where possible.
- It should preserve trip state and incident evidence.
- It should make clear whether a human operator is available.
- If the app loses connectivity, show offline guidance and local emergency options.

Do not remotely immobilize a vehicle, lock doors, disable controls or take any action that could physically endanger occupants.

## 12. Emergency response: honest and operational

### 12.1 Emergency button
The interface may offer a local emergency-call shortcut only after the correct emergency number is verified for the user's current jurisdiction. In Nigeria, 112 is commonly used as a national emergency number, but the app must validate current availability and local routing before presenting it as a guaranteed connection.

Before a call:
- Explain that the action opens or initiates a call to local emergency services.
- Do not imply TIMOVO has contacted them unless the call integration proves it.
- Do not delay a call with unnecessary confirmation screens.
- Provide a fallback number/instruction if the call cannot connect, where verified.

### 12.2 TIMOVO safety support
Only advertise “24/7 safety support” after:
- A staffed duty rota exists.
- A monitored channel and backup channel are operational.
- Case ownership and escalation are defined.
- Staff are trained in trauma-informed, non-discriminatory response.
- Response targets are tested and publicly stated.
- Out-of-hours fallback is clear.
- Incidents are audited and service continuity is funded.

Until then, label the feature accurately as in-app reporting or support request—not live emergency response.

### 12.3 Incident triage
Suggested priority levels:
- **P0 — Immediate danger:** active threat, violence, serious injury, suspected abduction or urgent medical emergency. Direct the person to local emergency services immediately; escalate to staffed safety lead if available.
- **P1 — Serious safety incident:** harassment, credible threat, identity mismatch, unsafe vehicle or dangerous driving without immediate ongoing danger.
- **P2 — Urgent service issue:** breakdown, stranded passenger, unsafe drop-off or loss of contact.
- **P3 — Non-urgent complaint:** fare, lost property, service quality or routine account concern.

A priority label is not a substitute for trained human assessment.

### 12.4 Human case handling
Each safety case should have:
- Unique case ID.
- Receipt time and priority.
- Named duty owner/team.
- Acknowledgement timestamp.
- Contact attempts and outcome.
- Evidence references and access log.
- Status timeline.
- Safety plan or immediate action, if applicable.
- Decision, rationale and review date.
- Appeal path.

If no human is available, the app must say so honestly and provide the safest available external emergency route.

## 13. Driver safety and passenger conduct

Drivers must be able to use the same safety controls:
- Report passenger threats, assault, harassment, discriminatory abuse or property damage.
- Cancel/refuse an unsafe pickup without being forced to confront the passenger.
- Request help during a trip.
- Preserve booking and incident details.
- Receive clear case status and fair review.
- Appeal restrictions or decisions.

Passengers must not:
- Threaten, assault, intimidate or harass a driver.
- Use discriminatory slurs or sexual harassment.
- Damage the vehicle intentionally.
- Coerce a driver into unsafe driving, illegal stops or off-app payments.
- Publish private driver data or retaliate for a report.

Drivers must not:
- Threaten, assault, harass, stalk or discriminate against passengers.
- Make unwanted contact or comments.
- Divert a trip without lawful/safety reason and communication.
- Demand undisclosed payment.
- Share passenger details or location publicly.
- Retaliate against a complaint.

The same evidence and fair-process standards apply to both parties.

## 14. Safety evidence and privacy

Potential evidence may include:
- Booking and assignment events.
- Vehicle snapshot and verification state.
- Relevant in-app messages.
- Location samples necessary to investigate a specific incident.
- User-submitted photos/audio/video where lawful and consensual.
- Report description and case notes.
- Call/support timestamps and delivery acknowledgements.

Rules:
- Do not continuously record audio or video by default.
- Do not secretly activate a device microphone or camera.
- Explain what evidence is collected and when.
- Collect only what is relevant to the reported incident.
- Restrict access by case role and legitimate need.
- Keep access logs.
- Encrypt sensitive evidence in transit and at rest.
- Define retention and deletion periods with local legal review.
- Preserve evidence under a documented legal hold where required.
- Do not expose raw evidence to the other party automatically.
- Give people a way to correct inaccurate personal data, subject to lawful investigation limits.

Location is particularly sensitive. Do not use it for unrelated advertising, employee surveillance or public tracking.

## 15. False reports, retaliation and fair investigation

A person should be able to report honestly without fear of retaliation. At the same time, deliberate fabrication, threats to manipulate a case, doxxing or coordinated abuse of reporting must be addressed.

A report alone must not automatically:
- Deactivate a driver or passenger.
- Establish fault.
- Reduce ratings.
- Trigger public accusation or disclosure.
- Share the reporter's identity beyond legitimate case handling.

Where there is credible immediate risk, temporary proportionate protective measures may be necessary while facts are reviewed. Explain the measure where safe and lawful, set a review time, hear both parties and allow appeal.

Use append-only case history rather than overwriting the only note. Serious decisions should be reviewed by someone other than the original decision-maker where practicable.

## 16. Location accuracy, stale data and network loss

The location experience must distinguish:
- Live/updated recently.
- Delayed/stale.
- GPS unavailable.
- Permission denied.
- Network disconnected.
- Location sharing stopped.
- Trip ended.

A stale marker should not remain visually indistinguishable from a current position. Show last update time and accuracy where useful. Do not invent a location or interpolate a moving marker as if it were measured.

When a location stream becomes stale:
- Display a clear warning.
- Stop presenting the marker as live.
- Preserve the last-known position only with a timestamp and stale styling.
- Offer call/message/support options.
- Explain that the map may not reflect current location.
- Resume only after a fresh authorized location update.

Test background behavior on real supported Android/iOS devices and battery-saving modes. Ask for only the location permissions required for the feature and explain the purpose.

## 17. Proposed additive product and technical model

This is a logical design only. No migration or code change is authorized.

Potential entities:
- `trusted_contacts`: owner, encrypted/appropriately protected contact reference, verification/consent state and timestamps.
- `trip_shares`: booking, share token hash, scope, expiry, revocation and creation metadata.
- `trip_share_access_events`: access time and minimal abuse/security metadata.
- `safety_cases`: case ID, booking, reporter, reported participant, category, priority and current state.
- `safety_case_events`: append-only status, owner, contact attempt, decision and escalation history.
- `safety_case_evidence`: private evidence references, type, source, consent/legal basis and retention metadata.
- `safety_case_assignments`: duty team/person, assignment and acknowledgement.
- `booking_vehicle_snapshots`: immutable driver/vehicle identity and approval version at assignment/confirmation.
- `safety_preferences`: user-controlled accessibility and safety settings, with data minimization.
- `guardian_authorizations`: only if a separately reviewed family/minor service is introduced.

Security requirements:
- No client-side authority to assign case priority, resolve cases, approve a vehicle or extend a share token.
- Share token stored hashed; enforce expiry and revocation on the server.
- RLS and RPC checks scope to booking participant, authorized recipient or case role.
- No public read access to precise location or evidence.
- Avoid broad authenticated SELECT/UPDATE/DELETE grants on sensitive tables.
- No service-role keys in client code.
- Rate-limit share creation, report submission and emergency workflows against abuse.
- Use idempotency and append-only events for case and sharing state transitions.
- Define retention and deletion workflows.
- Security-test access from unrelated passenger, driver, partner and anonymous sessions.

Do not implement until backup/restore, migration provenance, authorization review and isolated testing gates are passed.

## 18. Safety testing scenarios

Before any public pilot, test at minimum:

1. Passenger receives a different plate from the booking.
2. Driver arrives in an unapproved replacement vehicle.
3. Driver name/photo does not match the assigned account.
4. Passenger reports harassment without making a phone call.
5. Driver reports passenger threats during an active trip.
6. Passenger shares trip with a trusted contact and revokes access.
7. Share link is opened after expiry or revocation.
8. An unrelated person guesses or reuses a trip URL.
9. A trip ends and the share automatically expires.
10. Driver location becomes stale or GPS permission is revoked.
11. App is backgrounded, phone battery saver activates or network is lost.
12. Emergency-call shortcut cannot connect.
13. Support queue has no human available.
14. A passenger with a disability uses screen reader/large text.
15. A parent books with a child and vehicle capacity/restraint requirements are unmet.
16. An unaccompanied-minor request is submitted.
17. A false or malicious report is made.
18. A serious report is received against an administrator or partner.
19. A reporter faces retaliation.
20. An appeal overturns a temporary restriction and access is correctly restored.

Use synthetic accounts and test environments. Do not stage real emergency calls or fabricate public trips.

## 19. Pilot operating requirements

Before public service:
- Assign a named safety owner.
- Define duty coverage for every advertised operating hour.
- Verify local emergency guidance and referral contacts.
- Train support personnel in de-escalation, trauma-informed response, child safeguarding and privacy.
- Create a documented incident escalation tree.
- Establish a safe way to contact users without exposing their location.
- Define what happens when staff are unavailable.
- Run tabletop exercises with driver and passenger scenarios.
- Review local insurance, safeguarding, consumer and data-protection obligations.
- Publish accurate safety capability descriptions.

If safety support is only available during limited hours, state those hours prominently. Do not advertise round-the-clock service without a real staffed operation.

## 20. Success measures

Measure safety outcomes, not just button taps:
- Percentage of trips with correct booking-bound driver/vehicle identity.
- Vehicle mismatch reports and resolution time.
- Trusted-contact sharing adoption and successful revocation/expiry.
- Location freshness and stale-data duration.
- Safety report acknowledgement time by priority.
- Time to assign a human case owner.
- Emergency escalation failures.
- Incidents per completed trip, interpreted carefully due to small sample sizes.
- Driver-reported passenger abuse and passenger-reported driver abuse.
- Repeat substantiated incidents and corrective actions.
- Appeal rate and decision reversal rate.
- User understanding of emergency and support limitations.
- Accessibility task completion.
- Child-safeguarding policy compliance.
- Privacy incidents and unauthorized evidence access.

Do not optimize by discouraging reports or minimizing reported incidents. An increase in reports can reflect greater trust in the reporting system.

## 21. Rollout order and launch gates

### Phase 0 — Policy and governance
- Approve mutual conduct policy.
- Confirm local emergency numbers and safeguarding law.
- Define safety duty staffing and escalation.
- Approve privacy notice, evidence retention and access controls.
- Decide whether any family/minor service is excluded from the pilot.

### Phase 1 — Existing control hardening
- Correct vehicle identity and booking snapshot gaps.
- Make stale location unmistakable.
- Clarify emergency call versus TIMOVO support.
- Add human case acknowledgement and append-only case history.
- Test permissions and support flows.

### Phase 2 — Passenger safety features
- Trusted-contact sharing with expiry/revocation.
- Discreet in-trip safety report.
- Safe pickup guidance.
- Accessibility improvements.
- Family/child policy disclosures.

### Phase 3 — Staffed pilot
- Train and schedule duty support.
- Run emergency tabletop exercises.
- Test after-hours fallback.
- Invite a small pilot cohort.
- Review every serious safety case and near miss.

### Phase 4 — Expansion
- Expand only when support, verified vehicle supply and safety metrics meet published gates.
- Localize emergency, insurance, child, accessibility and data-protection rules per market.

**No public launch gate is satisfied merely because a safety button or database table exists.**

## 22. Decisions required before implementation

1. What exact operating hours can TIMOVO staff with trained human safety support in the first pilot zone?
2. Which emergency numbers and referral services are verified for each pilot locality?
3. Will unaccompanied-minor trips be excluded from the initial service? Recommended: yes, unless a separate safeguarding programme is approved.
4. Which trip details may a passenger share with a trusted contact by default?
5. What retention periods and lawful bases apply to location and incident evidence?
6. Who owns P0/P1 incident response and independent appeals?
7. Which accessibility needs and vehicle capabilities can actually be supported at launch?
8. What is the tested safe-exit procedure when the app is offline?

## 23. Explicit implementation boundary

This document is a proposed safety programme:
- No trusted contact was added.
- No trip was shared.
- No location was read or changed for an individual user.
- No emergency call was placed.
- No safety report was created or reviewed.
- No driver, passenger or booking record was changed.
- No support rota or 24/7 service was represented as live.
- No database schema, RLS policy, RPC, source code, storage, payment or deployment was changed.

**Final standard:** TIMOVO must not promise that nothing bad can happen. It must prove that it takes reasonable steps to prevent harm, gives people practical safety controls, responds honestly when something goes wrong, protects privacy and treats passengers and drivers fairly.
