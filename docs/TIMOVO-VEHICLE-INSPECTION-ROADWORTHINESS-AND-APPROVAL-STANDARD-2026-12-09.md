# TIMOVO Vehicle Inspection, Roadworthiness and Approval Standard

Date: 2026-12-09  
Repository: XpensiveMide/Timovo  
Branch: feature/timovo-live-trip-map  
Status: Proposed standard for legal, technical and operational review; not implemented or enforced  
Scope: Nigeria-first controlled pilot; each vehicle class, service and city requires separate approval  
Change boundary: Documentation only. No code, database, driver, vehicle, booking, payment, verification record, storage object, service-city setting or production deployment was changed.

## 1. Purpose and approval rule

This standard defines the minimum checks TIMOVO should require before a vehicle is allowed to carry passengers, deliver parcels or perform commercial logistics through the platform.

**A driver approval is not a vehicle approval. A vehicle approval is not a booking assignment.** Each vehicle must be individually identified, inspected, documented, approved for specific service types and kept current. The exact approved vehicle must then be bound to the booking and confirmed by the passenger where applicable.

No vehicle may be activated merely because a driver has uploaded documents or registered a vehicle record. A failed, expired, mismatched or unverified check means the vehicle remains unavailable for the affected service.

This is a platform safety standard, not a substitute for Nigerian statutory requirements, vehicle licensing, roadworthiness certification, insurance conditions or professional inspection. Legal counsel and qualified vehicle inspectors must validate the requirements for each vehicle class and state before launch.

## 2. Vehicle categories and service eligibility

Create distinct checklists and approval scopes for:
- Motorcycle / tricycle, where legally permitted for the intended service.
- Private passenger car / saloon / hatchback.
- SUV / crossover.
- Minivan / passenger van.
- Bus / larger passenger vehicle.
- Pickup / light commercial vehicle.
- Truck / heavy goods vehicle.
- Trailer / articulated combination.
- Special-purpose or executive vehicle.

Do not assume that a vehicle approved for parcel delivery is automatically approved for passenger rides, or that a passenger car is suitable for freight. The vehicle's legal class, seating, payload, dimensions, equipment, insurance and operator permissions must match the service.

## 3. Required vehicle identity record

For each vehicle, the future platform should capture and verify:
- Unique internal vehicle ID.
- Registered owner or authorized fleet relationship.
- Vehicle category and permitted service types.
- Manufacturer, make, model, year and variant where available.
- Registration/plate number and jurisdiction.
- Colour.
- VIN/chassis number and engine number only where legally necessary and securely handled.
- Current front, rear, side and interior photographs appropriate to the class.
- Seating capacity and seat-belt availability for passenger vehicles.
- Payload, load dimensions and safe loading limits for commercial vehicles.
- Relevant accessibility features, if advertised.
- Fuel/energy type where operationally relevant.
- Inspection date, inspector identity/organization and outcome.
- Document issue/expiry dates and verification status.
- Approval status, restrictions, next review date and complete decision history.

Sensitive identifiers must be access-controlled and masked in ordinary user interfaces. Do not display VIN, engine number, identity documents or owner address to passengers.

## 4. Driver and ownership checks

Before inspection:
1. Verify the driver's identity and driving licence for the relevant class.
2. Confirm the licence is valid, legible, in date and consistent with the person presenting the vehicle.
3. Verify registration and lawful authority to use the vehicle.
4. If the vehicle belongs to another person or a fleet, obtain documented permission and identify the responsible owner/fleet operator.
5. Verify required insurance for the actual commercial use and service type; do not infer commercial cover from a private policy.
6. Record any conditions, restrictions or expiry dates.
7. Ensure the driver account and vehicle record are linked through an authorized workflow.

The current driver-document workflow supports identity, driver's licence, vehicle registration and insurance records. It does not by itself prove the document is authentic, the insurance covers the intended commercial activity, or the vehicle passed a physical inspection. Human verification and audit evidence are required.

## 5. Physical inspection checklist

A qualified, authorized inspector should use a vehicle-class-specific checklist. At minimum, assess:

### A. Road safety and mechanical condition
- Braking system and parking brake.
- Steering, suspension and wheel bearings.
- Tyres: correct size/rating, tread, pressure, visible damage and matching suitability.
- Wheels, nuts/fasteners and spare wheel where applicable.
- Headlamps, brake lamps, indicators, hazard lights and reflectors.
- Windscreen, windows, mirrors and wipers.
- Horn and required warning equipment.
- Seat belts, latches and passenger restraints.
- Doors, locks, handles and safe entry/exit.
- Exhaust, fuel system, battery and visible fluid leaks.
- Engine warning indicators and obvious mechanical defects.
- Fire extinguisher, first-aid kit, warning triangle or other equipment where legally required or adopted by TIMOVO policy.
- Vehicle body integrity, sharp edges, loose panels and unsafe modifications.

### B. Passenger cabin
- Seats securely fixed and in safe condition.
- Working seat belts for every permitted passenger seat.
- Clean, dry, ventilated and free of hazardous materials.
- No exposed wiring, dangerous objects or obstructed exits.
- Safe child-restraint compatibility where a service offers it; do not advertise child-seat availability unless verified.
- Passenger capacity not exceeded.
- Air-conditioning or comfort features only where advertised, not as a substitute for safety.

### C. Motorcycle / two-wheel specific
- Helmet availability and correct fit for each permitted rider/passenger under applicable law.
- Tyres, brakes, lights, indicators, mirrors and horn.
- Chain/belt, guards, footrests and passenger seat where passenger carriage is lawful.
- Secure luggage mounting and no load that affects balance or visibility.
- No passenger service approval where local law prohibits it.

### D. Commercial, parcel and freight specific
- Payload and load dimensions verified against manufacturer/vehicle documentation.
- Cargo restraint points and straps in safe condition.
- Safe separation of people from cargo where required.
- No dangerous, prohibited or undeclared goods under platform policy.
- Load distribution and height must not impair handling, visibility or stability.
- Tail lifts, ramps, doors and loading equipment inspected where fitted.
- Refrigeration or temperature control only where advertised and verified.
- Driver holds the required class of licence and permissions for the vehicle and load.

### E. Accessibility and special equipment
- Wheelchair access, ramps, restraints and securement systems inspected by a competent person.
- Do not claim accessible transport unless the actual assigned vehicle has the required equipment and trained driver.
- Special modifications require evidence of lawful approval and competent installation.

A visual checklist is not a substitute for a statutory roadworthiness test or specialist mechanical inspection. Any defect requiring professional diagnosis must be referred to a qualified provider.

## 6. Inspection outcomes

Use explicit states:
- **Draft:** vehicle information incomplete; not bookable.
- **Submitted:** awaiting document and physical checks; not bookable.
- **Inspection required:** documents may be present but physical inspection is outstanding.
- **Approved:** checks passed for named service types until a defined expiry/review date.
- **Conditionally approved:** only for narrowly defined non-safety-critical conditions with an owner and deadline; never use for a defect that compromises safety or legality.
- **Rejected:** does not meet the standard; not bookable.
- **Suspended:** approval paused due to expiry, report, defect, recall, mismatch or investigation.
- **Expired:** required evidence or inspection is no longer current.
- **Retired:** vehicle permanently removed from service.

Only the Approved state should be eligible for dispatch, and only for the explicitly approved service types and operating area. Conditional approval must never silently pass a hard safety gate.

## 7. Defect severity and immediate action

| Severity | Examples | Required action |
|---|---|---|
| Critical | Brake/steering failure, unsafe tyre, fuel leak, structural damage, missing required restraint, invalid licence/insurance, suspected identity tampering | Reject or suspend immediately. Do not dispatch. Refer to qualified repair/authority as appropriate. |
| Major | Defect that may compromise safe operation or legal compliance, damaged lights, serious visibility issue, unsafe door/seat | Suspend affected service until repaired and re-inspected. |
| Minor | Non-safety cosmetic issue that does not breach legal requirements or advertised condition | Record, set a correction deadline and verify closure; no misleading listing. |
| Advisory | Wear or maintenance item not currently affecting safe operation | Record and schedule follow-up; inspector sets appropriate review interval. |

If an inspector is uncertain whether a defect is safety-critical, treat it as a stop-service issue pending qualified assessment.

## 8. Photographic evidence and inspection integrity

- Capture clear, current images of the actual vehicle, not stock images.
- Include enough views to identify body condition, plate and relevant equipment.
- Avoid capturing bystanders, private documents or home interiors unnecessarily.
- Record inspection date/time, inspector identity, location at an appropriate level and checklist result.
- Prevent reuse of one vehicle's photos for another record.
- Where possible, compare the vehicle physically with registration details and the recorded VIN/chassis identifier.
- Store inspection evidence in private, access-controlled storage.
- Keep an audit trail of upload, review, approval, suspension and replacement.
- Do not let the driver self-approve their own vehicle.

The existing private driver-document bucket lacks server-side file-size and MIME restrictions in the reviewed configuration. Those controls, safe replacement/deletion, orphan cleanup and evidence retention must be addressed before collecting expanded inspection evidence. Do not upload new sensitive records as part of this documentation task.

## 9. Inspection frequency and event-triggered reinspection

Set the inspection interval only after legal and insurer review. As a proposed internal baseline for pilot design:
- Full pre-activation inspection before first approval.
- Document expiry checks before the expiry date; automatic suspension when a mandatory document expires.
- Periodic physical inspection at a defined interval based on vehicle class, mileage, usage and applicable law.
- Reinspection after a serious incident, major repair, material modification, ownership change, plate change, or credible safety complaint.
- Spot checks under a documented, fair and privacy-conscious process.
- Reinspection when vehicle identity or condition cannot be reconciled.

The proposed interval is not a statutory rule. Qualified local advisers must determine the actual schedule. Do not extend an approval merely because a driver has an active account.

## 10. Booking-specific vehicle assignment and passenger confirmation

The current reviewed system does not bind a vehicle ID to each booking. The customer-facing details flow selects the driver's most recently created vehicle, which may not be the vehicle actually used for that trip. This is a safety-critical gap.

Required future flow:
1. Driver receives an eligible request.
2. Driver selects one of their currently approved vehicles that is suitable for the service and location.
3. Server validates that vehicle approval is current and not suspended, and that its service class matches the booking.
4. The system creates an immutable assignment snapshot: vehicle ID, make/model, colour, plate, vehicle photo reference and approval version/time.
5. Passenger sees the assigned driver's identity and exact vehicle details before pickup.
6. Passenger explicitly confirms or rejects the assignment.
7. Driver cannot start the trip until the assignment is confirmed.
8. Any vehicle substitution invalidates the prior confirmation and requires a new passenger confirmation.
9. Every change, rejection and confirmation is timestamped and auditable.

Do not reveal a passenger's exact home address to a driver before the booking needs it. Do not show another driver's vehicle documents or private owner information.

## 11. Vehicle change, repair and suspension

A driver must report a material change in vehicle, registration, ownership, insurance, licence class, seating, payload or safety condition before using the vehicle again.

- A replacement vehicle is a new approval subject, even if it belongs to the same driver.
- A repaired vehicle with a critical defect requires reinspection and documented clearance.
- A suspended vehicle cannot receive new work or be assigned to an accepted booking.
- If suspension occurs during an active trip, prioritize safe completion or safe handover; do not strand a passenger or pressure a driver to continue in an unsafe vehicle.
- A booking reassignment must use a newly approved vehicle and passenger reconfirmation.
- Keep previous approval records for audit; do not overwrite the old decision as if it never happened.

## 12. Fair review, complaints and appeals

- Drivers must be told the specific failed checklist items and what evidence can resolve them.
- Provide a correction and reinspection route.
- Allow a review by a different authorized reviewer where practical.
- Do not accept gifts or payments to pass an inspection.
- Do not retaliate against a driver who reports a genuine defect or refuses an unsafe trip.
- A vehicle may be immediately suspended where safety requires it, but the decision and evidence must be recorded and reviewed promptly.
- Separate safety decisions from unrelated rating or commercial disputes.

## 13. Technical controls required before activation

The future implementation should include:
- A first-class vehicle approval record and per-service eligibility.
- Secure document metadata and expiry enforcement.
- Private evidence storage with server-side MIME/size restrictions.
- Inspector/reviewer role separation and audit history.
- Server-side validation on every booking, offer, acceptance and trip-start transition.
- Booking-bound vehicle assignment and immutable snapshot.
- Passenger confirmation/rejection and re-confirmation on substitution.
- Automatic suspension for mandatory expiry or critical safety event.
- Safe notification and retry workflow.
- Tests for forged client state, stale approvals, multiple vehicles, expired insurance, vehicle substitution, concurrent assignment and rejected confirmation.
- No client-side-only approval flag or hidden UI check as a security boundary.

No database schema, Storage policy, front-end code or booking flow was changed by creating this document.

## 14. City and service activation gates

A city must pass vehicle readiness separately for each service:
- Approved vehicles exist in the exact operating area.
- Each vehicle is approved for the service type.
- Driver licence and commercial-use insurance requirements are verified.
- Vehicle inspection capacity and reinspection route exist.
- Driver and passenger vehicle confirmation works.
- Breakdown and incident response coverage is truthful.
- Support is staffed for the hours advertised.
- Payment/refund and cancellation controls are tested where payment is enabled.
- Backup/restore and privacy/legal reviews are complete.

An active city flag, a registered driver, or an uploaded vehicle document is not proof of roadworthy service capacity.

## 15. Pilot inspection operations

Before the first controlled pilot:
1. Appoint a vehicle-safety owner.
2. Select qualified inspection partners or qualified inspectors.
3. Approve class-specific checklists with legal and insurance advisers.
4. Train inspectors on evidence, conflicts of interest and defect severity.
5. Conduct a small set of supervised inspections using test records before real onboarding expands.
6. Audit a sample of approvals and rejected vehicles.
7. Define safe reinspection and appeal routes.
8. Keep a current register of approved vehicles, service scopes and expiry dates.
9. Stop dispatch when a critical check fails or cannot be verified.

Do not recruit a large fleet or advertise a city launch before inspection capacity and support coverage are ready.

## 16. Metrics and quality controls

Track:
- Vehicles submitted, inspected, approved, rejected, suspended and expired by class/service.
- Critical and major defects found.
- Reinspection completion and time to clear defects.
- Expired-document blocks and attempted dispatches.
- Vehicle mismatch reports and substitutions.
- Inspection overturns and appeals.
- Inspector quality checks and conflict disclosures.
- Incidents by vehicle class and age/usage where lawfully available.

Use metrics to improve safety and inspection quality, not to pressure inspectors to approve more vehicles.

## 17. Launch decision

**NO-GO for dispatch of any vehicle whose identity, legal eligibility, required documents, roadworthiness and service suitability have not been verified.** The exact vehicle must be bound to the booking and shown to the passenger before boarding, with re-confirmation after any substitution.

This standard remains a proposal until the required legal review, qualified inspection process, secure technical controls, operational staffing and pilot tests are complete. It does not certify any existing driver or vehicle.

## 18. Related project reviews

- TIMOVO-DRIVER-VERIFICATION-AND-DOCUMENT-STORAGE-SAFETY-REVIEW-2026-12-09.md
- TIMOVO-TRIP-JOURNEY-AND-VEHICLE-IDENTITY-SAFETY-REVIEW-2026-12-09.md
- TIMOVO-CITY-BY-CITY-OPERATIONAL-READINESS-AND-LAUNCH-GATES-REVIEW-2026-12-09.md
- TIMOVO-DRIVER-CODE-OF-CONDUCT-AND-PASSENGER-PROTECTION-POLICY-2026-12-09.md

## 19. Change record

Documentation only. No live user data, driver documents, vehicle records, bookings, payments, secrets, database objects, Storage objects, service-city flags, application code or production deployment were changed.
