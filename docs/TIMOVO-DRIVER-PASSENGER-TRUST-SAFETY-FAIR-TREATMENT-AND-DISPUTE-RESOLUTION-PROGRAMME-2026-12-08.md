# TIMOVO Driver and Passenger Trust, Safety, Fair Treatment and Dispute Resolution Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit findings plus product, policy and engineering programme  
**Production status:** No application code, database, account, evidence, policy, payment, infrastructure or deployment changes  
**Core standard:** Equal dignity. Safe journeys. Fair process. No retaliation.

---

## 1. Executive direction

TIMOVO must protect passengers without treating drivers as disposable labour, and protect drivers without dismissing passenger safety. A passenger should never fear a driver. A driver should never fear a passenger.

This programme establishes one reciprocal standard for every ride and delivery interaction:

- No violence, threats, intimidation, harassment, sexual harassment, discrimination, coercion, extortion or retaliation.
- No dangerous driving, deliberate route deception, identity or vehicle substitution, or pressure to break the law.
- No passenger abuse, assault, property damage, fare evasion or deliberate interference with safe driving.
- No driver misuse of passenger contact details, unwanted contact after a trip, or disclosure of trip or personal information.
- Every report is treated as an allegation until fairly assessed.
- Immediate danger is handled differently from ordinary service, fare or payment disputes.
- Serious restrictions must be reasoned, proportionate, reviewable and appealable.
- TIMOVO must never claim a person has been contacted, a report investigated, emergency services dispatched or a case resolved unless the relevant event is actually verified.

This is a programme and specification, not an assertion that all proposed features currently exist.

## 2. Read-only audit scope and confirmed baseline

The review covered the feature-branch `index.html`, existing safety/conduct/emergency/privacy/support/reputation documents, public-schema metadata, relevant RLS policies and the definitions of the safety-report and review RPCs. No individual report, review, message, account or trip record was read.

### 2.1 Existing safety-report foundation

The live schema contains `trip_safety_reports` with:
- Report ID, booking ID, reporter ID and reported-user ID.
- Category and free-text description.
- Status, administrator note, created/reviewed timestamps and reviewer ID.
- Status values: `open`, `under_review`, `resolved`, `dismissed`.
- RLS enabled.

The current `submit_trip_safety_report` SECURITY DEFINER RPC:
- Requires an authenticated user.
- Checks that the booking exists.
- Determines the reported participant from the booking; the caller cannot choose an arbitrary reported account.
- Permits only the booking passenger or assigned driver to report the other participant.
- Allow-lists the current categories and enforces a 10–2,000 character description.
- Inserts the report and returns its reference.

The current report categories are:
- Unsafe driving.
- Harassment or threatening behaviour.
- Driver/passenger identity mismatch.
- Unsafe vehicle condition.
- Payment dispute.
- Property damage.
- Other trip-related issue.

The current SELECT policies allow the reporter to view their own reports and administrators listed in `admin_users` to view reports. The targeted policy inventory showed no ordinary authenticated-user INSERT/UPDATE policy; submission and review are routed through privileged database functions.

An AFTER INSERT trigger creates in-app notifications for the reporter and every configured administrator. The reporter notification currently says TIMOVO has received the report and the team will review it. The administrator notification creates an in-app alert with the report reference.

**Important distinction:** notification-row creation is verified by the trigger definition. Delivery to a person's device, human acknowledgement, active monitoring, investigation start and response time are not proven by that event.

### 2.2 Existing administration workflow

The feature-branch admin screen:
- Checks that the signed-in account is in `admin_users`.
- Lists up to 100 safety reports.
- Displays report and booking IDs, reporter and reported-account IDs, category, description, status and optional admin note.
- Offers status changes to `under_review`, `resolved` or `dismissed`.
- Calls `admin_review_trip_safety_report` for those changes.

The review RPC verifies administrator membership, validates the new status and note length, and updates the report's current status, note, reviewer and review timestamp. It sends the reporter an in-app status notification.

The current record stores the latest status and note. No append-only history of every case event, status change, evidence access, decision rationale or appeal outcome was established in this targeted review. Updating a report can overwrite the previous status/note.

The admin screen displays direct account identifiers and the report narrative. This is useful for a restricted queue, but future access must be logged and limited to trained case handlers with a legitimate need to know.

### 2.3 Existing emergency guidance

The current frontend includes an Emergency Assistance panel and a `tel:112` action. Its explanatory text correctly states that the action opens the phone dialler and TIMOVO does not contact emergency services or dispatch responders.

This is emergency-call guidance, not an emergency-response centre. Local emergency-number availability, mobile-network access, dispatch coverage and response times must be validated for each operating jurisdiction. The app must never imply that pressing the call link alerts TIMOVO or guarantees that emergency responders will arrive.

### 2.4 Existing reviews and reputation

The current `trip_reviews` system supports a 1–5 star review and optional comment for a completed trip. The database determines the other participant from the booking and prevents a participant from reviewing an unrelated account. Both passenger and driver review flows exist.

A star rating is not a safety investigation. A low rating does not prove abuse; a high rating does not excuse misconduct. Safety reports must remain separate from reputation and rewards.

### 2.5 Other relevant existing controls

- Trip messages are booking-scoped and restricted to participants; message insertion is limited to active assigned-trip states.
- Driver location is associated with a booking and participant access is policy-scoped.
- Driver verification documents are in a private storage bucket with owner/admin access patterns.
- The existing privacy programme identifies sensitive location, messaging, safety-report and review information, and the need for purpose limitation, retention rules and access control.

These controls are useful foundations, not proof that every proposed safety capability is complete.

## 3. Gap register: what is not yet established

The following were not demonstrated in the reviewed implementation:

1. A complete mutual conduct acknowledgement for both passenger and driver.
2. A full set of report categories for violence, sexual misconduct, discrimination, threats, intimidation, coercion, theft, retaliation and other serious incidents.
3. A short emergency-first reporting path that does not require a long narrative before showing emergency guidance.
4. A staffed safety rota, human acknowledgement, verified response SLA or on-call escalation.
5. A secure evidence upload workflow with type/size validation, access logs, retention and deletion controls.
6. An append-only case-event and decision history.
7. Structured allegation notice, reported-party response, investigation outcome and appeal workflow.
8. A temporary account restriction model with scope, reason, start/end time, reviewer and expiry.
9. A separate reviewer for serious appeals and sanctions.
10. A reliable user-facing case status timeline and safe contact preference.
11. A documented anti-retaliation and confidential reporter-protection process.
12. A tested in-trip safe-exit, emergency stop and post-trip check-in workflow.
13. A published distinction between automated acknowledgement, in-app alert creation and actual human response.
14. A jurisdiction-by-jurisdiction legal, emergency-service and safeguarding procedure.

A report should not automatically ban a person. The absence of a full enforcement model must not be disguised by changing a report to “resolved”.

## 4. Mutual conduct charter

The following rules apply equally to every TIMOVO user, regardless of role, rating, spending, trip frequency, status or location. A role-specific rule may apply only where it reflects a genuine safety or legal duty.

### 4.1 Drivers must

- Treat every passenger with dignity, patience and professional respect.
- Drive carefully, obey traffic and licensing rules, and never race, intimidate, threaten or drive aggressively.
- Use only the approved driver identity and exact approved vehicle bound to the booking.
- Never substitute a vehicle or driver without the controlled verification and passenger-consent process.
- Never discriminate, harass, sexually harass, assault, threaten, intimidate, extort or retaliate against a passenger.
- Never request or use passenger contact, location or identity data for a purpose unrelated to the trip, safety or lawful support.
- Never pursue unwanted contact after the trip or publish passenger details, images or trip information.
- Keep the vehicle safe and roadworthy; disclose material defects and stop operating an unsafe vehicle.
- Communicate delays, route changes, pickup issues and cancellation reasons honestly.
- Never pressure a passenger to pay outside the agreed process or to give a particular rating.
- Never accept a trip when unfit, impaired, exhausted to an unsafe degree or unable to complete it safely.
- Respect lawful accessibility needs and make reasonable accommodations where practicable and legally required.

### 4.2 Passengers must

- Treat drivers with dignity and professional respect.
- Never threaten, intimidate, harass, sexually harass, assault, discriminate against, extort or retaliate against a driver.
- Never damage, seize or interfere with the driver's vehicle, phone or property.
- Never distract the driver, obstruct safe vehicle control or pressure the driver to speed, break traffic rules or take an unsafe route.
- Provide accurate pickup, destination and contact details necessary for the trip.
- Follow reasonable safety instructions, including seat-belt and safe pickup/drop-off requirements.
- Pay the accepted fare through the displayed, approved payment process.
- Never demand a free trip, threaten a false complaint or demand a five-star rating.
- Never publish the driver's private information, vehicle location after the trip or personal contact details.
- Respect the driver's right to decline or safely end an unsafe interaction through a defined process.

### 4.3 Prohibited conduct for everyone

Examples include:
- Physical violence, attempted violence, threats of violence or credible intimidation.
- Sexual harassment, unwanted touching, sexual coercion or stalking.
- Hate speech, discriminatory insults, targeted harassment or degrading treatment.
- Threats to expose, dox, blackmail, extort or retaliate against a reporter.
- Deliberate false reporting, fabricated evidence, collusive complaints or report threats used to obtain money or services.
- Theft, vandalism, property damage, fare fraud or payment coercion.
- Impersonation, account sharing, identity mismatch or unauthorised driver/vehicle substitution.
- Deliberate route deception, kidnapping-related conduct, unlawful confinement or preventing a person from leaving a vehicle when safe and lawful to do so.
- Sharing private trip information, photos, recordings or contact details without a lawful basis or valid consent.
- Retaliatory ratings, threats to lower ratings, review manipulation or coordinated abuse of the reporting system.

A user may decline a trip or end an unsafe interaction without being penalised for refusing an unlawful or dangerous demand. A safe-exit process must distinguish a genuine safety refusal from ordinary service abandonment.

## 5. Report taxonomy and intake design

The report form should offer clear categories without requiring users to know legal terminology.

### 5.1 Recommended report categories

- Immediate danger or emergency.
- Physical violence or threat.
- Sexual harassment or sexual misconduct.
- Harassment, intimidation or abusive behaviour.
- Discrimination or hate-based conduct.
- Unsafe driving or dangerous passenger interference.
- Driver or passenger identity mismatch.
- Vehicle mismatch, unsafe condition or unapproved substitution.
- Route deviation, coercion or refusal to allow safe exit.
- Theft, lost property or property damage.
- Payment, fare or extortion dispute.
- Privacy breach, stalking or unwanted post-trip contact.
- Retaliation, false report or review manipulation.
- Accessibility or accommodation concern.
- Other.

The form must ask whether anyone is in immediate danger before asking for a long description. Emergency guidance must be visible immediately. A person must not be required to upload evidence or finish a lengthy form before being told how to seek urgent help.

### 5.2 Minimum report data

Capture only what is necessary:
- Related booking ID, if one exists.
- Reporter identity from the authenticated session.
- Reported participant determined by trusted server logic.
- Category, incident description and incident time if known.
- Whether immediate danger or medical help is involved.
- Safe contact preference and whether it is safe to send a notification.
- Optional evidence references only after private evidence storage is implemented.
- Creation and case-event timestamps.

Do not let a browser submit an arbitrary reported-user ID. Do not expose reports to the other participant through ordinary user-facing queries. Do not ask for passwords, one-time codes, full card details or unrelated sensitive information.

### 5.3 Two-sided access

The same reporting rights and protection must apply whether the reporter is a passenger or driver. The reporter must not need the other party's permission. A report may be made after the trip. A person who cannot access their account should have a safe alternative support route once human support exists.

## 6. Emergency response and safe exit

### 6.1 Immediate danger

For active violence, credible imminent threat, medical emergency, dangerous driving or other immediate danger:
1. Display local emergency-service guidance immediately.
2. Tell the person not to wait for TIMOVO if they need urgent help.
3. Offer a direct phone action only after validating the correct local emergency number and device behaviour.
4. Where safe, advise moving to a public, staffed or otherwise safer location and seeking help from trusted nearby people.
5. Do not instruct a person to confront, restrain or pursue another person.
6. Preserve relevant trip and case records under the approved legal/privacy process.
7. Route an alert to a genuinely staffed TIMOVO safety duty channel only if such a channel is operating and its acknowledgement is measurable.

Nigeria's current frontend uses 112 as the emergency-call action. This document does not certify nationwide network reachability or emergency-service response. Before activation in any city, validate the emergency number, carrier behaviour, local escalation contacts and the exact user-facing instructions. For every future country, configure and test jurisdiction-specific guidance.

### 6.2 Honest emergency UX

Use three distinct states:
- **Emergency call option opened:** the app opened the device dialler; it does not prove a call connected.
- **Report recorded / admin alert created:** the database accepted the report and created an in-app notification row; it does not prove a human saw it.
- **Human acknowledged:** a named authorised operator explicitly accepted responsibility for the case and the system recorded the acknowledgement time.

Never display “help is on the way”, “police contacted”, “TIMOVO is monitoring your trip” or “a safety agent is responding” unless the system has verified that exact event.

### 6.3 Safe-exit design

A future active-trip safety control should:
- Be reachable quickly without navigating away from the trip.
- Offer emergency call guidance, report incident, contact support (only if staffed), and safe trip-end/escalation options.
- Avoid a conspicuous action that could increase danger if another person is watching the screen; test discreet UX with safety experts and users.
- Record the user's chosen action and trip event without falsely asserting the person's physical safety.
- Prevent an unsafe forced continuation. A driver or passenger may request a safe stop where legally and physically possible.
- Define who can terminate or pause the trip and how payment, driver availability, location sharing and passenger protection behave.
- Not allow either party to use emergency controls to trap, threaten or punish the other.
- Keep location access limited to the active trip and approved safety purposes.

Do not deploy a one-tap safety feature until its backend, staffing, failure states, privacy impact, false-trigger handling and real-device tests are complete.

## 7. Triage, ownership and response service

### 7.1 Priority levels

| Priority | Example | Required handling |
|---|---|---|
| P0 — Immediate danger | Active threat, violence, serious medical emergency, credible imminent harm | Emergency-service guidance immediately; human duty escalation only if genuinely staffed; preserve relevant records |
| P1 — Urgent safety | Recent threat, sexual harassment, identity mismatch, serious intimidation, unsafe vehicle | Prompt trained human triage, safety plan and proportionate interim controls |
| P2 — Significant incident | Property damage, theft allegation, serious route or service misconduct without immediate danger | Assigned case owner, evidence review, updates and clear decision |
| P3 — Standard complaint | Fare disagreement, cancellation, lost item without immediate risk | Normal support workflow and transparent progress |
| P4 — Account/help | Login, profile, document or general product question | Standard support/self-service route |

Priority is determined by potential harm and urgency, not by whether the reporter is a driver or passenger, their rating, spending or popularity.

### 7.2 Staffing prerequisites

Before public ride operations:
- Name a safety owner accountable for policy and escalation.
- Define staffed coverage hours and the service areas covered.
- Define a duty rota, backup owner, escalation contact and handover.
- Train staff on trauma-informed communication, impartiality, privacy, evidence preservation, anti-discrimination, emergency referral and de-escalation.
- Use least-privilege access and individual staff accounts; prohibit shared administrator credentials.
- Record case assignment, acknowledgement, access and handover.
- Publish truthful service hours and expected response windows only after they are staffed and measured.
- Have a documented out-of-hours message that clearly directs emergencies to local emergency services.

Proposed internal targets may be piloted and measured, but they are not current guarantees:
- P0: emergency guidance immediate; human response only where duty coverage exists.
- P1: target human acknowledgement within 15 minutes during declared staffed coverage.
- P2: target acknowledgement within 4 operating hours.
- P3/P4: target acknowledgement within 1 business day.

Do not publish these targets as guarantees until staffing, alert delivery, escalation and performance reporting are tested. An in-app notification alone does not satisfy the target.

## 8. Fair investigation and decision-making

### 8.1 The allegation is not the finding

Every case must distinguish:
- Report received.
- Risk triage completed.
- Investigation opened.
- Evidence reviewed.
- Reported party response requested/received or not safely possible.
- Finding reached.
- Restriction or other action applied.
- Appeal submitted and decided.
- Case closed.

Never describe an unverified allegation as fact. Do not expose the reporter's identity or private details to the reported person unless legally required and safety-reviewed.

### 8.2 Investigation steps

1. **Preserve:** assign a case reference and preserve relevant permitted records.
2. **Triage:** assess urgency, risk of further harm, retaliation risk and safeguarding needs.
3. **Conflict check:** ensure the case handler has no personal or financial conflict.
4. **Notice:** where safe and lawful, tell the reported participant the substance of the allegation and the process.
5. **Response:** provide a reasonable opportunity to respond and submit relevant information.
6. **Review:** assess both accounts, trip timeline, verified identity/vehicle data, relevant app events and lawful evidence.
7. **Findings:** record one of the defined outcomes and a reasoned rationale.
8. **Action:** apply proportionate action consistent with the evidence, risk and policy.
9. **Notify:** provide each party a safe, privacy-respecting outcome notice.
10. **Appeal:** offer the published appeal path for eligible decisions.
11. **Close:** record closure, retention category and any follow-up action.

If immediate protection is necessary, a temporary restriction may be applied before a full investigation, but it must be labelled interim, narrowly scoped, time-limited, reviewed promptly and not treated as proof of guilt.

### 8.3 Decision outcomes

Use explicit outcomes:
- Substantiated policy breach.
- Partially substantiated.
- Not substantiated on available evidence.
- Inconclusive / insufficient evidence.
- Duplicate or out of scope.
- Referred to emergency services or an appropriate authority where lawful and necessary.

“Not substantiated” does not automatically mean the reporter lied. A deliberately fabricated report requires separate evidence and a separate finding.

### 8.4 Proportionate actions

Depending on severity, evidence, recurrence and risk:
- Education or a clear conduct warning.
- Required policy refresher before further bookings.
- Temporary feature limitation.
- Temporary booking restriction.
- Temporary driver dispatch suspension or passenger booking restriction.
- Vehicle-specific hold where the risk concerns the vehicle.
- Permanent account removal for substantiated serious or repeated breaches, subject to fair process and applicable law.
- Referral to emergency services or competent authorities where required or appropriate.

Do not use a single unverified report as an automatic permanent ban. Do not allow a high rating, large spending history or commercial relationship to shield a person from a substantiated safety breach.

## 9. Temporary restrictions, notice and appeals

### 9.1 Restriction record

A future enforcement model should store:
- Account subject and restriction scope.
- Case reference and policy reason code.
- Whether the action is interim or final.
- Start time, expiry time and next review deadline.
- Decision maker and approving reviewer where required.
- Evidence/reason reference, not unrestricted copies of sensitive evidence.
- User notice status and safe contact method.
- Appeal eligibility, deadline, submission and outcome.
- Reinstatement or extension rationale.

Use separate states for warning, limited feature restriction, temporary suspension and permanent removal. Driver dispatch eligibility and passenger booking access may require different scopes. Do not disable unrelated account functions without a reason.

### 9.2 Appeal rights

The affected person should receive:
- The decision and effective date.
- A plain-language policy reason.
- The duration and scope of the restriction.
- A safe way to respond or appeal.
- The appeal deadline and expected process.
- An explanation of any information that cannot be disclosed for safety, privacy or legal reasons.

Serious suspensions and permanent removals should be reviewed by a person other than the original decision maker wherever operationally possible. An appeal must not be decided solely by an automated score. A restriction should not silently renew; extensions require a documented fresh review.

### 9.3 Anti-retaliation

Prohibit:
- Threatening or contacting a reporter to withdraw a complaint.
- Seeking to identify a confidential reporter.
- Retaliatory ratings, account reports or off-platform harassment.
- Staff leaking case details or using case access for personal reasons.

Treat credible retaliation as a separate safety case. Notify the reporter safely and avoid notifications that could expose them to danger.

## 10. Evidence, privacy and chain of custody

### 10.1 Evidence sources

Potential sources, subject to lawful access and purpose limitation:
- Report narrative and user-submitted files.
- Booking and trip status timestamps.
- Driver/vehicle identity snapshot and approved-vehicle record.
- Relevant trip location records during the authorised retention period.
- Relevant in-app messages and notifications.
- Payment transaction reference/status where the dispute concerns payment.
- User-provided witness details where necessary and voluntarily supplied.
- Authorised authority requests handled through a documented legal process.

Do not assume TIMOVO can access phone calls, private device content, CCTV, microphone recordings or external app data.

### 10.2 Private evidence upload

Before enabling evidence attachments:
- Use a dedicated private bucket, not public profile-photo storage.
- Validate MIME type, extension, file signature where feasible, size and upload authorisation server-side.
- Use random object names and prevent path traversal or cross-account overwrite.
- Link each object to one case and uploader.
- Grant access only to the reporter (as appropriate) and authorised case handlers.
- Use short-lived signed URLs; never expose permanent public links.
- Log every staff view, download, export, deletion and permission change.
- Malware-scan and quarantine uploads where technically supported.
- Set retention, legal hold and deletion rules before launch.
- Do not require evidence to submit a report.

### 10.3 Audio/video and call recording

Do not secretly record calls or video by default. Any future recording or in-app call capture requires jurisdiction-specific legal review, explicit consent where required, clear recording indicators, purpose limitation, access controls, retention limits and a safe alternative for people who decline. A call feature is not evidence capture unless the product explicitly and lawfully implements it.

### 10.4 Retention and deletion

Create a data schedule by record type and legal purpose. Keep only what is necessary for safety, disputes, legal obligations and legitimate appeals. Separate routine trip telemetry from evidence under a documented case hold. Apply deletion/anonymisation after expiry unless a lawful hold applies. Do not invent a universal retention duration before local legal review.

## 11. Ratings and dispute separation

Keep four concepts separate:
1. Identity and vehicle eligibility.
2. Service reputation based on verified completed trips.
3. Safety and conduct case findings.
4. Ordinary service, fare and payment disputes.

Rules:
- A star rating is not proof of misconduct.
- A report is not a rating.
- A safety case must not be decided by average rating.
- A person must not be forced to rate to report an incident.
- Do not reveal a review as leverage during an open safety case.
- Detect and investigate rating threats, collusion and retaliation without assuming that every low rating is abusive.
- Provide a fair route to challenge demonstrably abusive or privacy-violating review content.
- Do not disclose confidential safety case details in a public profile or review reply.

## 12. Database and application architecture requirements

The current `trip_safety_reports` table and RPC are a useful starting point and should be preserved. Do not replace or delete existing reports.

A future, separately reviewed design should consider:

### 12.1 Append-only case events

A case-event table should record:
- Case ID, event type, actor, timestamp and safe metadata.
- Previous and next state where relevant.
- Decision reason code and linked evidence reference.
- Whether the event is user-visible or internal.
- Idempotency/correlation key for retried operations.

Case events should be append-only for ordinary application roles. Corrections should be new events, not silent edits to history.

### 12.2 Case responses and appeals

Separate tables or equivalent protected structures should represent:
- Reported-party response.
- Reporter follow-up.
- Appeal submission and attachments.
- Appeal assignment, reviewer and outcome.
- User notice and acknowledgement delivery state.

Never put private response text in ordinary trip chat or public profile data.

### 12.3 Enforcement and audit

A restricted enforcement record should capture scope, status, reason, duration, actor, reviewer, expiry and appeal state. A separate access audit should record who viewed sensitive case material and why. Enforce server-side authorisation; hiding admin buttons in the browser is not access control.

### 12.4 RPC and RLS safeguards

- Keep report submission participant-scoped and derive identities from the booking.
- Keep admin review authorization server-side.
- Keep SECURITY DEFINER functions on a fixed safe search_path and schema-qualified object references.
- Restrict EXECUTE grants to intended roles.
- Require both USING and WITH CHECK for applicable UPDATE policies.
- Avoid broad authenticated access to report narratives or evidence.
- Ensure user-facing case reads are scoped to the correct party and redact internal notes.
- Test anon, passenger, assigned driver, unrelated authenticated user, administrator and service role.
- Never let a client directly set a report finding, restriction, reviewer or appeal outcome.

## 13. Fairness, accessibility and safeguarding

- Apply the same core rules to drivers and passengers.
- Use plain language and support relevant local languages as the service expands.
- Provide accessible controls, readable text and alternatives to voice-only support.
- Do not assume a person can safely speak, type a long narrative or upload a file while in danger.
- Consider disability accommodations and lawful assistance animals in each jurisdiction.
- Do not tolerate discrimination based on protected characteristics under applicable law.
- Do not require a person to disclose unnecessary medical, religious, ethnic or other sensitive information to report misconduct.
- Create a separate safeguarding procedure for incidents involving children or vulnerable persons, based on local law and trained specialist guidance.
- Never ask an untrained driver or passenger to investigate, confront or mediate a serious safety allegation.
- Use trauma-informed language and avoid blaming questions.

## 14. Operational metrics and governance

Measure service quality without turning raw report counts into a guilt score.

Recommended metrics:
- Reports by category, city, service type and priority.
- Percentage acknowledged by a human within declared coverage.
- Time to first human acknowledgement and time to outcome.
- Open-case age and overdue cases.
- Interim restrictions, duration, review timeliness and expiry compliance.
- Appeals filed, upheld, partially upheld and rejected.
- Reversal and reinstatement rates.
- Repeat substantiated breaches, carefully contextualised.
- Reporter and reported-party experience after case closure.
- Evidence access anomalies and unauthorised access incidents.
- Emergency-call action usage as a product event only, not proof of a connected call or emergency outcome.
- Notification creation, delivery, acknowledgement and case ownership as separate measures.

Do not rank drivers or passengers as dangerous based only on raw allegation counts. Review for false positives, retaliation, city/language/accessibility disparities and investigator inconsistency. Use de-identified aggregate reporting where possible.

## 15. Risk register

| Risk | Current position | Required control |
|---|---|---|
| Report mistaken for proof | Report status exists; no full finding taxonomy | Separate allegation, investigation and finding |
| Human response implied by notification | Trigger creates in-app notification rows | Track delivery and human acknowledgement separately |
| No complete appeal path | No appeal workflow established | Independent, time-bounded appeal process |
| Mutable review history | Latest status/note are overwritten | Append-only case events and access logs |
| Evidence leakage | No dedicated case-evidence workflow established | Private bucket, least privilege, signed access and retention |
| Retaliation | No full anti-retaliation workflow established | Safe notices, confidential reporting and separate retaliation case |
| Emergency feature misunderstood | Dialler action exists; no TIMOVO dispatch | Honest copy and tested local emergency guidance |
| Biased enforcement | No complete investigation framework | Consistent triage, evidence review, reasoned decisions and fairness audits |
| Admin misuse | Admin-only report view exists | Staff roles, MFA/step-up, access logs and training |
| Unsafe city launch | No proven staffed safety rota | City-level staffing and go/no-go gate |

## 16. Delivery roadmap and launch gates

### Phase A — Policy and operating readiness (P0)

- Approve the mutual conduct charter.
- Publish clear report categories and emergency-first wording.
- Define city-specific emergency guidance.
- Appoint accountable safety owner and duty coverage.
- Train case handlers and approve escalation runbooks.
- Define response promises that match actual staffing.
- Review privacy, data protection, employment/contractor, transport, safeguarding and consumer obligations with qualified local counsel.

### Phase B — Case integrity (P0)

- Design append-only case events and audit logging.
- Define structured findings and proportionate enforcement.
- Define temporary restrictions, notice and expiry.
- Build response and appeal workflows.
- Add notification delivery and human acknowledgement states.
- Add safe reporter contact preferences and anti-retaliation controls.
- Complete threat modelling and role-by-role RLS/RPC tests.

### Phase C — Evidence and user experience (P1)

- Implement private evidence upload and retention.
- Add accessible, low-friction reporting for both roles.
- Add safe-exit workflow and trip-linked emergency UX.
- Add case timeline and privacy-safe status notices.
- Test offline, poor network, low battery and shared-device scenarios.
- Test the emergency flow on supported iOS and Android devices.

### Phase D — Controlled pilot

- Pilot only in a city with trained human coverage.
- Use test accounts and synthetic incidents before real public operations.
- Run passenger-to-driver and driver-to-passenger scenarios.
- Run urgent and non-urgent scenarios, false reports, duplicate reports, retaliation, appeals and privacy access tests.
- Review outcomes and fairness with independent oversight.
- Expand only after measured response and audit controls meet approved thresholds.

### Mandatory go/no-go conditions

Do not enable public dispatch in a city unless:
1. Local emergency guidance has been validated.
2. Safety duty coverage and backup ownership are real and published accurately.
3. Mutual conduct rules are visible and acknowledged.
4. Reports can be submitted by either party and remain private to authorised users.
5. Case status, investigation findings and appeals are distinct.
6. Interim restrictions are time-limited and audited.
7. Evidence storage and access are privacy-reviewed before attachments are enabled.
8. Driver identity and exact assigned vehicle are verified before pickup.
9. Emergency and safe-exit flows pass real-device tests.
10. Incident handling and user notices are tested end to end.
11. No unresolved critical security or privacy issue remains.
12. Launch approval is recorded by the accountable product, safety and technical owners.

## 17. Acceptance test catalogue

1. A passenger reports a driver on a completed or eligible trip; the report is linked to the booking and the reported account is derived server-side.
2. A driver reports a passenger with the same protections and case visibility.
3. An unrelated authenticated user cannot read either party's report or evidence.
4. A normal report does not automatically suspend either account.
5. A high-risk interim restriction records scope, reason, actor, expiry and review deadline.
6. A user receives a truthful notice distinguishing report receipt from human acknowledgement.
7. An administrator's status changes create an immutable event and do not erase prior history.
8. A reported participant can submit a response without seeing unnecessary reporter identity details.
9. A serious restriction can be appealed to a different reviewer.
10. An appeal reversal restores eligibility according to the decision and records the restoration.
11. Evidence links expire; unauthorised users cannot retrieve evidence; staff access is logged.
12. A reporter can request help without uploading evidence.
13. Emergency guidance appears before a long report form and does not claim TIMOVO has dispatched help.
14. A dialler-opening event is never labelled as a completed emergency call.
15. A user can report retaliation as a separate incident.
16. A low star rating alone cannot trigger a safety suspension.
17. A high star rating cannot override a substantiated serious safety finding.
18. Admin access is denied to non-admin accounts even if they manipulate frontend state.
19. Staff cannot silently edit or delete case history.
20. The full process works on supported mobile devices and poor-network conditions.

## 18. Decisions that require explicit approval before implementation

This document does not authorise:
- Creating or altering database tables, policies, triggers, functions or storage buckets.
- Changing existing reports, reviews, user accounts or driver eligibility.
- Suspending, restricting or deleting any real user.
- Enabling recording, evidence upload, location monitoring or new data collection.
- Promising 24/7 support or publishing response SLAs.
- Contacting authorities or third parties on a user's behalf.
- Activating public dispatch, expanding a service city or deploying code.

Any implementation must be separately scoped, backed up, reviewed on a development environment, tested against existing users and records, and approved before production release.

## 19. Final standard

TIMOVO will not choose between driver dignity and passenger safety. Both are essential.

The platform should be known for fair fares and reliable journeys, but also for the way it treats people when something goes wrong: urgent danger is taken seriously, ordinary disputes are handled calmly, evidence is protected, allegations are not confused with findings, decisions can be appealed, and nobody is punished merely for speaking up.

**One platform. One standard of dignity. Safety for both sides.**
