# TIMOVO Driver Recruitment and Academy — Operational Rollout Addendum

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Planning document only; no recruitment campaign or technical workflow activated  
Scope: Nigeria-first, city-by-city pilot  
Change boundary: Documentation only. No applicant, driver, vehicle, account, booking, database, Storage, service-city flag, production code or deployment was changed.

## 1. Purpose and relationship to the existing Academy

This addendum turns the existing `TIMOVO-DRIVER-RECRUITMENT-VERIFICATION-AND-TRAINING-ACADEMY-2026-12-08.md` into a practical, low-cost rollout sequence. The existing Academy remains the detailed policy and curriculum specification. This document adds the order of work, applicant communications, intake safeguards, reviewer workflow and pilot cohort controls.

TIMOVO's promise remains **Every Move, Elevated**: fair treatment, safe service, honest fares and respect for both passengers and drivers.

## 2. Current readiness — important distinction

The latest aggregate-only operational review found one driver record, one approved driver, zero available drivers and no operating city/state assigned to that record. No driver/vehicle records matched the six proposed initial cities. The service-city directory's active flags are not proof of live coverage.

Therefore:
- Recruitment may be described as an **expression of interest / early driver community**, not a live job with guaranteed trips.
- Do not announce a launch date, guaranteed earnings, daily trip volume, bonuses, insurance cover or instant approval.
- Do not tell an applicant that a city is operational until that city and service pass the launch gates.
- Do not turn drivers online or change city flags as a substitute for real operational readiness.

## 3. Recommended first cohort

Plan around one compact pilot zone, not all Nigeria at once. Akure is a planning candidate, not a confirmed launch. Choose the first zone only after comparing actual interested applicants, qualified vehicles, local legal requirements and available support.

Recruit in small batches. Start with the service and vehicle classes that can be safely verified and supported. Do not recruit for every service merely because the app displays several service tiles.

### Applicant pathways

Applicants may express interest as:
- Driver using their own vehicle.
- Driver using a family/partner vehicle with verifiable permission.
- Driver using a rented vehicle with a valid agreement and permission for the intended commercial activity.
- Driver assigned to a fleet vehicle by an authorized fleet operator.

Vehicle ownership must not be treated as the only acceptable pathway. Every individual vehicle still needs its own approval. A vehicle arrangement never bypasses document, inspection, insurance or service eligibility checks.

## 4. Zero-cost recruitment sequence

### Step 1 — Publish a transparent expression-of-interest notice

Use WhatsApp status, community groups and legitimate local driver/transport associations. The notice should say:
- TIMOVO is building an early driver community.
- The first pilot area and eligible services are still subject to verification.
- Applicants can register interest without paying a recruitment fee.
- Registration does not guarantee approval, work, trips or earnings.
- Sensitive documents are not to be sent to recruiters on WhatsApp.
- Official application and verification instructions will be provided through TIMOVO's approved secure process when ready.

Do not use paid advertising, paid agents or paid recruitment software while the project is operating on a zero-cost budget.

### Step 2 — Collect only basic expressions of interest

For an initial interest list, collect only what is necessary:
- Name.
- Preferred contact method and phone/email.
- City and state where the applicant wants to operate.
- Intended service/vehicle class.
- Vehicle arrangement: own, partner, rented or fleet.
- Whether the applicant currently holds the relevant driving licence (yes/no; do not collect its number at this stage).
- Permission to contact them about TIMOVO's pilot.

Give a short privacy explanation, restrict access to the list and define when stale expressions of interest will be deleted. Do not publish the list or add applicants to a group without permission.

Do not collect identity numbers, licence images, registration papers, insurance files, bank details, passwords or OTPs through WhatsApp, social media comments or an unprotected spreadsheet.

### Step 3 — Pre-screen fairly

Explain the role and ask only job-relevant questions. Confirm the applicant understands:
- The fare model: drivers propose a fare; passengers decide whether to accept.
- Going online does not guarantee a request.
- Accepted trips create responsibilities; declining an offer is not misconduct.
- The driver must use the approved vehicle assigned to the booking.
- Passenger and driver conduct standards apply equally.
- Support hours and emergency response limits must be stated honestly.
- Final eligibility depends on document, vehicle, training and city/service checks.

Do not screen by ethnicity, religion, political opinion, appearance, disability unrelated to essential job requirements or social-media popularity. Any background screening must be lawful, relevant, proportionate and reviewed locally.

### Step 4 — Invite formal applications only when secure intake is ready

The current app has a driver verification path and a private `driver-documents` bucket. However, the safety review identified missing server-side file-size/MIME restrictions and an orphan-file cleanup gap. Do not expand sensitive document collection until those controls have been repaired and tested after a full backup/restore.

When formal intake is approved, provide applicants with:
- A clear privacy notice and document-use explanation.
- Exact accepted file types and size limits.
- A secure authenticated upload route.
- A submission receipt and status.
- A way to correct rejected/unclear files.
- A contact and appeal route.

Never ask applicants to send passwords, OTPs or original identity documents to an agent. No recruiter may charge an unofficial approval fee.

## 5. Verification workflow and honest statuses

Use separate statuses so applicants understand what has and has not been approved:

1. **Interest received** — permission to contact recorded.
2. **Application invited** — secure application route provided.
3. **Application submitted** — required information received; no approval implied.
4. **Identity review pending** — identity check not complete.
5. **Documents incomplete / resubmission required** — exact missing or unreadable item explained.
6. **Driver documents approved** — driver-level documents reviewed; vehicle is not automatically approved.
7. **Vehicle review pending** — exact vehicle evidence and inspection outstanding.
8. **Vehicle approved for specified service(s)** — only the named vehicle and approved service scope qualify.
9. **Training in progress** — course not yet completed.
10. **Assessment / practical orientation required** — no operational eligibility yet.
11. **Pilot readiness review** — local support, city, service and dispatch gates checked.
12. **Eligible for named city, service and vehicle** — all required gates passed.
13. **On hold / renewal required / under review** — reason and next step communicated.
14. **Appeal submitted / appeal decided** — decision history preserved.

Never display a generic “Verified” badge in a way that implies a driver, every vehicle, every city and every service have all been approved.

The current driver approval logic checks four driver-level document categories (identity, driving licence, vehicle registration and insurance) plus at least one vehicle. That existing gate does not establish individual-vehicle inspection, vehicle-specific insurance linkage, training completion or passenger confirmation. Do not treat it as the complete Academy standard.

## 6. Document and vehicle checks

The exact legal requirements must be confirmed for the intended Nigerian state, service type and vehicle class by qualified local review. The existing four document categories are a technical baseline, not a complete legal checklist.

Reviewers should:
- Check legibility, completeness, validity dates and consistency.
- Verify through an authorized source where legally available.
- Confirm that insurance covers the actual intended commercial use and exact vehicle.
- Record the reviewer, timestamp, result, reason and next action.
- Keep identity and insurance evidence private and accessible only to authorized reviewers.
- Give a clear resubmission route and a fair appeal process.

Each vehicle must be checked separately. Record its type, make/model, colour, plate, permitted service class, evidence, inspection outcome, reviewer, approval scope and expiry. Confirm the actual vehicle identity shown to the passenger matches the booking-bound approved vehicle. A substitution requires fresh approval and passenger reconfirmation.

Do not ask a driver to buy or rent a vehicle from a TIMOVO-selected vendor as a condition of applying. Any future partnership must have transparent terms and separate review.

## 7. Driver Academy — practical delivery plan

The 12-module curriculum in the existing Academy should be delivered in short, phone-friendly lessons. Use text-first material to minimize data costs. Audio or video can be optional later; no applicant should need to pay to access safety training.

| Session | Topic | Practical evidence |
|---|---|---|
| 1 | TIMOVO service promise and driver rights | Explain fare choice, online/offline choice and accepted-trip duties |
| 2 | Respect, boundaries and passenger rights | Respond to a disrespectful or unsafe interaction scenario |
| 3 | Safe driving and vehicle condition | Identify a defect that means the vehicle must not operate |
| 4 | Pickup and identity confirmation | Demonstrate safe pickup and booking match |
| 5 | Driver-proposed fares and financial honesty | Submit an honest sample fare; explain no hidden fees |
| 6 | App use, offers and trip states | Demonstrate offer, accept, arrive, start, complete and cancel correctly |
| 7 | Location sharing and privacy | Explain when location is shared and how to protect personal data |
| 8 | Incident and emergency response | Explain when to contact local emergency services and how to report when safe |
| 9 | Accessibility and inclusion | Demonstrate respectful communication and ask before assisting |
| 10 | Property, lost items and data protection | Handle a lost-property scenario without exposing private details |
| 11 | Cancellations, disputes and support | Choose the correct escalation route without threats or retaliation |
| 12 | Vehicle care and professional development | Complete a basic pre-trip inspection demonstration |

Assessment should use realistic scenarios, explanations for incorrect answers and a retake route. Critical safety questions must be answered correctly. A pass mark should be validated before it is used. Practical orientation must use test/synthetic accounts or a controlled internal process, not fake public rides.

Training completion is not a driving licence, legal permit, insurance policy or proof that a vehicle is safe.

## 8. Mutual conduct standard

Drivers and passengers owe each other respect. Prohibit threats, violence, harassment, unwanted sexual conduct, discriminatory abuse, coercion, deliberate property damage, off-app fare pressure, doxxing and retaliation for complaints.

Apply evidence-led and proportionate review:
- A complaint is not automatic proof.
- An immediate safety risk may justify a temporary protective measure.
- The person affected should receive a fair explanation where lawful and safe.
- Give both parties a meaningful opportunity to respond.
- Provide an appeal route and preserve the original decision history.
- Do not use a low rating alone as an automatic suspension reason.

Do not penalize drivers merely for declining an offer or going offline. Review accepted-trip no-shows, avoidable cancellations and alleged misconduct in context.

## 9. Reviewer and operations responsibilities

Before formal recruitment opens, identify who will perform each role. One person may hold more than one role in a small pilot, but sensitive decisions and appeals should have appropriate separation where practicable.

| Responsibility | Minimum task |
|---|---|
| Recruitment contact | Explain the opportunity and record consent |
| Application reviewer | Check completeness and communicate next steps |
| Document reviewer | Review private documents and record evidence-based decisions |
| Vehicle inspector | Inspect the exact vehicle and record findings |
| Academy facilitator | Deliver modules and practical orientation |
| City operations lead | Confirm service area, operating hours and local readiness |
| Safety/support contact | Receive and escalate incidents during declared hours |
| Appeals reviewer | Reconsider disputed decisions independently where practicable |

Do not advertise 24/7 support unless a real rota exists. TIMOVO's current in-app emergency control opens the local emergency dialler; it does not mean TIMOVO dispatches emergency responders.

## 10. Pilot admission gate

No driver should receive live passenger requests until all applicable conditions pass:
- Driver identity and required documents approved.
- Exact vehicle approved for the relevant service.
- Training and critical-safety assessment completed.
- Practical app orientation passed.
- Driver's operating city/state and service scope accurately recorded.
- City operations and support are staffed for declared hours.
- Dispatch, stale-location, cancellation and assignment controls are tested.
- Passenger can see and confirm the exact assigned vehicle.
- Payment, refund and incident processes are ready for the service being activated.
- Privacy notice, terms, consent and retention rules are published and reviewed.
- Backup and isolated restore rehearsal is complete.
- Pilot owner and safety/operations owner explicitly sign off.

A pass in one service does not activate every other service. A pass in one city does not activate nationwide operations.

## 11. Recruitment message — approved wording for an early-interest post

> **TIMOVO — EARLY DRIVER COMMUNITY**
>
> Every Move, Elevated.
>
> TIMOVO is preparing a new mobility and logistics platform for Nigeria. We are inviting responsible drivers to express interest in joining our early driver community.
>
> We welcome interest from drivers with their own vehicle, a properly authorized partner/family vehicle, a rented vehicle or an authorized fleet vehicle.
>
> Our planned standards include fair driver-proposed fares, respectful treatment, driver and vehicle verification, safety-focused training and clear passenger/driver conduct rules.
>
> **Important:** This is an expression of interest, not a promise of immediate work, trips, earnings or launch in your city. Pilot locations and services will open only after local driver, vehicle, support and safety checks are complete.
>
> There is no unofficial payment for approval. Do not send passwords, OTPs or identity documents to anyone on WhatsApp. Formal document submission will use an approved secure process.
>
> **TIMOVO — Every Move, Elevated.**

Only publish a contact link or number that TIMOVO actually controls and can monitor. Do not invent a recruitment phone number or application URL.

## 12. Simple interest-register fields

If a controlled, access-restricted register is used temporarily, keep it to:
- Applicant reference (random internal reference, not a national ID).
- Name.
- Preferred contact.
- City/state.
- Service/vehicle class of interest.
- Vehicle arrangement category.
- Licence-held yes/no (no licence number at this stage).
- Contact consent and date.
- Date received.
- Current stage and next action.
- Date last contacted.
- Retention/deletion review date.

Do not store document images, bank details, exact home address, passwords or OTPs in this interest register. Limit access to named authorized people and delete records when the purpose expires.

## 13. Immediate next actions — no-cost and phone-compatible

1. Keep the existing Academy specification as the source policy.
2. Use the approved early-interest wording only after adding a real monitored contact route.
3. Identify whether there is a trustworthy local operations/support contact for the proposed first pilot zone.
4. Gather expressions of interest only; do not collect sensitive documents yet.
5. Prepare reviewer checklists and a short text-first training pack.
6. Keep all driver, vehicle, service-city, booking and production settings unchanged.
7. When a computer is available, complete full database/Auth/Storage backup and an isolated restore before any security migration or live workflow expansion.
8. After backup, repair and test server-side upload restrictions, safe orphan cleanup, vehicle-specific approval, review history and booking-bound vehicle confirmation in an isolated environment.

## 14. Limitations and change record

This addendum is planning material only. It does not certify Nigerian legal compliance, insurance coverage, vehicle roadworthiness, applicant eligibility, driver competence or real-world support staffing. Requirements must be reviewed for the relevant state, vehicle class and service before recruitment or operation.

No applicant list was created, no personal driver records or documents were accessed, no recruitment was started, no driver was approved or rejected, no vehicle was inspected, no training was assigned, and no code, database, Storage configuration, payment setting, service-city flag or deployment was changed.

**Decision:** proceed only with transparent expressions of interest and non-sensitive preparation. Formal document collection and live pilot activation remain gated by security, verification, support, backup and city-readiness evidence.
