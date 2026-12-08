# TIMOVO Operations Command Centre — Staffing, Workflow and City Readiness Blueprint

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit synthesis and implementation blueprint — not implemented  
**Scope:** Nigeria-first controlled pilot; localization required for every additional jurisdiction  
**Change boundary:** Documentation only. No application code, database schema, user records, staff accounts, notifications, support contacts, provider settings, hosting, payments or deployments were changed.

---

## 1. Executive decision

TIMOVO needs an Operations Command Centre (OCC) that is a real operating capability, not merely an administrator screen. The OCC must coordinate active-trip safety, passenger support, driver support, city operations, disputes, service interruptions and technical incidents through named people, clear authority, reliable records and tested fallback arrangements.

The central operating promise is:

> A person can reach a clearly identified support path, understand whether a human has received their case, know who owns the next action, and receive a fair update — without TIMOVO pretending to provide a service it has not staffed.

**Public dispatch remains NO-GO** until the relevant city has verified emergency guidance, named primary and backup duty coverage for every published operating hour, a tested escalation channel, trained case handlers, secure case records, an independent appeal route and a demonstrated ability to pause dispatch safely.

This blueprint complements, and does not replace:
- `TIMOVO-OPERATIONS-COMMAND-CENTRE-AND-EMERGENCY-RESPONSE-SYSTEM-2026-12-08.md`
- `TIMOVO-DRIVER-PASSENGER-TRUST-SAFETY-FAIR-TREATMENT-AND-DISPUTE-RESOLUTION-PROGRAMME-2026-12-08.md`
- `TIMOVO-PRIVACY-DATA-PROTECTION-AND-DIGITAL-RIGHTS-PROGRAMME-2026-12-08.md`
- `TIMOVO-TECHNICAL-RELIABILITY-PERFORMANCE-AND-DISASTER-RECOVERY-PROGRAMME-2026-12-08.md`

## 2. Read-only baseline: what exists today

The review examined the development-branch `index.html`, relevant programme documents and Supabase metadata for the current project. No passenger/driver message bodies, personal records, evidence files or report contents were queried.

### 2.1 Confirmed product capabilities

- A trip participant can submit a safety/service report for a booking through `submit_trip_safety_report`.
- The current report categories include unsafe driving, harassment, identity mismatch, vehicle condition, payment dispute, property damage and other.
- The current report description is constrained to 10–2,000 characters.
- The report form displays a Nigeria emergency instruction and a `tel:112` link for immediate danger.
- The emergency screen explicitly says the link opens the phone dialler and TIMOVO does not contact emergency services or dispatch responders.
- An administrator dashboard checks membership in `admin_users`, lists driver verification documents, safety reports and service areas.
- The administrator report workflow can mark a report under review, resolved or dismissed and attach an internal note through `admin_review_trip_safety_report`.
- The current report screen says a reference is returned and that the team has been notified. This is an application message; it does not prove a human has opened, acknowledged or acted on the case.
- Trip participants can communicate through booking-scoped messages during eligible trip states.
- Notifications exist as an in-app data table. Their existence does not prove push/SMS delivery or a staffed response.
- Trip reviews support a 1–5 rating and optional comment, with participant and administrator read policies.

### 2.2 Confirmed database foundation

The current public schema includes:
- `trip_safety_reports`: booking, reporter, reported user, category, description, status, admin note, creation/review timestamps and reviewer.
- `trip_reviews`: booking, reviewer, reviewee, rating, comment and creation timestamp.
- `notifications`: recipient, optional booking, type, title, body, read timestamp and creation timestamp.
- `trip_messages`: booking, sender, body and creation timestamp.
- `bookings`: customer, assigned driver, trip details, status and lifecycle data.
- `profiles`, `drivers`, `driver_verification_documents`, `driver_locations` and `admin_users`.

RLS was enabled on the reviewed tables. The inspected policies showed:
- Safety reports can be read by the reporter and authorized administrators.
- Trip reviews can be read by the reviewer, reviewee and administrators.
- Notifications can be read and marked read by their recipient.
- Trip messages can be read by booking participants, with sending limited to participants in active trip states.
- Driver verification documents have driver-owned and administrator access policies.

### 2.3 Operational limitations — do not overstate current capability

The inspected implementation does not establish:
- A staffed OCC rota or 24/7 human response.
- A durable assignment queue with a named case owner and backup owner.
- Human acknowledgement timestamps and measurable time-to-first-human-response.
- Priority, severity, escalation deadline or overdue-case tracking in the safety report record.
- An append-only case event history or immutable staff action log for the full case lifecycle.
- A formal appeal submission/review workflow.
- A secure case evidence upload and chain-of-custody workflow.
- A complete support case taxonomy for all serious incident types.
- A confirmed push/SMS/email delivery and retry ledger.
- A tested independent contact channel when the app or database is unavailable.
- A city-by-city staffing and emergency partner readiness record.

The current administrator view is useful as an initial administrative surface, but it is not yet a complete command centre. Current report status values are open, under_review, resolved and dismissed. A resolved/dismissed status is not equivalent to a documented fair investigation, reasoned outcome, participant notification and appeal opportunity.

## 3. OCC mission and service boundaries

The OCC owns coordination, not the authority of public emergency responders, clinicians, courts, regulators or payment providers.

### 3.1 What the OCC is responsible for

1. Receive and route safety and service reports.
2. Identify immediate danger and guide users to appropriate local emergency services.
3. Assign a trained case owner and a backup.
4. Support drivers and passengers with equal dignity.
5. Coordinate temporary protective measures when risk justifies them.
6. Preserve relevant records lawfully and securely.
7. Investigate fairly, record reasons and communicate outcomes.
8. Manage appeals through a reviewer independent of the original decision.
9. Coordinate city-level service quality and operational readiness.
10. Detect platform-wide incidents and pause affected service safely.
11. Measure response quality and publish only service levels the operation can meet.

### 3.2 What the OCC must never claim without evidence

- That a human has read a report when only an automated receipt exists.
- That police, ambulance or another authority has been contacted when the user merely tapped a telephone link.
- That a driver, passenger or vehicle has been physically located based on a stale location marker.
- That an emergency responder is on the way unless the responder or verified dispatch channel confirms it.
- That a report is proven because it was submitted.
- That a case is resolved because an administrator changed a status.
- That support is 24/7 without a staffed and tested rota.

## 4. Operating model: one queue, distinct specialist lanes

The OCC should use one case identity and common audit standard, with separate queues and access controls.

| Queue | Owns | Primary owner |
|---|---|---|
| P0 immediate safety | Immediate threat, serious injury, medical emergency, credible imminent violence | Safety Duty Lead |
| P1 urgent safety | Harassment, threats, identity mismatch, dangerous conduct, safeguarding concern without confirmed immediate danger | Safety Case Handler |
| P2 trip/service disruption | Stranded user, no-show, vehicle mismatch, route/service failure, accessibility failure | Operations Agent |
| P3 ordinary support | Account, booking guidance, routine complaint, non-urgent feedback | Passenger or Driver Support |
| P4 platform/security | App outage, account takeover, privacy incident, location failure, suspicious access | Technical/Security On-call |
| FIN finance | Fare, payment, refund or payout reconciliation | Finance Reviewer |
| APPEALS | Review of a consequential decision by a different reviewer | Independent Appeals Reviewer |

A case may have linked sub-cases (for example, safety plus payment dispute), but one accountable lead must own the overall incident. A payment disagreement must never delay a response to a safety threat.

## 5. Severity and escalation matrix

Severity is based on current risk, not the user's status, job title, rating, revenue value or popularity. Reassess severity whenever new information arrives.

| Priority | Examples | First action | Proposed human acknowledgement target* | Escalation |
|---|---|---|---:|---|
| P0 | Immediate danger, serious injury, credible imminent threat, medical emergency | Tell user to contact local emergency services; alert duty lead through staffed channel | Immediate duty alert; target under 2 minutes only where a live rota exists | Safety Lead → Operations Director → verified local emergency pathway |
| P1 | Threats, harassment, sexual misconduct, stalking, identity/vehicle mismatch, serious unsafe driving | Human safety triage and protective plan | 10 minutes during staffed hours | Safety Lead → senior duty lead |
| P2 | Stranded person, trip disruption, vehicle condition, serious service failure | Establish safe status and assign recovery action | 30 minutes during staffed hours | City Coordinator → Duty Lead |
| P3 | Routine question, account issue, ordinary complaint | Queue and assign | 1 business day | Support Supervisor |
| P4 | Data/security incident, system outage, notification or location failure | Contain impact and preserve logs | Based on incident severity and on-call contract | Technical Lead → Security/Privacy Lead |

*These are internal planning targets, not present performance and not guaranteed emergency response times. They must be load-tested, staffed, measured and approved before publication. The user-facing interface must show actual support hours and the next available human window.

### 5.1 Escalation timers

For every priority, configure:
- Time to system receipt.
- Time to queue placement.
- Time to assignment.
- Time to human acknowledgement.
- Time to first protective action.
- Time to next user update.
- Time to resolution or formal review.
- Time to escalation when a target is missed.

An automated retry does not reset the original clock. Reassignment does not erase elapsed time. A shift change cannot leave a P0/P1 without an accepting owner.

## 6. Staffing and accountability

### 6.1 Minimum roles before a controlled pilot

**Accountable executive / Operations Director**
- Owns the operating budget, launch decision and city pause authority.
- Reviews serious incidents, systemic trends and unresolved risks.
- Ensures adequate insurance, legal advice and trained staffing.

**Safety Duty Lead**
- Leads P0/P1 response during the assigned shift.
- Has authority to request a temporary dispatch pause or protective restriction under approved policy.
- Ensures emergency guidance is appropriate and no unsupported promises are made.

**Safety Case Handler**
- Conducts neutral fact gathering.
- Maintains evidence access controls and case notes.
- Separates allegation, corroborated fact and finding.
- Does not decide an appeal on their own original decision.

**Passenger Support Agent**
- Handles passenger booking, trip and service concerns.
- Uses respectful, non-blaming language.
- Escalates safety signals immediately.

**Driver Support Agent**
- Handles driver trip, passenger misconduct, vehicle and operational concerns.
- Does not treat drivers as disposable or presume a driver is at fault.
- Escalates safety signals immediately.

**City Operations Coordinator**
- Verifies local operating zone, driver supply, service hours, partner readiness and safe pause.
- Coordinates local recovery without exposing private user details.

**Technical / Security On-call**
- Owns app, authentication, database, location, notification and security incidents.
- Preserves technical evidence and coordinates recovery.

**Privacy Lead**
- Advises on sensitive data access, disclosure, retention, user rights and breach response.

**Independent Appeals Reviewer**
- Reviews significant restrictions and case outcomes independently.
- Has access only to the records required for the appeal.

**Finance Reviewer**
- Handles fare and payment records, keeping financial disputes separate from safety findings.

### 6.2 Separation of duties

In a small pilot, a trained person may cover more than one non-conflicting role. However:
- No person investigates a complaint about their own conduct.
- No person approves their own appeal.
- The person accused of misconduct cannot access the reporter's confidential evidence.
- A staff member cannot silently edit or erase their own prior case action.
- High-risk restrictions require a second authorized approver unless immediate temporary action is necessary to protect people.
- Access to sensitive evidence is logged and reviewed.

### 6.3 Shift coverage and rota

For every published operating hour, the city must have:
- One named primary duty lead.
- One named backup who has accepted the shift.
- One trained safety case handler available for the severity level being advertised.
- A reachable technical escalation contact for critical platform incidents.
- A handover method and independent communications channel.

A rota is not valid merely because names appear in a spreadsheet. Each person must confirm availability, complete training and pass a contact test. If no primary or backup accepts the duty, the city must stop accepting new trips or reduce operating hours to the coverage actually available.

### 6.4 Shift handover checklist

Outgoing and incoming leads jointly review:
- All open P0/P1/P2 cases.
- Current risk and user-safe contact method.
- Named owner and backup.
- Last verified action and next deadline.
- Emergency-service contact status, if any, and how it was verified.
- Evidence preservation or legal hold.
- Active technical incidents and affected cities.
- Any driver/passenger temporary restrictions and review deadlines.
- Pending appeals and independent reviewer.
- City supply constraints and dispatch pause status.

Handover is complete only when the incoming owner explicitly accepts responsibility.

## 7. Case lifecycle and case ownership

Recommended durable lifecycle:

1. **Received** — system accepted the request; no human review implied.
2. **Queued** — placed in a priority lane.
3. **Assigned** — a named authorized owner accepted the case.
4. **Acknowledged** — a human reviewed the initial report and sent a truthful acknowledgement.
5. **Stabilizing** — immediate safety and service needs are being addressed.
6. **Investigating** — relevant records and participant responses are assessed.
7. **Action pending** — a documented action is awaiting completion.
8. **Outcome recorded** — reasoned finding and action are stored.
9. **Appeal requested** — appeal window is open or an appeal has been received.
10. **Appeal review** — independent review is underway.
11. **Closed** — outcome communicated and retention schedule applied.
12. **Reopened** — material new evidence or a valid reason requires renewed review.

Every state transition must record actor, timestamp, prior state, new state, reason code and relevant case-event reference. The event history must be append-only to ordinary application roles; corrections should be new events, not silent overwrites.

### 7.1 User-facing case card

Show only information appropriate to the viewer:
- Case reference.
- Category and priority where safe to disclose.
- Current status in plain language.
- Whether the receipt is automated or a human has acknowledged it.
- Last update timestamp.
- Next expected update window.
- Secure way to provide additional information.
- Appeal instructions and deadline after a decision.
- Emergency guidance when the case is urgent.

Do not reveal staff personal phone numbers, another participant's private information, internal risk signals or confidential evidence.

## 8. End-to-end workflows

### 8.1 Immediate danger (P0)

1. Put clear local emergency guidance at the top of the screen.
2. Encourage the user to move to a safer public place if doing so is safe; never instruct them to confront another person.
3. Tell the user whether the action opens a phone dialler or actually contacts a staffed service.
4. If a staffed TIMOVO channel exists, create a high-priority case and alert the current duty lead.
5. Ask only essential questions: immediate safety, location if the user chooses to share it, safe callback method and whether emergency services have been contacted.
6. Do not make a user remain in an unsafe trip to complete a report.
7. Do not delay local emergency services while collecting app evidence.
8. Record TIMOVO's actions and verified external contact outcomes separately.
9. Preserve only relevant records under the approved retention/legal-hold policy.
10. Provide a safe follow-up channel and support after the immediate risk has passed.

If the OCC is unstaffed, the app must say so plainly and provide verified local emergency guidance. It must not imply that a live operator is monitoring the screen.

### 8.2 P1 safety report

1. Accept the report from either trip participant.
2. Provide a reference and distinguish automated receipt from human acknowledgement.
3. Queue it for a trained safety handler.
4. Check immediate risk and whether temporary separation/no-contact or dispatch restrictions are needed.
5. Preserve relevant trip assignment, booking state and allowed communication metadata.
6. Invite the reported participant to respond through a safe channel, unless doing so would create a safety or legal risk.
7. Assess evidence neutrally.
8. Record a finding and reasons.
9. Notify parties separately without exposing confidential personal details.
10. Offer an independent appeal route.

### 8.3 Stranded passenger or driver (P2)

1. Confirm whether the person is physically safe.
2. Determine if the problem is vehicle breakdown, driver no-show, passenger no-show, unsafe pickup, route interruption or network failure.
3. Offer only recovery options actually available in that city and time window.
4. Do not promise a replacement vehicle until a verified driver accepts.
5. Separate any refund or fare dispute from safety assistance.
6. Escalate if the person is vulnerable, isolated or exposed to immediate risk.

### 8.4 Routine service complaint (P3)

1. Confirm receipt and case reference.
2. Identify the affected booking or account.
3. Assign the correct support lane.
4. Explain the next action and expected update.
5. Close only after a documented response or a reasoned no-further-action outcome.

### 8.5 Platform or privacy incident (P4)

1. Identify affected service, city, users and data categories.
2. Contain the incident without destroying relevant evidence.
3. Notify technical, security and privacy owners.
4. Use the approved incident and breach assessment process.
5. Coordinate regulatory/user notification where legally required.
6. Restore only after integrity and safety checks pass.
7. Publish a factual service notice without disclosing exploitable security details.

## 9. Driver and passenger support parity

TIMOVO's support language, service hours and escalation must apply to both sides.

**Driver protections**
- A driver can report threats, assault, harassment, passenger intimidation, fare evasion, property damage, unsafe passenger conduct and discrimination.
- A driver must be able to report without fearing automatic deactivation for raising a concern.
- A driver can request help when a passenger refuses to leave a vehicle or behaves dangerously.
- Driver support must explain a restriction, allow a response and provide an appeal.
- No staff member may disclose a driver's private contact or home information to a passenger.

**Passenger protections**
- A passenger can report dangerous driving, threats, harassment, unwanted contact, identity/vehicle mismatch, route deception, discrimination, extortion and unsafe vehicle conditions.
- A passenger must not be pressured to continue a trip or settle a complaint privately.
- A passenger can request an accessible support channel and safe contact method.
- Passenger personal and location data must not be disclosed to a driver outside the legitimate trip purpose.

**Mutual conduct**
- No violence, threats, intimidation, sexual harassment, discrimination, stalking, extortion, retaliation or deliberate property damage.
- No coercion to change the agreed fare outside the platform's rules.
- No dangerous driving or deliberate unsafe interference with a vehicle in motion.
- No misuse of contact details after the trip.
- No false report, evidence tampering or coordinated review manipulation.
- Staff must remain respectful, neutral and non-retaliatory toward both groups.

## 10. Case taxonomy and intake form

The current report categories are a useful base but do not cover every important scenario. Proposed controlled categories:

**Immediate safety**
- Immediate danger / threat of violence.
- Injury / medical emergency.
- Sexual harassment or assault.
- Threats, stalking or intimidation.
- Unsafe driving / dangerous passenger conduct.
- Driver or passenger identity mismatch.
- Vehicle mismatch / unsafe vehicle.
- Child or vulnerable-person safeguarding concern.

**Respect and fair treatment**
- Discrimination.
- Verbal abuse / harassment.
- Unwanted contact.
- Retaliation.
- Accessibility or reasonable accommodation failure.

**Trip and property**
- Stranded / trip interruption.
- Route deviation / pickup safety.
- Theft / lost property.
- Property damage.
- Passenger or driver no-show.
- Service quality.

**Commercial / platform**
- Fare disagreement.
- Payment/refund issue.
- Account misuse / impersonation.
- Privacy concern.
- App, location or communication failure.
- Other.

The intake screen should ask:
- Is anyone in immediate danger right now?
- Which booking or trip is involved?
- What happened, in the user's own words?
- When and where did it happen, to the extent the user knows and chooses to provide it?
- Is there a safe way to contact the reporter?
- Is the reported participant still nearby or assigned to an active trip?
- Is there evidence the user wants to submit through the approved secure flow?

Do not require an essay before showing emergency guidance. Avoid forcing the user to choose a legal label. Use plain-language descriptions and allow "not sure".

## 11. Evidence and privacy operating rules

Evidence handling must follow the privacy programme and local law.

### 11.1 Permitted sources, subject to lawful purpose

- Booking and driver assignment history.
- Vehicle details associated with the booking.
- Relevant trip status and event timestamps.
- Relevant trip messages, subject to authorization and retention rules.
- Location samples only where collected lawfully, necessary and available.
- User-submitted images or documents through a private, controlled upload path.
- Payment provider confirmation for a payment dispute.
- Independent witness information supplied voluntarily.

### 11.2 Evidence controls

- Store evidence in private storage, not public profile buckets.
- Use random object paths and short-lived signed access.
- Enforce file type, size and malware checks on the server side.
- Record who uploaded, viewed, exported or disclosed evidence.
- Preserve original files and calculate integrity hashes where appropriate.
- Restrict downloads to assigned roles and approved case purpose.
- Separate internal staff notes from user-visible messages.
- Never use public links for sensitive reports.
- Apply retention limits and legal holds with a named approver.
- Do not ask users to secretly record calls or video. Recording consent and admissibility vary by jurisdiction; get local legal review before enabling recording features.

### 11.3 No staff browsing

Staff may not search a person's trips, location history, messages or documents out of curiosity. Access must be case-linked, role-authorized, time-limited where possible and logged. Routine audit sampling should detect inappropriate access.

## 12. Technical architecture blueprint — preserve existing data

This is a target design, not a migration instruction. Preserve current users, bookings, reports, messages, reviews, driver records and verification data.

### 12.1 Reuse and extend

Keep `trip_safety_reports` as the existing report source of record until a reviewed migration plan proves a safe extension. Do not create a second disconnected complaint database.

Proposed additive entities, subject to schema review and explicit approval:
- `support_cases`: case reference, source report/booking, category, priority, queue, current state, assigned owner, backup owner, next update due, timestamps.
- `support_case_events`: append-only lifecycle events, actor, action, prior/new state, reason, timestamp and correlation ID.
- `support_case_messages`: controlled user-visible communication, separate from internal notes.
- `support_case_evidence`: private object reference, evidence type, uploader, checksum, received timestamp, retention class and legal-hold state.
- `support_case_assignments`: assignment history, accepting staff member, role and handover.
- `support_case_appeals`: appeal grounds, received time, independent reviewer, outcome and reasons.
- `staff_duty_rota`: city, coverage window, primary/backup, acceptance and escalation contact reference.
- `notification_delivery_attempts`: channel, provider reference, attempt status, timestamps and failure reason.
- `city_readiness_reviews`: service area, approved hours, emergency guidance verification, staff coverage, transport partner readiness, sign-offs and review expiry.

The design must determine whether these should be normalized tables, existing-table extensions or provider integrations. Do not add all entities blindly.

### 12.2 Security and authorization

- RLS on every exposed table.
- Explicit role and case assignment checks; authentication alone is not authorization.
- Do not rely on user-editable profile metadata for staff privileges.
- Keep privileged operations behind narrowly scoped server-side functions.
- Validate booking participation and case ownership server-side.
- Restrict reporter access to their own case view and permitted updates.
- Do not let the reported participant read the reporter's identity or evidence by default.
- Appeals access must be granted to a different authorized reviewer.
- Use security-invoker views where appropriate and audit any SECURITY DEFINER function.
- Prevent ordinary clients from deleting or rewriting event history.
- Separate staff roles: support, safety, appeals, privacy, finance, technical and city operations.
- Log staff reads of highly sensitive evidence as well as writes.
- Rate-limit report submission and detect abuse without blocking legitimate urgent reports.

### 12.3 Notifications and delivery truth

Maintain distinct states:
- queued internally;
- accepted by provider;
- delivered where the provider supports confirmation;
- opened/read where the channel supports it;
- human acknowledged;
- failed / retry scheduled;
- permanently undeliverable.

Do not describe an in-app database insert as a delivered push alert. Provide a secondary channel for P0/P1 only when it is staffed, consented/lawful and tested. Deduplicate retries and retain the original case deadline.

### 12.4 OCC dashboard

The dashboard should prioritize:
- Active P0/P1 cases and elapsed time.
- Unassigned and overdue cases.
- Current duty owner and backup acceptance.
- Cases awaiting user response.
- Cases awaiting independent appeal review.
- City dispatch pause state and reason.
- Active system incidents and degraded dependencies.
- Notification delivery failures.
- Staffing coverage for the current and next shift.
- Daily incident trend and repeat risk.

Avoid a leaderboard that rewards staff for closing cases quickly. Quality, fairness, user safety and correct escalation matter more than raw closure volume.

## 13. City readiness and controlled rollout

Each city is a separate operating unit. A service area must not be activated simply because it exists in `service_cities` or has drivers registered.

A city readiness file must include:
1. Exact operating zone and boundaries.
2. Approved days and hours.
3. Primary and backup OCC coverage for every open hour.
4. Verified local emergency guidance and legal review date.
5. Local transport, consumer, privacy, insurance and worker/contractor compliance review.
6. Driver identity, licence, vehicle and insurance verification requirements.
7. Passenger and driver support contact test.
8. Safe pickup/drop-off guidance.
9. Available recovery options for breakdowns and stranded users.
10. Network and app fallback plan.
11. City coordinator and escalation contacts.
12. Test bookings and safety tabletop results.
13. Dispatch pause authority and reactivation sign-off.
14. Review date and expiry.

**Expansion rule:** one city passes, operates within its approved hours, is reviewed using evidence, and only then becomes a template for the next city. Do not activate multiple cities merely to make the map look nationwide.

## 14. Service continuity and safe pause

The OCC must be able to reduce or stop new dispatch when:
- No duty lead or backup is available.
- The emergency guidance/contact path is invalid.
- A critical identity or vehicle verification failure is discovered.
- Live location or assignment integrity is materially unreliable.
- A serious security/privacy incident compromises user safety.
- The system cannot reliably tell a passenger which driver/vehicle is assigned.
- A city has insufficient verified driver supply or recovery support.
- A critical provider outage makes safe trip operation impossible.

A pause must:
- Stop new bookings/dispatch in the affected scope.
- Preserve active trip communication and emergency guidance where possible.
- Tell affected users truthfully what is unavailable.
- Give active trips a safe completion or assisted termination path.
- Avoid deleting bookings, reports, messages or payment records.
- Record who authorized the pause, when, why and what evidence permits reactivation.

## 15. Performance, quality and fairness metrics

Report by city, priority, passenger/driver cohort and channel, with privacy safeguards and small-sample suppression.

**Responsiveness**
- Median and 90th percentile time to human acknowledgement.
- P0/P1 alert-to-owner acceptance.
- Unassigned and overdue case rate.
- Missed shift handover count.
- User update timeliness.

**Safety**
- Safety reports per 1,000 completed trips, interpreted carefully (an increase can reflect improved reporting).
- Repeat incident patterns.
- Time to protective action.
- Emergency guidance accuracy.
- Cases where dispatch pause was required.
- Confirmed retaliation reports and corrective action.

**Fairness**
- Driver and passenger report access parity.
- Case outcome and appeal overturn rates by role and category.
- Median time to appeal decision.
- Temporary restriction duration and review timeliness.
- Evidence-access policy violations.
- Reports dismissed for insufficient evidence versus substantiated findings.

**Service**
- Stranded-user recovery success.
- No-show and vehicle mismatch rates.
- Contact channel failure rate.
- City operating-hour coverage.
- Customer/driver satisfaction after resolution, not merely after submission.

Do not use raw report counts to rank or punish drivers or passengers. Do not infer guilt from an allegation rate without context, exposure, trip volume and fair review.

## 16. Training and quality assurance

Before taking live cases, every staff member must pass:
- Respectful communication and de-escalation.
- Passenger and driver safety parity.
- Immediate danger and emergency-service boundaries.
- Child/vulnerable-person safeguarding basics with local expert review.
- Anti-discrimination and accessibility.
- Evidence privacy, access logging and retention.
- Neutral investigation and allegation-versus-finding discipline.
- Data breach and account compromise escalation.
- Safe dispatch pause and shift handover.
- Appeal independence and conflicts of interest.

Run tabletop exercises at least for:
1. Passenger reports dangerous driving while the trip is active.
2. Driver reports passenger threats or violence.
3. Identity or vehicle mismatch at pickup.
4. User is stranded after a breakdown at night.
5. Serious allegation with conflicting accounts.
6. False or retaliatory report.
7. Staff member is named in a complaint.
8. Sensitive evidence is accidentally exposed.
9. App/database outage during an active safety case.
10. No one accepts the duty shift.
11. Notification provider accepts but does not deliver.
12. A city must stop new dispatch while trips are active.

Each exercise must produce a written result, missed control, owner, due date and retest.

## 17. Management governance

**Daily during pilot**
- Review every P0/P1 and any overdue case.
- Check rota acceptance for the next operating period.
- Check service interruptions and city readiness.
- Verify that all open urgent cases have a current owner.

**Weekly**
- Review response-time distributions and missed targets.
- Review driver/passenger parity and appeal outcomes.
- Sample case notes and access logs.
- Review repeat incident patterns and city-level risks.
- Confirm training and rota completion.

**Monthly**
- Executive safety and fairness review.
- Privacy/security access review.
- Insurance/legal/regulatory change review.
- Capacity and cost review.
- Approve or reject any operating-hour or city expansion.

A serious incident review should focus on system learning, not blame. Preserve accountability where misconduct occurred, but examine whether product design, staffing, training, verification or escalation contributed.

## 18. Implementation roadmap — no production changes authorized

### Phase 0 — Governance and staffing
- Name executive owner, safety lead and privacy lead.
- Approve operating hours and funded rota.
- Verify local emergency and legal guidance.
- Define temporary restriction authority and independent appeals.
- Complete city readiness criteria.

### Phase 1 — Process rehearsal
- Create staff playbooks and training.
- Test existing report submission and administrator review in a safe test environment.
- Validate notification behavior end-to-end.
- Run all P0/P1 tabletop exercises.
- Test out-of-hours messaging and manual fallback.

### Phase 2 — Case integrity
- Design additive case assignment, event history, appeals and evidence records.
- Review RLS, role grants, privileged functions and storage controls.
- Create automated access and lifecycle tests.
- Verify migration/backup/restore plan before any schema change.

### Phase 3 — OCC interface and operations
- Build queue views by priority and role.
- Add assignment acceptance, timers, escalation and shift handover.
- Add human acknowledgement and truthful delivery status.
- Add secure case communication and independent appeal review.
- Load-test and security-test before pilot.

### Phase 4 — Closed pilot
- One approved city, limited zone, published hours and invited cohort.
- Named primary and backup staff.
- Daily incident review and weekly executive review.
- Explicit stop criteria and pause authority.
- No expansion until evidence meets approved thresholds.

### Phase 5 — Measured expansion
- Audit outcomes and participant experience.
- Fix systemic issues.
- Revalidate legal and emergency requirements.
- Approve one additional city at a time.

## 19. Mandatory go/no-go checklist

A city is **NO-GO** if any critical item is missing:

- [ ] Named accountable executive and safety duty lead.
- [ ] Primary and backup accepted rota for every published operating hour.
- [ ] Verified local emergency guidance and reviewed user-facing wording.
- [ ] Working support channels tested from both driver and passenger devices.
- [ ] Truthful distinction between automated receipt and human acknowledgement.
- [ ] Trained safety handlers and independent appeal reviewer.
- [ ] Fair conduct, investigation, restriction and appeal policies approved.
- [ ] Secure case access, evidence storage and staff audit controls tested.
- [ ] P0/P1 escalation and out-of-hours fallback rehearsed.
- [ ] Dispatch pause and safe active-trip handling tested.
- [ ] Privacy, legal, insurance and city operations sign-offs.
- [ ] Backup and restoration evidence for the systems required to operate safely.
- [ ] No unresolved critical security or data-integrity defect.
- [ ] Named person authorized to sign the city launch decision.

A green dashboard, a populated city row or an administrator account is not evidence that these conditions are met.

## 20. Decisions required before implementation

1. What exact days and hours can the first city genuinely staff?
2. Who is the accountable safety duty lead and named backup?
3. Which independent communication channel can be monitored during an app outage?
4. What staffing budget supports the proposed response targets?
5. Who can authorize an emergency temporary restriction and a city dispatch pause?
6. Who is independent enough to review an appeal?
7. Which secure evidence channel and retention schedule are approved?
8. Which local legal, insurance and emergency-service requirements must be signed off?
9. Which city is the first controlled pilot, and what exact zone is in scope?

These are governance decisions, not permission to change production.

## 21. Final operating standard

TIMOVO should earn trust through reliable action, not slogans.

A passenger must be able to ask for help without being dismissed. A driver must be able to ask for help without being treated as disposable. Every serious report must have an accountable owner, every consequential decision must have reasons, and every appeal must be heard independently.

**No unstaffed safety promise. No hidden case closure. No automatic guilt. No retaliation. No public dispatch without proven city readiness.**

**Implementation status:** Documentation only. Existing user accounts, bookings, reports, messages, reviews, driver verification, database schema, storage, payments, infrastructure and deployments remain unchanged.
