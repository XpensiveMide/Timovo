# TIMOVO driver onboarding and verification playbook

This is an operations checklist for the current production schema. It does not approve applicants, change records, or authorize trips.

## 1. Explain the application honestly

- A driver may register interest before owning a vehicle. The profile supports `own_vehicle`, `partner_vehicle`, `rented_leased`, and `no_vehicle` arrangements.
- A `no_vehicle` applicant is not dispatch-ready. Do not mark the driver available or promise a trip until an eligible vehicle is linked and approved.
- A driver must choose an operating state and city that is an active Nigerian TIMOVO service city. A city directory entry alone does not mean service is active there.
- Driver-set fares are subject to passenger acceptance and the server-side eligibility checks.

## 2. Driver identity and licence review

Before approving a driver, verify all of the following in the private verification workflow:

- Identity document submitted and reviewed as approved.
- Driver licence submitted under document type `drivers_license`, approved, and not expired.
- For a driver operating in Ekiti with an approved motorcycle, the current Ekiti motorcycle riding permit must also be submitted under `ekiti_riding_permit`, approved, and unexpired. The app requires its expiry date; an expired or rejected permit blocks online/dispatch readiness.
- The applicant's name and identity details are consistent across the submitted records.
- Any document that is unclear, incomplete, mismatched, or expired is rejected with a short actionable reason; ask for a replacement rather than bypassing the review.

The current database approval function requires an approved identity document and a current approved driver licence. Approval also forces the driver offline; availability is a separate step.

## 3. Vehicle review

Before approving a vehicle, check that its record contains:

- Vehicle type matching the service the driver intends to provide.
- Make, model, colour, and registration plate.
- An approved vehicle-registration document.
- An approved, current insurance document.
- If a roadworthiness document has been submitted, it must also be approved and current.
- For vehicles linked to a driver whose operating state is Ekiti, the Ekiti Vehicle Inspection Certificate must also be submitted under `ekiti_vehicle_inspection`, approved, and unexpired. The expiry date is mandatory. A pending, rejected, superseded or expired latest certificate blocks vehicle readiness.

The current database approval function requires make, model, colour, plate number, and the required current documents. A rejected required vehicle document can return an approved vehicle to pending and take its driver offline.

For partner or rented/leased vehicles, record the correct arrangement and supporting owner/provider details in the application workflow. Do not treat a typed name or agreement reference as proof of permission; check the supporting evidence before approval.

## 4. Separate review from going online

A driver is not dispatch-ready just because an account exists or a document was uploaded.

Confirm all of these before enabling availability:
1. Driver verification is approved.
2. Driver licence remains current.
3. At least one vehicle is approved and belongs to that driver.
4. Required vehicle documents remain approved and current.
5. Vehicle details match the booking's requested vehicle category.
6. Driver's operating state and city match an active TIMOVO service city.
7. Driver explicitly chooses to go online and explicitly enables location sharing.

The `driver_set_availability(true)` server RPC independently rechecks the driver's current approved licence, at least one approved vehicle with current required documents, and the active Nigerian service city. The client checklist is guidance only; it is not the authority for online status. Going offline remains possible even if documents have expired. The discovery service only includes eligible drivers with fresh, opted-in location. A location pin is not a booking or dispatch confirmation.

## 5. Administrator security

- Use an authorized administrator account with verified MFA (AAL2) for contact access and verification decisions.
- Do not share identity documents, licence images, phone numbers, plate numbers, or private verification notes in public channels or screenshots.
- Review the original private document through the authorized workflow. Never approve from a chat message or an unverified photo forwarded by another person.
- Record a concise reason for every rejection and tell the applicant exactly what replacement is needed.
- Never change production rows manually to make an applicant appear approved or available.

## 6. Current operational gate

The production readiness check on 13 December 2026 found one registered driver (pending and offline), one registered vehicle (pending), and no submitted driver or vehicle verification-document records. Therefore there is currently no approved, dispatch-ready driver/vehicle pair.

This is a point-in-time internal readiness observation, not a public claim about current demand or future capacity. Re-run a read-only readiness check before any launch decision.

## 7. Before opening passenger bookings

Complete and record:
- At least one genuine driver application fully verified.
- At least one genuine vehicle fully verified and linked to that driver.
- Driver can go online and maintain fresh location sharing on a real phone.
- Passenger can discover the driver, submit a booking, receive a real fare offer, and accept it end-to-end.
- Cancellation, safety contact, support escalation, and incident handling have been rehearsed.
- Legal operator identity, privacy contact, customer support details, and final registration policies are complete and server-enforced.
- Payment and settlement remain disabled until their separate sandbox and operational checks pass.

Passing automated tests is necessary but does not replace these live operational checks.
