# TIMOVO Fleet Safety, Vehicle Defect, Breakdown, Accident and Roadside Support Workflow

**Date:** 2026-12-09  
**Branch:** feature/timovo-live-trip-map  
**Status:** Operational safety specification — not a live emergency or roadside service

## 1. Safety promise and limits

TIMOVO must make it easy for drivers, passengers and fleet owners to report danger, defects, breakdowns and accidents. It must not imply that an emergency report automatically summons police, ambulance, fire service, towing or a staffed TIMOVO response team.

The current app's emergency action was reviewed as a phone dial to Nigeria's 112 emergency number. It does not itself contact or dispatch emergency services. The product must label this honestly and never describe it as a monitored TIMOVO emergency centre.

For immediate danger, users should contact the appropriate local emergency service directly. In Nigeria, 112 is commonly used as the national emergency number, but availability and response can vary by location and network. The app should not delay a call while uploading a report.

## 2. Safety event categories

Use distinct categories so a routine defect is not confused with an emergency:
- Immediate danger: collision with injury, fire, violence, medical emergency, immediate threat.
- Roadside breakdown: vehicle cannot continue safely, tyre failure, mechanical/electrical fault, overheating.
- Safety defect: brake, steering, tyre, lights, seatbelt, door, structural or other roadworthiness concern.
- Vehicle identity mismatch: plate, make/model, colour or photo does not match the passenger-approved vehicle.
- Unsafe conduct: reckless driving, harassment, threats, impairment concern or coercion.
- Property/security incident: theft, lost property, attempted theft or cargo tampering.
- Insurance/claims notification.
- Near miss.

Each report must capture the reporter's category, time, trip/vehicle reference if applicable, approximate location only with permission, short description, urgency and safe contact method. Do not force a user to provide a long narrative during an emergency.

## 3. Immediate user guidance

### Passenger or driver during immediate danger
1. Move to a safer location if possible without creating additional risk.
2. Contact local emergency services directly where needed; do not wait for TIMOVO.
3. Do not confront an aggressor or attempt unsafe roadside repairs.
4. Share location with trusted contacts or emergency responders if safe and available.
5. Use TIMOVO's report flow when safe; the report is not a substitute for emergency response.

### Vehicle breakdown
1. Stop in a safe place away from moving traffic where possible.
2. Use hazard lights and warning equipment only where safe and lawful.
3. Keep passengers away from traffic and unsafe vehicle areas.
4. Do not continue driving where brakes, steering, tyres, smoke, fire or structural safety may be compromised.
5. Contact emergency services for fire, injury or immediate danger.
6. Request towing/repair from a real provider using the contact details shown; TIMOVO must not imply a provider is dispatched unless the provider confirms.

## 4. Driver defect reporting and dispatch hold

A driver must be able to report a defect without owner or manager retaliation.

Workflow:
1. Driver selects the exact vehicle and defect category.
2. App asks whether the vehicle is currently on a trip or stationary.
3. Driver can submit a brief report, optional photo and location permission.
4. Server creates a case and returns a case reference.
5. If the report indicates a potentially critical safety defect, the server places the vehicle or affected service into a dispatch hold.
6. The driver receives a clear message: do not accept new trips using this vehicle until it is cleared.
7. Existing active trips are handled with passenger safety and continuity rules; no abrupt unsafe abandonment.
8. Owner/manager is notified only to the extent authorized and necessary.
9. A qualified reviewer assesses evidence and may request inspection/repair proof.
10. Reinstatement requires authorized review and an auditable clearance decision; the owner or driver cannot self-clear a safety hold.

The dispatch hold must be enforced by database/server eligibility checks, not merely a disabled button in the frontend.

## 5. Defect severity and response handling

Suggested severity classes:
- Critical: brakes, steering, tyre integrity, fire/electrical hazard, seatbelt/door safety failure, structural damage, suspected unsafe vehicle identity. Block affected vehicle/service from new dispatch immediately.
- High: material defect requiring prompt inspection; hold affected service or vehicle based on qualified assessment.
- Routine: non-safety issue; create maintenance task and due date without misrepresenting roadworthiness.

An AI classifier may suggest a category but cannot make the final clearance decision. False positives and false negatives must have a human review route. Never downgrade a driver's safety report solely because a fleet owner disputes it.

## 6. Breakdown during an active trip

1. Driver stops safely and informs passenger through in-app communication where possible.
2. Driver reports breakdown against the active booking and vehicle.
3. Passenger sees a neutral explanation and available next steps.
4. Dispatch/support may seek a replacement vehicle only if a real eligible driver/vehicle is available.
5. Passenger must see and explicitly approve the replacement vehicle identity before travel resumes.
6. If no safe replacement exists, follow the published cancellation/refund and passenger assistance policy.
7. Original driver must not be penalized automatically for a genuine mechanical failure.
8. Record trip status, timestamps, vehicle, replacement decision, passenger consent and any fare adjustment.
9. Do not show an invented replacement ETA or towing arrival time.

A vehicle swap cannot silently preserve passenger consent from the original vehicle.

## 7. Accident workflow

### Immediate response
- Prioritize life safety and local emergency responders.
- Do not encourage drivers or passengers to admit legal liability in the app.
- Do not ask users to collect evidence where it would expose them to danger.
- Capture only necessary information after users are safe.

### Case creation
Record:
- unique case ID;
- linked booking, driver, passenger and vehicle where applicable;
- incident time and report time, separately;
- location source and precision/consent;
- incident type and reported severity;
- injury/property-damage indicators;
- emergency services contacted by user, if disclosed;
- witness contact only with consent;
- photos/documents with restricted access;
- case owner, next action and review deadline.

### Case progression
Proposed states: reported, triage, evidence requested, insurer/provider notified, assessment, decision, closed, reopened. This is a proposed workflow, not current application status support.

Never label a case insurer-notified until a real notification is sent and acknowledged. Never state a claim is accepted or paid until confirmed by the insurer/administrator.

## 8. Insurance and claims boundaries

Before TIMOVO advertises insurance protection, it must verify:
- insurer/underwriter identity and authorization;
- exact covered vehicle classes and service types;
- policy territory and operating-use coverage;
- eligible drivers and passengers;
- exclusions, excess/deductible and limits;
- policy start/end and renewal;
- claims administrator and real contact channels;
- notification deadlines and evidence requirements;
- whether owner-provided policies cover an authorized fleet driver;
- how coverage applies to parcels/cargo and commercial logistics.

The app must show the actual policy summary and who is covered. Do not use broad phrases such as “every trip insured” without contractual proof. TIMOVO is not an insurer merely because it stores insurance documents.

## 9. Roadside assistance provider integration

A future roadside partner must pass:
- legal/business identity checks;
- service-area and hours verification;
- towing capability checks;
- price disclosure and user consent;
- response-time evidence before any ETA promise;
- escalation contact and complaint process;
- provider insurance and safety review;
- data protection and limited location access;
- test dispatch and cancellation process.

Proposed dispatch lifecycle: request created, provider offer, user accepted, provider confirmed, en route, arrived, service started, completed. Alternative states: cancelled, provider unavailable, failed, disputed.

Only a provider-confirmed event may show a confirmed dispatch or provider ETA. A request sent is not an accepted job.

## 10. Roles and access controls

- Passenger: own trip incidents, own reports and case updates relevant to them.
- Driver: reports they submit, own vehicle defect cases and trip safety instructions.
- Vehicle owner: vehicle maintenance/eligibility actions and only incident details required for contractual responsibilities.
- Fleet manager: scoped asset status and assigned operational tasks; no unrestricted passenger/driver private data.
- TIMOVO safety reviewer: assigned case and necessary evidence.
- Claims handler: only cases assigned for claims processing.
- Emergency responders: no automatic account access; information is shared by the user or under a lawful process.

All access must be enforced server-side, audited and revocable. Hiding a page or menu is not security.

## 11. Privacy and evidence retention

- Ask for location only when needed and explain why.
- Keep precise incident location restricted to people who need it.
- Store evidence in a private bucket with short-lived authorized access.
- Do not put raw identity documents in incident attachments.
- Do not expose private evidence in public vehicle images or owner dashboards.
- Log evidence access and export.
- Define retention, deletion holds and legal preservation before launch.
- Preserve safety-case history against silent deletion; handle account closure and statutory retention through a documented process.
- Do not record calls or video by default. Any recording requires clear notice, lawful basis, consent where required, restricted access and retention rules.

## 12. Communications and user expectations

Every safety screen must distinguish emergency service contact, user-submitted report, automated acknowledgement, human-reviewed case, provider dispatch confirmation and insurer/claims acknowledgement.

Suggested truthful status copy:
- “Report received. This does not mean emergency services have been contacted.”
- “No roadside provider has confirmed this request yet.”
- “Vehicle temporarily blocked from new trips while the safety report is reviewed.”
- “Replacement vehicle not confirmed. Please do not continue until the new vehicle is shown and approved.”
- “TIMOVO has not confirmed insurance coverage for this incident.”

Do not promise 24/7 support, immediate response or guaranteed towing until staffed operations and provider contracts demonstrate it.

## 13. Operational readiness requirements

Before launch, TIMOVO must have:
1. staffed safety ownership and escalation rota for advertised hours;
2. verified emergency and roadside contact information by operating city;
3. documented triage severity and decision authority;
4. vehicle dispatch-hold enforcement and clearance audit;
5. active-trip passenger communication and replacement workflow;
6. insurer/claims partner contract if insurance is advertised;
7. roadside provider contracts and live confirmation integration if assistance is advertised;
8. case management with immutable history and evidence access audit;
9. response-time measurement and service-level reporting;
10. trained support staff and tested incident simulations.

If these are not available, show self-help guidance and transparent limitations instead of pretending a support service exists.

## 14. Acceptance tests

1. Critical brake defect blocks new offers and dispatch at server level.
2. Driver can report defect without owner approval.
3. Owner cannot clear a TIMOVO safety hold.
4. Routine cosmetic issue does not automatically suspend unrelated services.
5. A driver report creates an auditable case even if a notification provider fails.
6. Notification failure does not roll back the safety report.
7. Active trip breakdown does not silently mark trip complete.
8. Passenger approves a replacement vehicle identity before trip resumes.
9. No replacement ETA appears without live provider/driver confirmation.
10. Emergency dial action clearly states it contacts the phone dialer, not TIMOVO dispatch.
11. Case receipt is not mislabeled as emergency service response.
12. Insurer notification/acceptance is never fabricated.
13. Precise location/evidence is visible only to authorized roles.
14. Manager sees only cases within delegated asset scope.
15. Reopened cases preserve earlier events and decisions.
16. Provider failure/cancellation is recorded and user is not charged without a valid disclosed basis.
17. Existing driver, passenger, trip and payment workflows continue to function.
18. Safety review decisions and access are audited.

## 15. Current status and explicit non-actions

**NO-GO for claiming a monitored emergency centre, guaranteed roadside response, insurance coverage or automatic claims settlement.**

The reviewed application has an emergency dial action to 112 but no verified staffed emergency desk or integrated dispatch. A complete case-management, roadside provider, insurance and claims service has not been demonstrated.

This document is a workflow specification only. No emergency contact, roadside partner, insurer, SLA or coverage promise was invented. No SQL, RPC, RLS, storage bucket, notification provider, frontend, payment or deployment changes were made. Existing accounts, trips and verification records remain untouched.
