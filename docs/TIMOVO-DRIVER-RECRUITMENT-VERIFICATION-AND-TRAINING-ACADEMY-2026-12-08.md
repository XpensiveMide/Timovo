# TIMOVO Driver Recruitment, Verification and Training Academy

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit and proposed driver operations programme — not implemented  
**Scope:** Nigeria-first pilot, designed for future localization  
**Change boundary:** Documentation only. No driver, vehicle, profile, verification document, booking, service-city flag, database schema, application code or production deployment was changed.

## 1. Mission and standard

TIMOVO must recruit responsible drivers, verify the actual vehicle they will use, teach safe and respectful service, and maintain fair accountability throughout their time on the platform.

The Academy is not a decorative course or a way to make a driver click “I agree.” It is a structured path from application to verified eligibility, practical orientation, supervised pilot readiness, ongoing education and fair review.

**Core principle:** a registered driver is an applicant; an approved driver is eligible only within the scope of the approvals actually completed; an approved driver with an unverified or substituted vehicle must not be treated as ready to carry passengers.

TIMOVO's standard applies to all drivers regardless of vehicle ownership, gender, age (subject to lawful eligibility), city, language, background or account tenure. Requirements must be job-relevant, lawful, consistently applied and appealable.

## 2. Current verified technical foundation

A read-only review of the feature-branch application and Supabase schema found:

### 2.1 Existing driver records
The `drivers` table currently includes:
- Driver ID.
- Verification status and availability flag.
- Vehicle arrangement.
- Partner vehicle owner name, phone and permission flag.
- Rental provider and agreement reference.
- Operating state and city.
- Creation timestamp.

The database baseline reviewed for the city pilot contained one driver record: approved, unavailable, and with no operating city/state recorded. This is an aggregate snapshot, not a recruitment forecast.

### 2.2 Existing document records
The `driver_verification_documents` table currently includes:
- Driver ID and document type.
- Private object path.
- Review status and optional review note.
- Submission timestamp.
- Review timestamp and reviewer ID.

The previously audited driver approval process requires four driver-level document categories—identity, driving licence, vehicle registration and insurance—and at least one vehicle record. Availability requires an approved driver, an eligible vehicle arrangement, at least one vehicle and an active service city.

### 2.3 Existing vehicle records
The `vehicles` table currently contains:
- Vehicle ID and driver ID.
- Vehicle type.
- Make, model and plate number.
- Creation timestamp.

Earlier safety review identified important gaps:
- No complete individual-vehicle approval lifecycle with reviewer, decision, rejection reason and expiry.
- No verified colour, VIN/chassis identifier, inspection result or vehicle photo in the vehicle record.
- Driver-level vehicle documents are not reliably linked to the specific vehicle they prove.
- A vehicle being registered is not proof it has passed inspection.
- The assigned-driver detail flow can return the latest vehicle rather than a booking-bound immutable vehicle snapshot.
- Vehicle substitution controls and a complete audit trail need strengthening.

### 2.4 Existing safeguards and limitations
- Driver approval uses an admin-membership check.
- Driver document storage is private.
- Frontend file checks have been observed, but browser-side checks alone are not security controls; server-side validation is required.
- The existing schema and flow do not yet demonstrate a complete Academy curriculum, training assessment, expiry/renewal workflow, vehicle-specific approval or ongoing coaching process.

This programme does not claim that all proposed Academy features already exist.

## 3. Driver journey: application to active status

Use distinct, visible stages. Never collapse the stages into one “verified” badge.

1. **Interest / application started:** applicant learns eligibility, service scope and expected document requirements.
2. **Identity and eligibility review:** identity and lawful eligibility are checked.
3. **Document review:** licence, insurance and required documents are reviewed for validity and authenticity using lawful methods.
4. **Vehicle arrangement review:** ownership, rental, fleet or partner permission is confirmed.
5. **Vehicle-specific verification:** the exact vehicle is inspected and approved for the relevant service class.
6. **Training assigned:** applicant completes the relevant Academy modules.
7. **Knowledge assessment:** applicant passes a transparent assessment.
8. **Practical orientation:** applicant demonstrates the app and safe pickup/trip procedures.
9. **Pilot readiness:** operations confirms city, service type, vehicle and support coverage.
10. **Approved / eligible:** only approved services and vehicles may receive eligible requests.
11. **Ongoing compliance:** documents, vehicle condition and conduct are monitored.
12. **Renewal / review / appeal:** expiring documents and decisions follow fair, documented workflows.

Show the applicant what remains incomplete, why a document was rejected, how to correct it and how to appeal a mistaken decision. Do not expose internal fraud-detection rules that would enable evasion.

## 4. Recruitment strategy

### 4.1 Recruit for quality and service-zone coverage
Recruit in small cohorts for a defined pilot zone, vehicle class and time window. Avoid signing up hundreds of drivers in a city where there are not enough passenger requests or operational support.

Potential recruitment channels, subject to lawful local partnerships:
- Driver referrals with anti-fraud controls.
- Local transport associations and lawful driver groups.
- Vehicle owners, rental partners and fleet operators.
- Community-based information sessions.
- Digital application with clear eligibility and privacy notice.

No recruitment channel should promise guaranteed income, employment status, trip volume, insurance, fuel subsidy or bonuses unless the promise is legally approved, funded and contractually supported.

### 4.2 Transparent recruitment information
Before an applicant invests time or money, disclose:
- Who may apply and minimum lawful eligibility.
- Which vehicle types are currently supported.
- Required documents and how they are used.
- Whether a personal, rented, partner or fleet vehicle is accepted.
- Any inspection, onboarding or service charges (prefer no applicant fee; never invent one).
- Commission, deductions and payout arrangements when finalized.
- Driver choice, online/offline freedom and cancellation rules.
- Support, safety and appeal channels.
- Data retention and privacy rights.
- That approval is not guaranteed and no one should pay an unofficial agent to secure approval.

TIMOVO should prohibit recruitment agents from collecting passwords, OTPs or original identity documents outside the approved secure process.

## 5. Eligibility and identity review

Create a lawful, consistent checklist appropriate to the country and service category:
- Minimum age and legal right to perform the service.
- Valid identity document.
- Valid driver licence for the vehicle class.
- Required local permits, where applicable.
- Contact and emergency contact handling with consent and a defined purpose.
- Any lawful background screening only where proportionate, authorized and disclosed.

Do not infer criminality from a name, appearance, nationality, neighbourhood or social-media profile. Any background check requires jurisdiction-specific legal review, reliable sources, relevance, data minimization and an opportunity to correct mistaken records.

Identity review should verify the person against the account and driver records. If selfie/liveness checks are considered, conduct privacy, bias, accessibility and data-retention review first; provide a fair manual alternative.

## 6. Document verification standard

### 6.1 Required driver-level documents
The existing workflow identifies these driver-level categories:
- Identity.
- Driving licence.
- Vehicle registration.
- Insurance.

The exact required document set must be confirmed for each service, vehicle class and jurisdiction. Do not treat a generic checklist as legal advice or as proof that a policy covers commercial ride-hailing.

### 6.2 Review procedure
For every submitted document:
1. Confirm the file is readable and complete.
2. Check document type, issuing authority and relevant validity dates.
3. Compare required names/identifiers to the applicant, with a documented mismatch-resolution process.
4. Verify authenticity through an authorized source or approved verification provider where legally available.
5. Check that insurance covers the actual commercial activity and relevant vehicle.
6. Record reviewer, time, result, reason and next action.
7. Restrict access to authorized reviewers.
8. Request resubmission through the secure upload path when necessary.

### 6.3 File security
Enforce on the server:
- File-size limits.
- Allowed file formats and actual file-content inspection.
- Malware scanning where available.
- Private storage and short-lived access.
- Ownership and case/driver authorization.
- Rate limits and abuse controls.
- Safe deletion and retention schedule.
- Audit logs for reviewer access and decision changes.

A filename extension or browser `accept` attribute is not proof of file type.

### 6.4 Expiry and renewal
Track expiry dates where applicable. Notify drivers in advance using a configurable schedule, with reminders and a clear renewal route. When a required document expires:
- Do not silently continue eligibility.
- Explain which service is affected and why.
- Apply a proportionate hold where legally required.
- Allow corrected documents and prompt re-review.
- Preserve the prior decision history.

Never backdate a verification result or overwrite the old review note to hide a prior decision.

## 7. Vehicle arrangement verification

TIMOVO must support different lawful ways drivers access vehicles without treating non-ownership as misconduct.

### 7.1 Driver-owned vehicle
Confirm registered ownership or lawful authority to use the vehicle, required registration, applicable insurance and inspection.

### 7.2 Family or partner vehicle
Record the owner's permission using a verifiable, consent-based process. Do not expose the owner's personal details to passengers. Confirm the permission covers commercial use where required.

### 7.3 Rented vehicle
Confirm provider identity, agreement validity, allowed driver, vehicle details, commercial-use permission and applicable insurance. Do not require a driver to rent from a TIMOVO-selected provider unless a separately reviewed business model and fair terms justify it.

### 7.4 Fleet vehicle
Confirm fleet authorization, driver assignment, vehicle ownership/lease authority, insurance, inspection and who is responsible for maintenance and incidents.

**No vehicle arrangement may bypass the individual-vehicle approval gate.**

## 8. Individual vehicle inspection and approval

Each vehicle must have its own verification record and lifecycle. Proposed inspection fields include:
- Vehicle ID and linked driver/fleet owner.
- Vehicle class and permitted TIMOVO services.
- Make, model, year where relevant, colour and plate number.
- VIN/chassis or other lawful unique identifier.
- Front, rear, side and interior photos.
- Registration document linked to that exact vehicle.
- Insurance policy linked to that exact vehicle and commercial use.
- Inspection checklist, date, inspector and outcome.
- Roadworthiness/condition evidence required by local law.
- Accessibility and passenger capacity attributes where relevant.
- Approval status, scope, expiry and rejection reason.
- Replacement/substitution history.

Do not collect more sensitive vehicle or owner information than is needed. Restrict VIN, owner records and insurance details to authorized operations/compliance personnel.

### 8.1 Physical inspection checklist
Subject to local vehicle class and legal standards:
- Brakes and steering.
- Tyres and wheel condition.
- Lights, indicators and reflectors.
- Mirrors, horn and wipers.
- Seatbelts and passenger restraints.
- Doors, locks and windows.
- Passenger seating and safe entry/exit.
- Cleanliness, odour and interior condition.
- Visible structural damage or safety defects.
- Required safety equipment and legal roadworthiness.

A photo review cannot replace a physical inspection where the law or risk requires one. An inspection must not be represented as a guarantee that a vehicle will never fail.

### 8.2 Vehicle status
Use explicit statuses:
- Draft / not submitted.
- Awaiting review.
- Inspection required.
- Approved for specified services.
- Conditional approval only if lawful and clearly bounded.
- Rejected with reasons.
- Suspended pending safety review.
- Expired / renewal required.
- Retired / removed.

Driver approval must not automatically approve every vehicle on the driver's profile.

## 9. Booking-bound vehicle identity

The passenger must see the actual assigned vehicle before pickup:
- Vehicle class/type.
- Make and model.
- Colour.
- Registration plate.
- Current driver profile/identity details.
- A verified vehicle photo where privacy and safety review permits.

When a driver is assigned, store an immutable snapshot of the approved vehicle identity and approval version on the booking. If the driver needs to change vehicles:
1. Cancel or pause the assignment through an authorized workflow.
2. Verify the replacement vehicle is approved for the service.
3. Update the booking using a server-authorized transition.
4. Notify the passenger and require clear acknowledgement/acceptance before pickup.
5. Preserve both old and new vehicle snapshots and the reason for substitution.

Do not let a driver change the plate or vehicle in a client-side field after passenger confirmation. Do not expose the passenger to an unapproved replacement vehicle.

## 10. Academy curriculum

Training should be modular, mobile-friendly, low-bandwidth and available in plain English initially. Local-language explanations can be added after translation review. Each module includes a short lesson, practical example, knowledge check and acknowledgement.

### Module 1 — TIMOVO service promise
- Every Move, Elevated.
- Reliability, honesty, dignity and professionalism.
- Difference between driver choice and accepted-trip responsibility.
- Accurate profile, availability and vehicle information.

### Module 2 — Respect and professional conduct
- Speak respectfully to every passenger.
- No insults, intimidation, threats, harassment, discrimination or violence.
- Respect boundaries and privacy.
- No unwanted touching, sexual comments or coercion.
- No retaliation for complaints or low ratings.
- Handle disagreements calmly and use support.

### Module 3 — Passenger rights and driver rights
- Passengers deserve safe, respectful and honest service.
- Drivers deserve respectful treatment, fair fares, safe pickup conditions and freedom from threats, abuse and violence.
- Neither party may use ratings, payment, social status or physical intimidation to coerce the other.
- Do not force a passenger or driver into a private dispute.
- Use the official report and support channel.

### Module 4 — Safe driving and road conduct
- Obey traffic laws and speed limits.
- Never use a phone while driving except lawful hands-free/navigation arrangements.
- No driving under the influence or while dangerously fatigued.
- No racing, reckless overtaking or unsafe shortcuts.
- Secure passengers and cargo appropriately.
- Stop safely if a vehicle develops a safety defect.
- Never pressure a driver to speed to meet an ETA.

### Module 5 — Pickup and identity confirmation
- Confirm the passenger and trip using approved in-app details.
- Park at a safe, lawful location.
- Confirm pickup and destination without exposing private data.
- Never demand an off-app trip or misrepresent the fare.
- Do not begin a trip for someone who cannot be safely matched to the booking, subject to accessibility and emergency exceptions.

### Module 6 — Fare offers and financial honesty
- Understand the driver-proposed fare process.
- Submit only a fare the driver is prepared to honour.
- Do not manipulate distance, route or fare.
- Explain disclosed tolls/adjustments through the app.
- Never request undisclosed cash, tips or off-app fees.
- Know the difference between gross fare, net earnings and paid-out funds.

### Module 7 — App and trip operations
- Online/offline status.
- Offer review and acceptance.
- Passenger selection and confirmation.
- Pickup, trip start, completion and cancellation.
- Connectivity loss and safe recovery.
- Location sharing and privacy.
- Correct vehicle assignment and substitution procedure.

### Module 8 — Safety incidents and emergencies
- Recognize threats, unsafe pickup points and vehicle failure.
- Prioritize immediate physical safety.
- Use local emergency services when necessary.
- Understand that an in-app emergency dialler does not mean TIMOVO has dispatched responders.
- Report through the correct channel as soon as safe.
- Do not confront, threaten or retaliate.

### Module 9 — Accessibility and inclusion
- Communicate respectfully with passengers with disabilities.
- Ask before offering physical assistance.
- Handle mobility aids and assistance animals according to applicable law and platform policy.
- Do not discriminate based on protected characteristics.
- Explain vehicle limitations honestly before accepting a trip.

### Module 10 — Property, privacy and data protection
- Protect passenger belongings and personal information.
- Do not photograph, record or share passenger details without a lawful basis and required consent.
- Do not publish trip routes, phone numbers, addresses or conversations on social media.
- Use only approved in-app communication channels.
- Follow lost-property and evidence procedures.

### Module 11 — Cancellations, disputes and support
- Distinguish declining an offer from cancelling an accepted trip.
- Do not fabricate arrival, waiting or cancellation events.
- Use the correct reason and communicate politely.
- Do not abandon a passenger in an unsafe location.
- Escalate disputes through support rather than threats or retaliation.

### Module 12 — Professional growth and vehicle care
- Routine inspection and preventive maintenance.
- Fuel/energy efficiency without unsafe driving.
- Cleanliness and presentation.
- Fatigue management.
- Earnings records and expense awareness.
- Optional continuing education and service recognition.

## 11. Assessment and practical orientation

### 11.1 Knowledge checks
- Short questions after each module.
- Scenario-based choices, not memorization alone.
- Clear explanation for incorrect answers.
- Retry and learning support.
- Accessible alternatives for literacy, language or disability needs.
- Record curriculum version and completion evidence.

Do not use an arbitrary pass mark without validating the questions. Critical safety and conduct questions must be answered correctly before approval; the applicant may retake after training.

### 11.2 Practical demonstration
Before activation, demonstrate:
- Correctly updating online/offline status.
- Reviewing a request and submitting an honest fare.
- Confirming passenger and destination.
- Showing the approved vehicle details.
- Handling a mock vehicle substitution.
- Starting/completing/cancelling a test trip correctly.
- Reporting an incident and contacting support.
- Recovering from loss of connectivity safely.

A test booking should use synthetic/test accounts or a clearly controlled internal process; do not create fake public trips in production to simulate training.

### 11.3 Certification status
Display distinct statuses:
- Training not started.
- In progress.
- Assessment required.
- Passed — awaiting other approvals.
- Completed — not yet eligible.
- Eligible for specified city/service/vehicle.
- Refresher required.

A training certificate is not a driving licence, legal permit, insurance policy or guarantee of safety.

## 12. Passenger-respect and driver-respect policy

TIMOVO must protect both parties. Drivers must treat passengers respectfully; passengers must treat drivers respectfully.

Prohibited conduct includes:
- Threats, intimidation, assault or violence.
- Harassment, stalking or unwanted sexual conduct.
- Discriminatory abuse or slurs.
- Deliberate damage to vehicle/property.
- Coercion over fares, routes or off-app payments.
- Doxxing or sharing private trip information.
- Retaliation for reporting, refusing unsafe conduct or submitting a fair review.

Response must be evidence-led and proportionate:
- A report is not automatic proof.
- Immediate risk may justify a temporary safety measure.
- The affected person receives an explanation where lawful and safe.
- Provide an opportunity to respond and appeal.
- Serious incidents go to trained human review.
- Do not use ratings alone as grounds for automatic suspension.

The same principles apply to driver conduct reports and passenger conduct reports.

## 13. Ongoing performance and quality development

Use a balanced scorecard, not a single star rating:
- Verified document and vehicle compliance.
- Trip completion and reliability with context.
- Safety incidents and substantiated findings.
- Passenger and driver feedback with confidence/sample-size safeguards.
- Support and dispute outcomes.
- Training completion and improvement.
- Accurate availability and profile information.

Do not punish drivers merely for declining an offer or going offline. Review patterns such as accepted-trip no-shows, repeated avoidable cancellations, fraud or substantiated safety violations with context and a fair process.

Offer:
- Refresher training.
- Coaching after low-confidence service issues.
- Optional skill development.
- Recognition for sustained safe, respectful service.
- Clear corrective-action plans.
- A route to restore eligibility after remediation.

Do not create cash rewards or guaranteed benefits without an approved, funded programme.

## 14. Fair enforcement and appeals

Potential outcomes:
- No action / report not substantiated.
- Education or coaching.
- Warning with clear policy basis.
- Document or vehicle renewal hold.
- Temporary restriction pending investigation.
- Service-specific restriction.
- Suspension/deactivation after serious substantiated breach and due process.

Every material action must include:
- Policy category and evidence summary.
- Decision-maker and timestamp.
- Whether it is interim or final.
- Duration or review date, if temporary.
- What the driver must do next.
- Appeal route and deadline.
- Independent review where practicable.
- Append-only history.

No unofficial payments to restore eligibility. No retaliation. No secret score that permanently blocks a driver without explanation and review.

## 15. Proposed additive technical model

This is a logical design only. No migration is authorized.

Potential new entities:
- `driver_training_modules`: module version, language, content reference and active date.
- `driver_training_enrolments`: driver, module version, progress and timestamps.
- `driver_training_assessments`: attempt, answers/result, critical-safety outcome and assessor/system version.
- `driver_vehicle_verifications`: vehicle ID, document links, inspection, status, reviewer, scope and expiry.
- `driver_vehicle_photos`: private object metadata, purpose and approval.
- `driver_compliance_events`: append-only document, training, vehicle and eligibility events.
- `driver_appeals`: decision reference, appeal reason, reviewer, outcome and timestamps.

Design requirements:
- Preserve existing `drivers`, `vehicles`, `driver_verification_documents` and profile records.
- Link vehicle documents to a specific vehicle wherever applicable.
- Keep immutable review and approval history.
- Enforce role checks in server-side functions and RLS.
- No direct client update of approval, expiry, inspection or reviewer fields.
- Separate driver-level identity/licence approval from vehicle-specific approval.
- Snapshot vehicle identity and approval version on each accepted booking.
- Use private evidence storage and short-lived signed URLs.
- Make training curriculum versioned so a completion is tied to the exact course.
- Add idempotency to submission/review operations to prevent duplicate records.
- Provide audit logging for staff access and status changes.

Do not implement until the backup/restore gate is proven and the existing schema/functions/policies have been fully reviewed for a safe additive migration.

## 16. Driver experience and mobile usability

The Academy must work on affordable Android devices and constrained data:
- Small lessons with text-first content.
- Optional compressed audio/video, never mandatory streaming.
- Save progress safely and resume later.
- Clear upload status and retry.
- Explain why a document was rejected.
- Avoid repeated full uploads when a secure valid document remains current.
- Use plain English; add Yoruba and other local languages only after competent translation and review.
- Support screen readers, readable text and accessible controls.
- Never make an applicant pay to unlock mandatory safety information.

## 17. Pilot implementation sequence

### Phase 0 — Governance and legal review
- Confirm driver eligibility and document rules for each service and jurisdiction.
- Approve conduct policy, privacy notice, retention and appeal process.
- Define who can approve documents and vehicles.
- Establish a verified backup and isolated restore before schema changes.

### Phase 1 — Curriculum and operations
- Finalize module content and scenario assessments.
- Create inspection checklists for each vehicle class.
- Train reviewers and inspectors.
- Define support and incident escalation.
- Recruit a small pilot cohort transparently.

### Phase 2 — Isolated technical build
- Add versioned training progress and assessments.
- Add vehicle-specific approval and evidence links.
- Add reviewer history and expiry notifications.
- Add booking-bound vehicle snapshot and passenger acknowledgement.
- Keep existing account and driver records intact.

### Phase 3 — Security and quality testing
- Driver cannot approve their own documents or vehicle.
- Driver cannot change reviewer, approval, inspection or expiry fields.
- One driver's documents and vehicle evidence cannot be read by another driver.
- Passenger sees only safe public vehicle identity fields.
- Booking uses the exact approved vehicle snapshot.
- Vehicle substitution requires an authorized, visible process.
- Expired or suspended vehicle cannot receive eligible trips.
- Training completion cannot bypass licence, insurance or vehicle approval.
- Appeals preserve original decisions and reviewer history.
- Duplicate uploads/submissions do not create inconsistent states.

### Phase 4 — Controlled pilot
- Use a small cohort in one approved city/zone.
- Verify every driver and vehicle manually under the approved procedure.
- Observe test bookings and training comprehension.
- Collect feedback from both drivers and passengers.
- Pause intake if verification or support queues become unsafe.

### Phase 5 — Ongoing academy
- Refresh modules when policy or law changes.
- Renew documents and vehicle inspections.
- Coach drivers on emerging issues.
- Audit reviewer consistency and appeal outcomes.
- Localize training for each new market.

## 18. Academy performance measures

Track:
- Application completion and drop-off.
- Median time to document decision.
- Rejection reasons and resubmission success.
- Vehicle inspection pass/fail by category.
- Training completion and assessment retry rates.
- Critical-safety question pass rate.
- Practical orientation pass rate.
- Time from completed application to eligibility.
- Expired-document incidents.
- Vehicle substitution and mismatch reports.
- Safety complaints per completed trip, with appropriate privacy and sample-size safeguards.
- Appeal rate and percentage of decisions overturned.
- Driver understanding of fare, fees, support and cancellation policies.
- Passenger reports of vehicle mismatch and driver conduct.

Do not optimize for approval speed by lowering verification quality. Review false rejections and inconsistent reviewer decisions as carefully as missed risks.

## 19. Decisions required before implementation

1. Which service types and vehicle classes are included in the first pilot?
2. Who is authorized to verify identity, documents and individual vehicles?
3. What physical inspection process and qualified inspectors are available in the first pilot city?
4. What document validity/renewal rules apply to each vehicle class and jurisdiction?
5. Which training languages are ready for accurate delivery?
6. What evidence and retention rules apply to driver and vehicle verification?
7. Who handles appeals independently of the original reviewer?

No applicant should be told the Academy is live until training, review staffing and appeals are operational.

## 20. Explicit implementation boundary

This document is a proposed policy and technical specification:
- No driver or vehicle account was changed.
- No document was approved, rejected, uploaded or deleted.
- No training was assigned or marked complete.
- No service-city flag was changed.
- No schema, policy, RPC, source code, payment, storage or deployment change was made.
- No recruitment campaign was started.
- No driver income or approval guarantee is made.

**Final standard:** TIMOVO should not simply recruit drivers. It should build a professional community in which drivers are properly verified, trained, respected and held accountable fairly—and passengers receive the same respect and protection.
