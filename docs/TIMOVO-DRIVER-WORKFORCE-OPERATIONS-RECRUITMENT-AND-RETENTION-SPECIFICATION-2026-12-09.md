# TIMOVO Driver Workforce Operations, Recruitment Pipeline and Retention Specification

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Status: Proposed operating specification — not implemented or active  
Scope: Driver sourcing, applicant pipeline, recruitment integrity, onboarding coordination, workforce capacity, driver experience, performance support, retention and fair account actions.  
Relationship: Complements the Driver Recruitment and Verification Academy, operational rollout addendum, assessment/certification plan, vehicle inspection standard, conduct policy, earnings policy and city-readiness review. It does not replace them.

## 1. Purpose

TIMOVO needs a dependable driver community, not a large unverified registration count. Workforce operations must attract suitable applicants, explain the opportunity honestly, guide each person through secure checks and training, activate only eligible drivers for a defined city/service, and support them fairly while they use the platform.

The operating principle is:

**Recruit interest → screen eligibility → verify driver → approve each vehicle → train and assess → confirm city/service readiness → activate within scope → support and improve → renew or fairly exit.**

A person who submits an expression of interest is not an employee, approved driver, active provider or guaranteed earner. A driver who passes one stage does not automatically pass the next. TIMOVO must never create artificial driver supply by switching accounts online or marking a city live without real capacity.

## 2. Current baseline and honest status

The prior aggregate-only operational review of the connected Supabase project found one driver record, one approved driver, zero available drivers, and no operating city/state on that record. No approved/available driver and vehicle records matched the six proposed initial pilot cities in that snapshot.

The service-city directory's active flags are configuration and are not proof of operating coverage. The app currently has driver registration, document submission/review, vehicle records, approval and availability foundations, but the reviewed implementation does not demonstrate a complete recruitment CRM, applicant pipeline, recruiter audit trail, cohort scheduler, Academy learning system, practical assessment workflow, workforce planning dashboard, driver welfare programme or formal retention programme.

These counts are a dated database snapshot, not a claim about people who may have expressed interest outside the app. Recheck aggregate supply before making any operational decision.

## 3. Workforce principles

1. **No recruitment fee:** applicants must not pay TIMOVO, a recruiter or an association to be considered. Any future lawful third-party cost must be disclosed, justified, receipted and approved before it is ever requested; no unofficial payment is permitted.
2. **No guaranteed work or earnings:** trips, hours, acceptance, income, incentives and activation depend on genuine demand, eligibility, location, service readiness and disclosed platform rules.
3. **Multiple vehicle pathways:** own, authorised partner/family, rented and fleet vehicles may be considered, subject to the same vehicle-specific safety, insurance, inspection and legal checks.
4. **Consistent standards:** assess job-relevant criteria consistently. Do not discriminate unlawfully or use irrelevant personal characteristics.
5. **Privacy:** collect only what is necessary at each stage. Do not ask for identity numbers, licence images, bank details, passwords or OTPs in an informal expression-of-interest form.
6. **Human review:** identity, document authenticity, vehicle inspection, assessment appeals and consequential enforcement require accountable human review.
7. **Fair treatment:** drivers need transparent fare, commission, cancellation, support, complaint, appeal and account-action rules before they accept trips.
8. **Local readiness:** each city and service is a separate operating decision; a driver eligible for one category or city is not automatically eligible everywhere.
9. **No unsafe pressure:** drivers must not be pressured to speed, accept unsuitable trips, carry illegal loads, use an unapproved vehicle or continue when fatigued or unsafe.
10. **Preserve records responsibly:** do not silently erase verification, safety, payment or appeal evidence; apply reviewed retention rules and restricted access.

## 4. Recruitment channels and partner model

Use low-cost, trust-based sourcing before paid advertising:
- Driver referrals, with clear anti-fraud rules and no payment for merely submitting someone's private details.
- Local transport associations and recognised driver communities.
- Community noticeboards and approved local groups.
- Fleet operators and vehicle owners willing to provide documented, lawful access to vehicles.
- Vocational and road-safety training organisations where partnership terms are transparent.
- Direct social posts and WhatsApp status linking to a controlled interest route.

Recruitment partners may explain TIMOVO and direct applicants to the official process. They must not:
- Collect identity documents or money on TIMOVO's behalf.
- Promise approval, guaranteed trips, fixed daily income or launch dates.
- Approve a driver or vehicle.
- Ask for account passwords or one-time passcodes.
- Keep private applicant lists for unrelated marketing.
- Use TIMOVO branding to imply a formal partnership without written authorisation.

Maintain a partner register with organisation/person, approved scope, named TIMOVO owner, agreement status, start/end date, complaints and periodic review. End access when the arrangement expires or misuse is found.

## 5. Recruitment communications and applicant truth

Every recruitment notice should state:
- TIMOVO is building an early driver community and may still be preparing its pilot.
- The specific city, service and vehicle categories under consideration, clearly labelled as proposed if not operational.
- Applicants can express interest without paying a recruitment fee.
- Interest is not an offer of employment, contractor engagement, trips, earnings or immediate approval.
- Formal documents are requested only through an approved secure process after the initial screening.
- Applicants can ask questions and withdraw their interest.
- Only official TIMOVO channels may request documents or communicate formal decisions.

Do not advertise “earn ₦X daily,” “guaranteed trips,” “instant approval,” “work anywhere in Nigeria,” “free insurance,” “sign-on bonus” or a launch date unless the claim is lawful, funded, documented and actually available. A sample earnings illustration must show assumptions, costs, variability and whether it is gross or net.

## 6. Applicant pipeline and status model

Use separate, understandable stages:

1. **Interest received** — minimal contact and location details saved with permission.
2. **Contact permission confirmed** — applicant understands why they will be contacted and can opt out.
3. **Pre-screen pending** — city, service interest, licence eligibility and vehicle arrangement discussed.
4. **Pre-screen eligible / not currently eligible** — a reason is recorded; no sensitive documents are needed for an initial mismatch.
5. **Formal application invited** — applicant receives the approved privacy notice and secure submission route.
6. **Application submitted** — required fields and documents are received.
7. **Identity/document review** — authorised reviewer checks validity and authenticity.
8. **Vehicle arrangement review** — ownership, permission, rental or fleet relationship assessed.
9. **Vehicle inspection pending / passed / failed / conditional** — each vehicle has its own decision.
10. **Training scheduled / in progress** — attendance and accessible learning support recorded.
11. **Assessment pending / passed / needs further learning / appealed** — results and rubric are available to the applicant.
12. **Operations readiness pending** — city, service, support and dispatch capacity confirmed.
13. **Approved for defined scope** — named city, service and vehicle class only.
14. **Active / temporarily unavailable / restricted / suspended / exited** — each status has a reason, owner and review path.

A status change must be timestamped and attributed to an authorised person or validated system event. Rejection should use a clear reason category and, where safe and lawful, a route to correct an error or appeal. Avoid opaque labels such as “failed” without explanation.

## 7. Minimal early-interest intake

Before a formal application, collect only:
- Applicant's preferred name.
- One chosen contact method.
- City/state they want to operate in.
- Service/vehicle category of interest.
- Vehicle arrangement: own, partner/family, rented or fleet.
- Whether they currently hold the relevant licence (yes/no; do not request the number or image yet).
- Permission to contact them about the stated pilot interest.

Show a concise purpose, access and retention notice. Restrict the list to designated recruitment coordinators. Do not add applicants to a WhatsApp group without separate permission. Do not expose the list to other applicants.

Define a retention period for inactive expressions of interest and delete or anonymise stale records when permitted. If an applicant withdraws, stop recruitment messages and process the request under the documented retention rules.

## 8. Screening and eligibility

Pre-screen only for criteria relevant to the proposed service and applicable law:
- Legal age and eligibility to perform the service.
- Correct licence class and validity where driving is required.
- Ability to communicate with passengers/customers in the supported language(s), with reasonable accommodation where possible.
- Understanding of the city/service and realistic operating hours.
- Vehicle arrangement and permission.
- Willingness to follow safety, privacy, fare and conduct standards.
- Ability to use the app or access an assisted onboarding route.

Do not infer criminality, driving competence, health status or trustworthiness from appearance, accent, ethnicity, gender, disability, social-media profile or informal rumours. Any background check must have a lawful basis, appropriate notice, reliable source, relevance to the role and a fair dispute process. Legal counsel must review screening requirements and data handling for each jurisdiction.

## 9. Formal onboarding handoff

When an applicant is invited to formal onboarding:
1. Show the current Privacy Notice, Terms, driver requirements and applicable service policies.
2. Explain required document categories, why each is needed, who reviews it and how long it is retained.
3. Provide a secure upload route; never request documents through a recruiter’s personal WhatsApp.
4. Explain the review process, likely next steps without promising a fixed approval time.
5. Verify the driver and the individual vehicle separately.
6. Confirm vehicle ownership, partner permission, rental or fleet authority.
7. Check that insurance and documents cover the intended commercial activity and service.
8. Schedule inspection and Academy learning.
9. Record assessment results and any remedial learning.
10. Obtain acknowledgement of current driver conduct and operational rules.
11. Confirm city/service operational readiness before allowing the driver to receive real requests.

The current database stores driver-level document categories and vehicle records, but the reviews identified gaps in vehicle-specific approval, inspection history, secure document lifecycle and immutable review events. Do not treat a successful document upload as approval.

## 10. Vehicle and fleet pathways

Every vehicle must be approved individually for the exact service types it can lawfully and safely perform.

### Own vehicle
Confirm the applicant is the registered owner or has authority to use the vehicle. Check vehicle identity, applicable registration, commercial-use insurance, inspection and approved service class.

### Partner or family vehicle
Record the owner's permission and a safe way to verify it. The owner should understand the intended use and any insurance implications. Permission does not replace inspection or commercial-use cover.

### Rented vehicle
Confirm the rental agreement allows the intended commercial service, the provider's authority, insurance coverage, permitted drivers, term and return/maintenance obligations. Do not assume a standard personal rental contract allows ride-hailing or delivery work.

### Fleet vehicle
Use a written fleet agreement that defines vehicle ownership/control, driver assignment, maintenance, insurance, inspection, document updates, incident cooperation, payment responsibility, data access and offboarding. Each driver and each vehicle still pass their own checks.

Do not allow a driver to swap to another vehicle because it is available. The replacement must be approved and linked to the driver's permitted scope; trip-specific vehicle identity and passenger reconfirmation must be implemented before passenger service is opened.

## 11. Academy, assessment and practical readiness

Use the existing 12-module Academy curriculum and cohort assessment plan rather than inventing a second course. Workforce operations should coordinate:
- Orientation and service rules.
- Respectful passenger/driver conduct and boundaries.
- Road safety, fatigue and vehicle defect reporting.
- Pickup identity and vehicle confirmation.
- Driver-proposed fare and passenger acceptance.
- App operation, location and network limitations.
- Emergency-service boundaries and incident reporting.
- Privacy, property and personal-data protection.
- Accessibility and respectful assistance.
- Complaints, disputes, appeals and account actions.
- Service-specific handling for passenger rides, parcels, freight or business work.
- Practical scenarios and a supervised initial trip period where lawful, safe and operationally supported.

The earlier Academy plan proposes a knowledge threshold and critical safety questions, plus practical assessment and observation of initial trips. Those remain proposals until trained assessors, rubrics, facilities/processes and review rights exist. Training completion is not a statutory licence, insurance policy or guarantee of work.

## 12. Activation and capacity planning

A driver should become eligible only when all of the following match:
- Verified driver identity and required documents.
- Valid driver approval.
- At least one individually approved vehicle suitable for the service.
- Current training/assessment status.
- Defined city and permitted service category.
- City operations and support readiness.
- Dispatch, booking, location freshness and vehicle-confirmation controls tested.
- Driver has accepted current terms and can see current fare/payment rules.

Plan supply by real operating capacity rather than a headline signup count. For each city/service, estimate:
- Expected requests by time band and zone.
- Drivers who are actually eligible and willing to work those hours.
- Vehicle type and passenger/cargo capacity.
- Expected driver downtime, breaks, maintenance and cancellations.
- Support staffing and escalation capacity.
- Weather, traffic, road access and connectivity constraints.
- Backup capacity and safe service limits.

Do not publish a universal minimum driver count. The threshold depends on the service, zone, operating hours, actual demand and ability to fulfil requests safely. Begin with a deliberately limited service window and expand only after measured performance supports it.

## 13. Driver experience and ongoing support

Provide drivers with:
- Clear eligibility and verification status, including what is missing.
- A way to correct incorrect personal or vehicle details.
- Transparent offer, fare and cancellation rules.
- Clear explanation of any platform fee or deduction before accepting the policy.
- Accurate payment and payout status; never mark funds paid until confirmed.
- Access to support cases, safety reports and appeals.
- A way to report passenger misconduct, unsafe pickup requests, payment coercion or app faults.
- Respectful communications and advance notice of material policy changes.
- Training refreshers when rules or service types change.
- A documented process for vehicle downtime, replacement approval and return to service.

Do not make drivers pay for a trip's losses through undocumented deductions. Do not penalise a driver merely for declining a request where the product rules permit decline. Do not encourage unsafe driving or excessive working hours to meet an algorithmic target.

## 14. Performance support and quality

Measure service quality using context and fair evidence, not a single rating or raw acceptance percentage.

Possible indicators:
- Completed trips and fulfilment by zone/time.
- Driver cancellations and reasons.
- Passenger cancellations and reasons.
- Safety and conduct reports, with substantiation status kept distinct from raw report count.
- Vehicle defects, inspection expiry and substitution attempts.
- Timely arrival only where location data is fresh and route conditions are understood.
- Passenger and driver feedback, including appeal outcomes.
- Payment disputes and fare misunderstandings.
- Training completion and support needs.
- App/network failures that are outside a driver's control.

Before using a metric for restrictions, publish its meaning, data source, limits, minimum sample size and review process. Account for poor GPS, network outage, traffic, unsafe pickup, passenger misconduct, emergencies, accessibility needs and app faults. Never automatically deactivate someone solely because of an unverified complaint or a single low rating.

Use coaching and corrective education for remediable issues. Safety-critical issues may require a temporary protective pause while a human review is completed.

## 15. Conduct, complaints and fair enforcement

Apply the published Driver Code of Conduct and Passenger Protection Policy to all users. Workforce enforcement should follow:
1. Receive and classify the concern.
2. Separate immediate safety action from routine performance coaching.
3. Preserve relevant evidence with restricted access.
4. Assign a reviewer and check conflicts.
5. Give the driver a fair opportunity to respond where safe and appropriate.
6. Record the finding, uncertainty, policy basis and proportional action.
7. Explain the outcome and available appeal path.
8. Review restrictions promptly and restore eligibility if the basis no longer applies.

Possible actions include guidance, retraining, a warning, a restricted service scope, temporary suspension or termination. These are not automatic outcomes. A report is not proof. Retaliation against complainants, witnesses or people who appeal in good faith is prohibited.

## 16. Driver wellbeing and retention

Retention should come from trust and a workable service, not coercive incentives.

Build a low-cost driver relationship programme:
- Regular listening sessions with a small representative group.
- A simple channel for operational feedback and product bugs.
- Transparent explanations of fare, fee and payout policy changes.
- Recognition for safe, reliable and respectful service without creating unsafe speed or hours incentives.
- Access to refresher learning and vehicle-safety reminders.
- Clear handling of breakdowns, lost network and unsafe trip requests.
- A fair return-to-platform path after a temporary pause or documented corrective action.
- Optional community meetups only where there is a real organiser, safe venue and clear purpose.

Do not promise fuel subsidies, insurance benefits, loans, bonuses, medical support or guaranteed income unless the benefit is funded, contracted and available. Do not create a compulsory association or require applicants to join an unrelated group to access platform consideration.

## 17. Fees, earnings and employment/contract status

Before onboarding a driver into paid service, clearly explain:
- Whether the relationship is employment, independent contracting, fleet engagement or another lawful arrangement.
- Who is responsible for tax, licences, insurance, maintenance and statutory obligations.
- How the driver proposes a fare and how the passenger accepts.
- Any platform commission or fee, the calculation base and when it applies.
- Whether payment is collected in-app or outside the app.
- What happens on cancellation, dispute, refund, chargeback or failed payout.
- The actual payout method and expected schedule, only when implemented and verified.

The current earnings policy is a proposal; no live commission rate, driver wallet, payout schedule or bank payout integration was verified. Do not advertise a commission percentage or payout date as settled policy. Nigerian legal, tax, transport, labour and insurance review is required before finalising the relationship and financial terms.

## 18. Recruitment fraud and safeguarding controls

Protect applicants from impersonation and exploitation:
- Publish one official route for interest and formal application.
- Maintain a current list of authorised recruiters and partner organisations.
- Tell applicants TIMOVO will never ask for passwords or OTPs.
- Never collect recruitment fees through a personal account.
- Issue a receipt and independently verifiable reference for any future approved payment, if legally permitted.
- Provide a way to report impersonation or demands for money.
- Remove unauthorised branding and partner access promptly.
- Limit access to applicant data and log exports or sensitive document access.
- Do not post applicant names, phone numbers, vehicle plates or document status in public groups.
- Do not allow a recruiter to promise approval or override compliance review.

Any suspected fraud should be logged, investigated and escalated to the appropriate authority when warranted. Avoid publicly accusing an individual without verified evidence and due process.

## 19. Workforce data and system requirements

A future recruitment/workforce module may need additive entities for:
- Applicant interest and contact permission.
- Application stage and stage history.
- Recruitment source and authorised referrer.
- Applicant communications and opt-out.
- Cohort and session attendance.
- Assessment attempt, rubric and appeal.
- Driver eligibility scope by city/service.
- Vehicle approval and expiry history.
- Fleet/partner relationship and authorisation.
- Staff assignment and reviewer identity.
- Driver support and coaching events.
- Restriction, suspension, reinstatement and exit history.

These are design requirements, not instructions to create tables immediately. Before implementation:
1. Inspect existing schema and exact field constraints again.
2. Map existing driver, profile, verification, vehicle and service-city records.
3. Avoid duplicating existing data or creating two sources of truth.
4. Use additive migrations, back up and test restore first.
5. Enforce all access and stage transitions server-side.
6. Keep sensitive identity, licence, bank and owner data out of public reads.
7. Add immutable audit events for consequential decisions.
8. Test with fictional applicants and isolated preview data.
9. Prove existing accounts and driver records remain intact.
10. Do not deploy to production without explicit approval.

## 20. Workforce dashboard requirements

An authorised operations dashboard should show aggregate, actionable information:
- Applicants by stage, city, service and recruitment source.
- Cases waiting on applicant, reviewer, inspector or trainer.
- Document and vehicle approvals approaching expiry.
- Cohort schedule, attendance and assessment completion.
- Eligible drivers by city/service and time window.
- Active, unavailable, paused and restricted counts with reasons.
- Support backlog and safety escalations.
- Fleet/partner agreements nearing expiry.
- Recruitment fraud and privacy complaints.
- Attrition, opt-out and return-to-platform trends.

Default to aggregate counts. Reveal personal details only when an authorised staff member opens a case they are assigned to handle. Export permissions should be narrow and audited. A dashboard must never imply that a city is live merely because applicants exist.

## 21. Rollout sequence

### Phase 1 — No-cost interest and trust
- Publish accurate expression-of-interest wording.
- Use an approved minimal intake route.
- Keep applicant details private and allow opt-out.
- Build a small, legitimate network of potential drivers and fleet/vehicle partners.
- Do not collect formal documents or fees at this stage.

### Phase 2 — Controlled formal cohort
- Choose one candidate city/service based on actual applicant and vehicle supply.
- Appoint real recruitment, compliance, training and operations owners.
- Publish requirements and privacy notice.
- Invite only a cohort the team can review, inspect and train.
- Test the process with fictional records before real personal documents are collected.

### Phase 3 — Verified operational capacity
- Approve each driver and vehicle individually.
- Complete assessment and practical readiness.
- Confirm city/service coverage, support and dispatch controls.
- Confirm fare/payment policies and the actual driver relationship.
- Keep approved drivers unavailable until the service is genuinely ready.

### Phase 4 — Controlled pilot and retention
- Operate within a limited approved zone and hours.
- Monitor fulfilment, safety, support, payment and driver experience.
- Hold regular driver feedback reviews.
- Fix problems before expanding hours, vehicle classes or another city.

### Phase 5 — Repeatable city expansion
- Re-run all gates for each new city/service.
- Train local operations and support owners.
- Review legal, insurance and transport requirements for the location.
- Do not copy an approval from one city to another without confirming local eligibility.

## 22. Acceptance and go-live gates

- [ ] Recruitment communications clearly distinguish interest from a job, approval or guaranteed earnings.
- [ ] Applicants are not charged unofficial recruitment or onboarding fees.
- [ ] Recruiters and partners are authorised, scoped and auditable.
- [ ] Early-interest collection is minimal, private and includes contact permission.
- [ ] Applicants can opt out and have stale interest records handled under a retention rule.
- [ ] Formal documents are collected only through a secure approved channel.
- [ ] Driver and vehicle approvals are separate and individually evidenced.
- [ ] Partner, rental and fleet vehicle arrangements are documented and lawful.
- [ ] Academy training, assessment, practical checks and appeals are staffed.
- [ ] Driver eligibility is limited to the approved city, service and vehicle class.
- [ ] Dispatch, vehicle confirmation, support and safety operations are actually ready.
- [ ] Fare, commission, cancellation and payout terms are approved and visible before service.
- [ ] Driver status actions are reasoned, audited and appealable.
- [ ] Workforce metrics are fair, contextual and not used as unreviewed automatic punishment.
- [ ] Existing driver, profile, vehicle, verification and booking data survive additive implementation.
- [ ] A city is advertised as operational only after its service-specific readiness sign-off.

## 23. Current-state statement

This specification is a proposed operating model. It does not launch recruitment, create an applicant database, approve a driver, inspect a vehicle, run a training cohort, establish a fleet partnership, create a driver association, activate a city, change earnings or payout terms, or make TIMOVO operational.

Existing Academy, rollout, assessment, vehicle-inspection, conduct and earnings documents remain the relevant proposals and reviews. The current project still requires actual staffing, secure processes, implementation, testing, legal review and city/service readiness before public driver operations.