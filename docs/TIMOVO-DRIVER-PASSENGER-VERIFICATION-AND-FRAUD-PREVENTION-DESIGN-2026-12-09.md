# TIMOVO Driver and Passenger Verification, Vehicle Approval and Fraud Prevention — Additive Design Specification

**Date:** 2026-12-09  
**Status:** Design only; no application, database, Storage, account, payment or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Related designs:** Vehicle Identity and Assignment; Trust, Safety and Community Operations; Booking/Trip Authorization Code Review

## 1. Executive decision

TIMOVO should use a layered trust model. Verify drivers and each vehicle before either can receive trip assignments. Give passengers a low-friction baseline verification, then request additional checks only where a defined risk, payment, legal requirement or service type justifies them. Before a driver starts a trip, the passenger must be shown and must acknowledge the exact approved vehicle assigned to that booking.

A profile badge must describe exactly what was checked and when. It must not imply a government guarantee, criminal-record clearance, continuous monitoring or a safety guarantee. No automated score or single document mismatch should silently and permanently reject a person. High-impact decisions require human review, recorded reasons and an appeal route.

This is a proposed target state. It is not evidence that the current TIMOVO app performs these checks.

## 2. Existing implementation facts that constrain the design

Read-only inspection of the current feature branch and Supabase schema found:

- Driver approval currently requires approved identity, driver's licence, vehicle-registration and insurance documents, and at least one registered vehicle.
- The approval process approves a driver, not each individual vehicle record.
- The current `vehicles` record includes driver, type, make, model, plate and creation time; it has no verified colour, photo, per-vehicle review status, active/retired state or booking reference.
- `driver_offers` has no vehicle reference. `bookings` has no assigned-vehicle reference or passenger vehicle-acknowledgement fields.
- The assigned-driver details RPC checks that the requesting passenger owns the active booking, but returns the driver's most recently created vehicle rather than a vehicle selected for that booking.
- The driver vehicle form currently collects type, make, model and plate; it does not collect colour or a vehicle photo, and drivers do not select a vehicle when making an offer.
- Existing profile verification and account records must be preserved. This proposal is additive and must not erase, overwrite or reinterpret historic approvals.

These findings mean a badge or front-end-only vehicle picker would not solve the core trust problem. The database transaction and server-side authorization must bind the actual approved vehicle to the accepted booking.

## 3. Verification tiers

### 3.1 Passenger accounts

**Tier P0 — required baseline for ordinary accounts**
- Confirm email address.
- Verify control of a mobile phone number using a one-time code before the first booking that requires phone contact.
- Rate-limit code requests and attempts; avoid revealing whether an email or phone belongs to another account.
- Collect only the profile information needed to provide the service and contact the passenger.
- Offer a clear recovery process for lost phone numbers and inaccessible email accounts.

**Tier P1 — step-up verification when justified**
Use only for a defined reason, such as a higher-risk service, repeated credible account abuse, a legally required check, a high-value business arrangement or a payment provider's requirement. Explain why the extra check is requested, what is collected, who reviews it, and how long it is retained. Prefer a lower-data method where it achieves the same assurance.

**Tier P2 — business or regulated workflow**
For business accounts, verify the organisation and authority of its representative only to the level required by the service and applicable law. Keep organisation evidence separate from personal passenger identity evidence.

Do not make a government identity document, selfie biometric or facial-recognition scan mandatory for every ordinary passenger ride by default. Do not collect passenger biometrics merely to display a trust badge.

### 3.2 Driver accounts

Driver onboarding must verify the person, eligibility to drive, and the right to use the vehicle. Required checks before a driver can receive live offers:

1. Verified email and phone.
2. Government-issued identity document appropriate to the accepted Nigerian onboarding policy; capture only the minimum fields needed.
3. A live selfie/manual likeness check against the identity document, using a documented human review process at pilot stage. Do not introduce automated facial recognition or liveness vendor costs without a separate lawful, privacy and accuracy assessment.
4. Valid driver's licence with category/vehicle compatibility and expiry recorded.
5. Driver profile name and identity consistency; explain legitimate name differences and provide manual correction.
6. Driver acceptance of conduct, privacy, safety, fare and vehicle-substitution rules.
7. A completed reviewer decision, reviewer identity, timestamp, evidence references and reason code.

A driver is not approved merely because a document file was uploaded. Each required document must be reviewed and have an explicit status.

### 3.3 Per-vehicle approval

Every vehicle must be separately registered and reviewed, even if its driver has already been approved.

Capture:
- vehicle type and service category;
- make, model, model year where relevant;
- colour as it appears in daylight;
- registration/plate number, including a normalised comparison form while preserving the original display form;
- current vehicle registration evidence;
- insurance evidence and expiry, where legally required for the service;
- clear current exterior photos showing the vehicle and plate; additional angles where required;
- ownership or lawful-authorisation evidence if the driver is not the registered owner;
- vehicle inspection/roadworthiness evidence where required by law or the approved pilot policy.

The review must check that submitted evidence corresponds to the same vehicle, plate, colour and person/authorised operator. A vehicle can be pending, approved, rejected, suspended or retired. Only approved, active, in-date vehicles may be offered for a compatible booking.

### 3.4 Status and expiry rules

Use explicit states rather than a single boolean:
- `not_submitted`
- `pending_review`
- `needs_correction`
- `approved`
- `expired`
- `suspended`
- `rejected`
- `retired`

Store document type, issuer/authority where appropriate, issue/expiry dates if present, reviewer, decision timestamp and a controlled reason code. Do not store more document data than required. Send advance reminders for expiry; after expiry, block only the activity that depends on that credential. A renewed document must be reviewed before restoring eligibility.

## 4. Exact vehicle-to-booking workflow

1. Driver registers one or more vehicles. Each vehicle remains unavailable for offers until its individual review is approved.
2. Driver marks an approved vehicle active and available for the relevant service. A driver may not offer a vehicle owned by another driver account.
3. When responding to a booking, the driver selects one eligible vehicle. The offer stores both driver and vehicle references.
4. Server-side offer validation checks ownership, active/approved status, compatible type, service area, driver approval/availability and booking state.
5. When the passenger accepts the offer, the acceptance transaction locks the booking, offer, driver and selected vehicle; rechecks every condition; and atomically stores the exact assigned vehicle on the booking. If any check fails, acceptance fails safely and the passenger sees that the offer is no longer valid.
6. The passenger sees a booking-specific vehicle card containing the vehicle photo, make/model, colour, vehicle type and registration plate, plus the assigned driver's verified profile identity. Do not show sensitive identity documents.
7. Passenger explicitly confirms: “This is the vehicle I expect for this trip.” Record actor, timestamp and the exact vehicle ID/version confirmed.
8. Driver cannot mark arrived/start the trip until the required passenger acknowledgement is recorded. Provide an accessible exception workflow for a passenger unable to use the app; it must be handled by an authorised operator with a reason and audit trail, not silently bypassed.
9. If the vehicle changes for any reason, the trip is paused before pickup/start. The replacement must itself be approved, active and compatible. The passenger receives the new details and must confirm again. Preserve the old and new vehicle references and the reason in an append-only substitution history.
10. If the passenger declines or the vehicle does not match, provide a safe cancel/report path and route the event to operations. Do not pressure the passenger to board.

Never rely on “latest vehicle” lookup after assignment. The booking must always resolve to its own assigned vehicle record. Existing historic bookings without an assigned vehicle remain readable and must not be backfilled by guessing.

## 5. Proposed additive data model (not executable SQL)

Names below are conceptual. Confirm exact schema, constraints, migration order and trigger interactions against the complete migration history and a verified isolated restore before writing SQL.

### Driver verification
A verification case or set of typed evidence records should identify:
- driver/account ID;
- check type and evidence object reference;
- status and controlled reason code;
- submitted/reviewed timestamps;
- reviewer ID;
- expiry date where applicable;
- version and re-submission relationship.

Keep the driver's operational status separate from individual evidence statuses. A driver is eligible only if all required current checks pass.

### Vehicle additions
Add conceptual fields for:
- colour;
- private photo object path;
- review status and decision metadata;
- active/retired state;
- evidence references and expiry;
- version number or updated-at value used for passenger acknowledgement.

### Offer and booking binding
- Add nullable `vehicle_id` to `driver_offers` for safe legacy rollout.
- Add nullable `assigned_vehicle_id` to `bookings`.
- Add passenger confirmation actor/time and confirmed vehicle version/ID.
- Add a vehicle substitution history table with booking, old/new vehicle, reason, actor, timestamp and passenger reconfirmation.
- Enforce vehicle ownership, including a composite constraint or equivalent transaction-level check; a foreign key to vehicle ID alone does not prove that the selected vehicle belongs to the offering driver.
- Restrict updates so a driver cannot alter a booking's assigned vehicle directly from the client.

### Evidence and review history
Prefer append-only decision/audit events over overwriting the only record of a past approval. Record who changed a status, the prior/new status, reason code, evidence version and time. Avoid copying document contents into logs.

## 6. Fraud prevention and integrity controls

Use layered signals and human review, not automatic guilt decisions.

**Identity and document integrity**
- Detect duplicate identity/document references across accounts using a privacy-preserving normalised fingerprint where lawful and necessary.
- Check document completeness, expiry and consistency; flag suspicious edits, mismatched names or dates for review.
- Never expose raw identity numbers or document images in logs, analytics, support dashboards or public profiles.
- Provide a correction and appeal route for transliteration, name-order, spelling and legitimate ownership/authorisation differences.

**Vehicle integrity**
- Enforce plate uniqueness in the database and review possible duplicate/clone cases.
- Compare plate, colour, make/model and vehicle images with registration evidence.
- Re-review material vehicle edits; changing plate, owner, colour or core identity must invalidate prior approval until reviewed.
- Prevent an unapproved or retired vehicle from being attached to an offer or active booking.
- Recheck vehicle status at offer submission, offer acceptance and trip start to close timing/race gaps.

**Account and transaction abuse**
- Rate-limit OTP, sign-up, login, password recovery, offer, cancellation and report endpoints.
- Detect bursts of duplicate accounts, repeated failed verifications, unusual device/account patterns, repeated payment references and suspicious booking/cancellation patterns.
- Use idempotency keys and server-side uniqueness for payment/booking actions; do not trust browser return pages as proof of payment.
- Apply proportionate temporary holds only where risk warrants them; preserve access to appeal and safety reporting.
- Do not treat shared devices, shared addresses, low-end phones, network changes or a single IP address as proof of fraud.

**Operational controls**
- Maintain a review queue with priority, case owner, evidence checklist, decision reasons and escalation.
- Separate the person submitting a document from the person approving high-risk exceptions where staffing permits.
- Require a second reviewer for overrides, manual identity exceptions and high-risk vehicle substitutions.
- Record all privileged access to identity documents and vehicle evidence.

## 7. Privacy, security and data retention

- Store identity, licence, insurance and vehicle-registration files in private Storage buckets, not public buckets.
- Use narrow RLS and Storage policies tied to the authenticated owner and authorised reviewer role. Do not rely on hidden UI controls.
- Deliver evidence to reviewers using short-lived signed URLs or a secure in-app review surface. Do not expose permanent public URLs.
- Keep public passenger-facing vehicle photos separate from private identity/registration documents. A public vehicle photo must not contain visible personal documents, home addresses or bystanders where avoidable.
- Restrict access to the minimum role and case assignment needed. Log sensitive evidence access.
- Define retention and deletion schedules by evidence type and applicable Nigerian law/regulatory obligations. Keep only what is necessary for active eligibility, disputes, safety and lawful recordkeeping; document any legal hold.
- Encrypt data in transit and at rest through the platform's supported controls; never place secrets or private documents in the public GitHub repository.
- Provide clear privacy notices, purpose limitation, consent where required, correction requests and a contact route for privacy complaints.
- Before selecting any external identity-check vendor, assess data location, subprocessors, breach notification, retention, deletion, accessibility, total cost and whether the service is genuinely necessary.

## 8. Human review, fairness and appeals

- A pending check is not a failed check.
- Rejection must include a specific, understandable reason and what evidence could correct it.
- A mismatch or automated fraud signal should trigger review, not automatic permanent suspension.
- Provide an appeal channel and record the appeal outcome and reviewer.
- Distinguish deliberate fraud from missing, expired, unreadable or inconsistent documents.
- Provide reasonable manual support for users with older phones, poor connectivity, accessibility needs or document capture difficulties.
- Do not discriminate based on ethnicity, religion, gender, disability, income, neighbourhood or device quality.
- Apply the same standards to all drivers in the same service class and to passenger conduct reports regardless of status.

## 9. User-facing badges and explanations

Use narrow, factual labels:
- “Phone verified”
- “Identity checked by TIMOVO”
- “Driver documents reviewed”
- “Vehicle approved”
- “Vehicle confirmed for this booking”

Show “last checked” or expiry information where it helps. Do not use “100% safe”, “government certified”, “criminal-free”, “fully trusted” or similar claims unless a specific competent authority actually provides that certification and the exact scope is documented.

The passenger's booking screen must show the assigned vehicle, not a generic driver profile vehicle. Keep the plate legible and the photo recent. Show the confirmation state clearly.

## 10. Low-cost pilot sequence

The project has a zero-cost constraint. Do not add a paid KYC vendor, paid storage tier, new paid infrastructure or billing commitment as a prerequisite.

1. Document the manual review process and reviewer checklist using existing approved tools.
2. Confirm existing private Storage configuration and access policies before uploading any new evidence. Do not assume the current profile-photo bucket is suitable for identity evidence.
3. Complete the database/Auth/Storage backup and isolated restore gates first.
4. Implement schema additions in a disposable test environment only; preserve legacy records.
5. Add driver vehicle registration fields and reviewer workflow.
6. Add vehicle selection to offers and server-side booking binding.
7. Add passenger vehicle card and acknowledgement, substitution flow and audit trail.
8. Run synthetic multi-user, multi-vehicle, expiry, mismatch, duplicate-plate, unauthorized-read/write, race-condition, cancellation and legacy-booking tests.
9. Run a staff-only pilot with no public dispatch; verify the manual review queue is actually staffed.
10. Only then consider a tightly limited city pilot, with transparent availability and safety-support hours.

If the existing free-tier storage or manual process cannot safely support evidence handling, pause collection and pilot onboarding rather than making sensitive files public or promising checks that cannot be completed.

## 11. Required test cases before release

- Passenger A cannot view Passenger B's identity evidence or private profile fields.
- Driver A cannot read, change or attach Driver B's vehicle or documents.
- An approved driver with a pending/rejected/expired vehicle cannot offer it.
- A driver cannot offer a vehicle that is incompatible with the booking's requested service/type.
- Two concurrent acceptances cannot assign the same booking twice or attach a vehicle belonging to a different driver.
- A vehicle suspended after offer creation cannot be accepted or started.
- Passenger sees exactly the vehicle ID bound to the booking, even when the driver owns multiple vehicles.
- Passenger acknowledgement is tied to that vehicle version; a material edit or substitution invalidates the acknowledgement.
- Driver cannot start a trip before confirmation or authorised, audited exception.
- Vehicle substitution requires a new approval check and passenger reconfirmation.
- Legacy bookings with no assigned vehicle remain accessible and are not assigned a guessed vehicle.
- Expired licence/insurance blocks only the relevant driver activity and reactivation requires review.
- Reviewers can access only assigned/authorised cases; every evidence view and decision is audited.
- Duplicate or suspicious evidence triggers review and appeal, not automatic permanent rejection.
- All tests use synthetic accounts and vehicles in an isolated environment; no real passenger/driver records or live trips are altered.

## 12. Decisions still required

Before implementation, product owner and legal/privacy review must confirm:
1. Exact driver identity and licence evidence policy, accepted document types and manual likeness-check procedure.
2. Which vehicle classes/services require inspection or additional insurance evidence.
3. Required document retention periods and legal basis.
4. Whether passenger step-up checks are needed for any specific service/payment class.
5. Who will review evidence, during what published hours, and who handles appeals.
6. What to do when a passenger cannot use the confirmation UI at pickup.
7. Whether old driver approvals need re-review before the first public pilot.

## 13. Release gates and non-actions

Implementation remains blocked until:
- a complete database backup is obtained;
- Auth export/recovery is addressed safely;
- Storage object bytes are backed up;
- a restore is completed and verified in an isolated environment;
- migration history and all relevant triggers/RLS policies are reviewed there;
- the synthetic authorization and workflow tests pass;
- a rollback plan and staffed manual review process exist.

**No actions were taken on production.** This specification does not create tables, alter RLS, upload documents, change user verification, modify bookings, add paid services, deploy code or activate nationwide operations. Existing accounts, profiles, bookings, messages and verification records are to be preserved.
