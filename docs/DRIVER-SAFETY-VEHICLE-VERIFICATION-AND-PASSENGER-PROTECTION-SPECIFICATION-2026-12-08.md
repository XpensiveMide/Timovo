# TIMOVO Driver Safety, Vehicle Verification and Passenger Protection Specification

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Target branch:** `feature/timovo-live-trip-map`  
**Status:** Product and engineering specification only — not implemented  
**Production status:** No application, database, account, storage, policy or deployment changes  
**Design principle:** Equal dignity, evidence-led decisions, safe journeys, exact vehicle identity and fair treatment.

## 1. Purpose

TIMOVO must protect passengers without treating drivers as disposable labour, and protect drivers without dismissing passenger safety. A driver is a professional service partner. A passenger is a customer with a right to a safe, respectful and accurately represented journey. Neither party has permission to threaten, abuse, exploit, intimidate or endanger the other.

This specification turns that principle into operational rules for:
- Driver identity and document verification.
- Individual vehicle approval and exact booking-to-vehicle binding.
- Driver and passenger conduct standards.
- Mutual safety reporting and anti-retaliation.
- Emergency guidance and in-progress trip safe exit.
- Evidence handling, proportionate enforcement and appeals.
- Support acknowledgement, staffing and honest customer communication.

The system must preserve existing accounts, drivers, vehicles, bookings, messages, verification records and trip history. Legacy records must not be falsely represented as verified under standards that did not exist when they were created.

## 2. Non-negotiable principles

1. **Equal dignity:** drivers and passengers receive respectful, professional treatment.
2. **No violence or intimidation:** threats, assault, harassment, coercion, discrimination and retaliation are prohibited for both parties.
3. **Evidence before punishment:** a report is an allegation, not a finding.
4. **Immediate safety first:** a person in danger should be directed to local emergency services; they must not be told to wait for TIMOVO.
5. **Exact vehicle:** a passenger must see the exact approved vehicle assigned to their booking before pickup.
6. **No silent substitution:** driver or vehicle replacement requires a new verified identity display and passenger approval before the replacement proceeds, except a clearly designed emergency evacuation procedure.
7. **Server authority:** approval, assignment, reporting, restrictions and trip exits are enforced by trusted server/database operations, not browser-only checks.
8. **Privacy by default:** disclose only the minimum information each party needs for the trip and safety.
9. **Fair process:** clear reason, response opportunity, independent appeal for serious decisions and restoration when restrictions expire or are overturned.
10. **Honest promises:** do not claim that a report was investigated, a human responded, emergency services were called or a vehicle was verified unless the system can prove it.

## 3. Driver identity verification

### 3.1 Current baseline

The current system already has useful controls:
- New driver applications start pending and offline.
- Only an administrator can approve a driver through the approval RPC.
- Driver approval requires approved records for identity, driver's licence, vehicle registration and insurance, plus at least one vehicle row.
- Availability and offer validation require approved driver status and an active service area.
- Driver verification documents are stored in a private bucket with owner-folder and administrator access controls.

The current driver-level document process does not prove that the specific vehicle offered to a passenger is the vehicle covered by the submitted registration and insurance. This distinction must remain explicit.

### 3.2 Required driver checks

Before a driver can accept or receive a live trip:
- Verify identity against an accepted government-issued document using a documented review procedure.
- Verify a valid driving licence for the vehicle class and jurisdiction.
- Verify the driver's selfie/liveness or in-person identity check where legally appropriate and operationally supportable.
- Verify the account's legal name and the name on required documents, recording legitimate discrepancies for manual review.
- Check mandatory document validity and expiry.
- Record reviewer, timestamp, decision, reason and evidence reference.
- Provide a correction/resubmission path for rejected or unreadable documents.
- Keep the driver offline when mandatory identity/licence eligibility is missing, expired, suspended or under a documented safety hold.

Do not collect more identity data than necessary. Restrict raw documents to authorized reviewers; never expose document images, storage paths or signed links to passengers.

## 4. Vehicle-by-vehicle approval

### 4.1 Current gap

The current vehicle table has driver ID, type, make, model and plate. It lacks colour, VIN/chassis identifier, individual review status, reviewer, review time, expiry and vehicle-linked registration/insurance evidence. Driver approval checks for any vehicle row, and the assigned-driver detail lookup can return the driver's latest vehicle rather than the exact vehicle committed to the booking.

Therefore, a driver account being verified does not currently prove that every vehicle registered to that driver is approved.

### 4.2 Required vehicle record

Each vehicle must have:
- Unique vehicle ID and owner/authorized driver ID.
- Vehicle category/type, make, model, year where required, colour and normalized registration plate.
- VIN/chassis identifier where legally available and appropriate for that vehicle class.
- Current registration evidence linked to this vehicle.
- Current insurance evidence linked to this vehicle and covering the permitted commercial use.
- Roadworthiness/inspection evidence where required by the operating jurisdiction.
- Ownership or permission type: owned, partner-owned, rented/leased or other approved arrangement.
- Private proof of owner consent or rental/lease authorization where the driver is not the owner.
- Approval state: pending, approved, rejected or suspended.
- Reviewer, review time, decision reason, valid-until date and immutable review history.
- Identity version, incremented whenever material identity details change.

### 4.3 Approval rules

- A newly registered vehicle is pending by default.
- Registration/insurance/inspection evidence must be matched to the exact vehicle, not merely the driver account.
- A vehicle cannot be used for offers or assignments unless individually approved, valid and not suspended.
- Expired mandatory evidence automatically removes eligibility for new trips until renewed and reviewed.
- Plate, VIN, make, model, type or colour changes invalidate the approval and require review.
- A vehicle assigned to an active trip cannot be silently edited or deleted.
- A registered vehicle is not automatically a verified vehicle.
- Legacy vehicle records remain intact but must be reviewed before being treated as approved under this standard.

### 4.4 Passenger-visible vehicle identity

Before pickup, show a clear identity card containing:
- Driver name and verified-driver marker.
- Vehicle type.
- Make and model.
- Exact registered colour.
- Registration plate in large, readable text.
- Approved vehicle photo where available.
- A clear way to report “vehicle does not match”.

The passenger must be able to compare the actual vehicle with the app before entering. If the identity cannot be verified, instruct the passenger not to enter and provide a safe report/support route.

### 4.5 Immutable booking binding

When an offer is submitted, it must identify one specific approved vehicle. When the passenger accepts:
- The server verifies the offer's vehicle belongs to the assigned driver.
- It re-checks approval, expiry, suspension and identity version.
- It binds that exact vehicle to the booking in the same transaction as driver assignment.
- It stores an immutable snapshot of driver and vehicle details as they appeared at assignment.
- The passenger detail RPC reads the booking snapshot, never the driver's latest vehicle.
- A vehicle change requires a controlled replacement flow and renewed passenger consent.

Never rewrite an old completed booking snapshot when a driver updates their current vehicle details.

## 5. Mutual conduct charter

Both parties must accept the conduct charter before their first trip and again after a material policy change. It must be accessible from booking screens and support pages.

### 5.1 Driver commitments

Every TIMOVO driver must:
- Speak to passengers respectfully, calmly and professionally.
- Never threaten, intimidate, insult, harass, discriminate against, assault or retaliate against a passenger.
- Never demand unofficial payments or change an accepted fare without an agreed and documented process.
- Drive safely, obey traffic laws and refuse unsafe instructions.
- Use only the approved vehicle assigned to that booking.
- Keep the vehicle reasonably clean, roadworthy and safe.
- Protect passenger privacy and use personal information only for the trip.
- Communicate delays, route changes and problems honestly.
- Decline or pause work when tired, impaired, unwell or otherwise unfit to drive.
- Never abandon a passenger in an unsafe location; use the safe-exit process when a trip cannot continue.
- Report vehicle defects, document expiry, accidents and safety concerns promptly.

### 5.2 Passenger commitments

Every TIMOVO passenger must:
- Treat drivers with respect, patience and professional courtesy.
- Never threaten, intimidate, insult, harass, discriminate against, assault or retaliate against a driver.
- Never use violence, attempt to seize or damage the driver's vehicle/property, or pressure the driver to break traffic laws.
- Provide accurate pickup/destination information and disclose relevant access or loading needs.
- Follow reasonable safety instructions, use seatbelts/helmets where applicable and avoid distracting the driver.
- Pay the agreed fare through the stated payment process; do not coerce a driver into an unagreed fare change.
- Not demand unsafe extra stops, unlawful carriage or conduct outside the service.
- Respect the driver's personal boundaries and privacy.
- Report concerns through the app rather than threats or confrontation.

### 5.3 Shared zero-tolerance conduct

The following are prohibited for either party:
- Physical violence, credible threats or intimidation.
- Sexual harassment, unwanted touching or coercion.
- Hate-based abuse or discriminatory treatment.
- Stalking, doxxing, blackmail or misuse of personal information.
- Retaliation for declining a request or submitting a report.
- Deliberately false reports or fabricated evidence.
- Theft, deliberate property damage or coercive demands.
- Unsafe conduct that creates an immediate risk to life or bodily safety.

“Zero tolerance” means every credible report is taken seriously and assessed under a fair process. It does not mean an allegation automatically proves guilt or causes an irreversible ban.

## 6. Driver work standards and passenger respect

TIMOVO expects reliable professional service, not unrealistic or exploitative availability.

- Drivers choose when to go online, subject to accepting only work they can fulfil.
- Drivers should not register merely to remain permanently unavailable or repeatedly accept work they do not intend to complete.
- Performance rules must use transparent measures, account for connectivity, safety incidents, vehicle breakdowns, illness and passenger misconduct, and allow drivers to explain exceptional circumstances.
- No hidden penalties or arbitrary deductions.
- Show fare, commission/fees and expected payout transparently before the driver accepts a trip.
- Provide an accessible dispute path for fare, rating, cancellation and conduct decisions.
- Never encourage passengers to treat drivers as servants; the driver is a professional service partner.
- Never encourage drivers to treat passengers as burdens or targets for intimidation.

Driver commitment and service quality must be measured fairly. A low rating or one complaint alone should not automatically suspend a driver.

## 7. Two-sided safety reporting

### 7.1 Current foundation

The existing `submit_trip_safety_report` RPC allows either the passenger or assigned driver to report the other participant on their booking. It validates category and description, creates a report, and database triggers create in-app notifications for the reporter and registered administrators. Admins can mark a report under review, resolved or dismissed.

This is a useful foundation, but it is not a staffed emergency response service, complete investigation workflow or appeal system.

### 7.2 Required report experience

Both passenger and driver must have the same basic ability to:
- Report the other trip participant.
- Select a clear incident category.
- Describe what happened in their own words.
- Identify whether anyone is in immediate danger.
- Request a safe callback or follow-up where safe.
- View a receipt and current case status without seeing confidential internal notes.
- Submit additional information through a protected channel.

Suggested categories:
- Threats or intimidation.
- Physical assault or attempted assault.
- Harassment or sexual misconduct.
- Discrimination or hate-based abuse.
- Unsafe driving or suspected impairment.
- Vehicle identity mismatch.
- Vehicle condition or roadworthiness.
- Passenger safety/driver safety concern.
- Property damage or theft.
- Fare/payment dispute.
- Trip abandonment or unsafe drop-off.
- Other.

Do not silently change the existing category constraint. Add new categories only through a reviewed additive migration and update every UI, report filter, notification and analytics consumer together.

### 7.3 Allegation and finding must remain separate

A report must not automatically:
- Permanently ban either party.
- Publicly label a person as dangerous.
- Expose the reporter's private details.
- Delete or alter the trip record.
- Trigger a financial penalty without a separate fair process.

Every case must distinguish report received, urgent triage, investigation, decision and appeal. A case may be substantiated, unsubstantiated, inconclusive or closed for insufficient evidence. Record the reasons.

## 8. Emergency response and safe exit

### 8.1 Emergency guidance

If a person reports immediate danger, the interface must clearly say:
- Move to a safe public place if possible.
- Contact the local emergency service directly using the verified emergency number for the current operating jurisdiction.
- Do not wait for TIMOVO if life or immediate physical safety is at risk.
- Use the app's safety report only as an additional record/support channel.

Emergency numbers must be jurisdiction-configured and reviewed before launch. Do not hardcode a number globally or imply TIMOVO can dispatch police/ambulance unless a real tested integration exists.

### 8.2 Human response distinction

A database notification is not a human acknowledgement. The interface must distinguish:
- Report recorded.
- Admin in-app alert created.
- Safety operator acknowledged.
- Operator responding.
- Case under review.
- Case closed.

Only show “operator acknowledged” when a named authorized operator actually acknowledges the case. Publish support hours and response expectations. Do not promise 24/7 support until coverage is staffed, tested and monitored.

### 8.3 In-progress safe exit

Ordinary cancellation is not enough once a trip is in progress. A future safety-exit operation must:
- Be available to either assigned participant.
- Require authenticated booking participation.
- Be idempotent and server-authoritative.
- Capture who initiated it, when, reason category and last known trip state.
- Prevent further trip progression or new driver matching for that booking.
- Preserve relevant location/event evidence under strict access and retention rules.
- Provide safe-drop-off guidance without directing someone to an isolated location.
- Trigger a clearly labelled urgent case event for the safety team.
- Resolve driver availability only after the trip is safely closed or an operator-approved procedure is followed.
- Handle fare/payment consequences separately and fairly; no automatic punitive charge.
- Notify the other participant only when doing so does not increase immediate danger.

A safety exit is not the same as a normal cancellation or an automatic finding of misconduct. Detailed status names and fee rules require a separate approved state-machine change before implementation.

## 9. Evidence, privacy and retention

- Keep identity documents and incident evidence in private, access-controlled storage.
- Never place sensitive evidence in public profile/listing buckets or ordinary public URLs.
- Limit access to trained, authorized reviewers with a documented purpose.
- Log every view, download, decision and export of sensitive evidence.
- Preserve original uploads and record hashes where technically appropriate.
- Sanitize text before display; treat user-supplied content as untrusted.
- Do not reveal reporter identity to the reported party unless required for a fair process and safe/legal disclosure.
- Use a defined retention schedule by evidence type and applicable law.
- Apply a documented legal/safety hold where required; do not let ordinary account deletion destroy active case evidence.
- Delete or anonymize data when retention expires and no lawful hold applies.
- Never expose private document paths, signed URLs or internal admin notes through passenger/driver RPCs.

## 10. Fair restrictions, investigation and appeals

### 10.1 Risk-based protective actions

A temporary protective restriction may be appropriate where credible evidence indicates imminent or serious risk. It must be:
- Narrowly scoped to the risk.
- Time-limited with an expiry.
- Approved by an authorized reviewer.
- Recorded with reason, evidence reference and timestamp.
- Reviewed before extension.
- Reversible when the evidence does not support continued restriction.

A single unverified report should not automatically create a permanent restriction.

### 10.2 Fair case process

1. Acknowledge receipt accurately.
2. Triage immediate risk separately from ordinary service complaints.
3. Preserve relevant evidence.
4. Notify the affected person safely and provide a fair summary of the allegation where appropriate.
5. Give the person a reasonable opportunity to respond.
6. Review both accounts and available corroborating evidence.
7. Record a reasoned decision and proportionate action.
8. Provide appeal instructions and deadline.
9. Have serious/disputed restrictions reviewed by a different decision-maker where feasible.
10. Restore eligibility promptly when a restriction expires or is overturned, provided identity and vehicle requirements remain valid.

### 10.3 Anti-retaliation

Threatening, contacting, following, exposing or punishing someone for reporting a concern is a separate serious policy breach. Protect reporter confidentiality, monitor retaliation allegations and provide a safe channel to add a retaliation concern to an existing case.

## 11. Operational support model

Before public dispatch, TIMOVO must identify:
- A named accountable safety lead.
- Primary and backup case reviewers.
- Operating hours and escalation coverage.
- A secure support inbox/queue and acknowledgement mechanism.
- A written urgent incident playbook.
- A process for contacting local emergency services where lawful and appropriate.
- Staff training on de-escalation, privacy, evidence preservation and impartial review.
- A case audit process and access review.
- Service-level targets based on actual staffing capacity.

If TIMOVO has no operator available, the app must say so plainly and direct the person to emergency services for immediate danger. Never create a false impression that an unattended admin notification is being actively monitored.

## 12. Technical enforcement boundaries

The following must be enforced server-side:
- Driver and vehicle approval state.
- Document expiry and suspension.
- Vehicle ownership/authorization and booking binding.
- Booking participant authorization for reports and safety exit.
- Immutable case events and reviewer audit history.
- Role-based evidence access.
- Restriction duration and appeal permissions.
- Notification event creation and delivery/acknowledgement state.

Frontend validation is useful for usability but is not a security boundary. SECURITY DEFINER RPCs must validate caller identity, ownership and allowed state transitions. Keep function grants narrow and preserve existing RLS boundaries.

Do not automatically make every report an account restriction. Do not allow a driver or passenger to read the other party's private evidence or internal review notes.

## 13. Acceptance tests

### Identity and vehicle
1. Pending driver cannot go online or submit offers.
2. Driver cannot approve themselves or change review fields.
3. A driver with an expired licence or required document cannot start new work.
4. A pending/rejected/suspended/expired vehicle cannot be offered.
5. Vehicle registration and insurance evidence are linked to the exact vehicle.
6. Changing plate, colour, make, model or VIN invalidates approval and creates review history.
7. Driver cannot submit an offer using another driver's vehicle.
8. Passenger sees the exact approved vehicle bound to their booking.
9. Passenger cannot query another passenger's assigned vehicle details using a guessed booking ID.
10. A vehicle replacement cannot proceed without passenger approval and a new immutable identity snapshot.

### Conduct and reporting
11. Passenger can report driver; assigned driver can report passenger.
12. A non-participant cannot report against an unrelated booking.
13. Report creation creates a receipt and durable case event without claiming human acknowledgement.
14. A single report does not automatically permanently ban either party.
15. Both parties can provide a response through a protected channel.
16. Retaliation is reportable as a separate concern.
17. Serious restrictions have reason, expiry, audit history and appeal path.
18. Appeal is reviewed independently where feasible.

### Emergency and safe exit
19. Emergency screen provides the correct local emergency guidance and says not to wait for TIMOVO.
20. App does not claim it called emergency services unless an actual verified integration completed.
21. Passenger and driver can initiate an authorized in-progress safe exit.
22. Duplicate network retries do not create duplicate exits or incident cases.
23. Safe exit preserves required evidence and does not expose location/history to unrelated accounts.
24. Support status distinguishes report recorded from human acknowledgement.
25. iPhone Safari and Android Chrome are tested under weak connectivity and app background/reopen.

## 14. Implementation sequence and release gates

### Phase 0 — recovery and safety operations
- Recover original SQL for all applied migrations.
- Prove full database and Storage backup, checksums and isolated restore.
- Define the accountable safety lead, coverage, emergency guidance and case-handling playbook.
- Do not advertise safety response beyond actual staffed capability.

### Phase 1 — exact vehicle verification
- Add per-vehicle approval, expiry and immutable review history.
- Link vehicle documents to exact vehicle.
- Bind the selected vehicle to offers and bookings.
- Add immutable passenger-visible booking snapshot.
- Migrate legacy vehicles through a fair re-review process; do not auto-approve.

### Phase 2 — mutual conduct and reporting
- Publish and collect acknowledgement of the mutual conduct charter.
- Expand incident categories through an additive migration.
- Add durable case-event history and controlled evidence storage.
- Add report receipt and truthful acknowledgement/delivery states.

### Phase 3 — safety operations and appeals
- Implement urgent triage and in-progress safe exit.
- Add temporary restriction, response and appeal workflows.
- Add staff audit/access logs and support service-level reporting.
- Train and test primary/backup reviewers.

### Phase 4 — staged release
- Use synthetic accounts and trips in restored staging.
- Complete all acceptance tests.
- Conduct driver and passenger usability/safety testing.
- Review legal, privacy, insurance and transport requirements for each launch jurisdiction.
- Obtain explicit approval before any production migration or public launch.

**NO-GO for public dispatch** while exact vehicle approval/binding, truthful safety acknowledgement, in-progress safe exit and staffed escalation remain unresolved. Live payments remain separately NO-GO until payment integrity blockers are resolved.

## 15. Product decisions requiring approval

Do not silently decide:
- Which identity and vehicle evidence is required in each jurisdiction.
- Which vehicle classes and commercial insurance policies TIMOVO will accept.
- How to validate partner/rental authorization.
- Whether support will be staffed during limited hours or continuously.
- Response targets by incident severity.
- The exact safe-exit terminal status and fair fare treatment.
- Restriction durations and appeal deadlines.
- Evidence retention periods and legal-hold rules.
- When a replacement vehicle may be offered during an active trip.

## 16. Final standard

A TIMOVO driver must be able to work without being abused, threatened or treated as inferior. A TIMOVO passenger must be able to travel without fear, deception or unsafe vehicle substitution. Both must know the rules, be able to ask for help, report misconduct and receive fair treatment.

**Respect is mutual. Safety is enforceable. Vehicle identity is exact. Allegations are investigated fairly. Emergency promises are made only when TIMOVO can deliver them.**

This specification is documentation only. No production changes have been made.
