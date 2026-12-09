# TIMOVO Vehicle Evidence Linkage and Availability Lease Design — 2026-12-10

## Newly verified existing document capability
The live `driver_verification_documents` table already supports four document types:
- `identity`
- `drivers_license`
- `vehicle_registration`
- `insurance`

It stores a driver ID, document type, private object path, review status, review note, submitted/reviewed timestamps and reviewer. RLS allows drivers to submit and view their own documents, while admins can review and view documents. The table currently has no rows.

This is useful existing infrastructure, but it does not complete vehicle verification: documents are linked to a driver, not a specific vehicle ID. If a driver registers two vehicles, the database cannot reliably prove which registration/insurance document belongs to which vehicle. There are also no per-vehicle approval or expiry fields in the live `vehicles` table.

## Recommended target design (not applied)
### A. Vehicle evidence
- Keep the existing private document bucket and owner-scoped path protections.
- Add a dedicated vehicle-evidence relationship keyed by `vehicle_id`, `driver_id`, evidence type, private object path, review state, reviewer, submitted/reviewed times, expiry date and rejection reason.
- Enforce that the vehicle belongs to the submitting driver.
- Require evidence appropriate to the vehicle class and jurisdiction; final evidence rules need operational/legal review.
- Approval must be specific to the vehicle and must expire or be revoked when evidence expires, the vehicle changes, or a safety/compliance review fails.
- Do not expose private document paths or raw evidence to passengers. Expose only safe verified status and approved vehicle facts.

### B. Booking-bound vehicle identity
- Add a nullable vehicle reference to the booking during a backward-compatible transition.
- At driver assignment, select a currently approved vehicle belonging to that driver and store that exact vehicle ID on the booking.
- Prevent changing the assigned vehicle silently. A replacement vehicle must pass the same eligibility checks and trigger passenger reapproval.
- Snapshot the approved public vehicle details needed for the trip, or serve them through a narrowly scoped secure read path that cannot drift after approval.
- Require explicit passenger approval before the driver can mark arrival/pickup or start the trip. Preserve an audit trail of who approved which vehicle and when.

### C. Availability lease
- Add server-managed `available_since`, `last_heartbeat_at` and `availability_expires_at` fields (or a dedicated availability-session table).
- Only an authenticated approved driver may start/renew their own availability lease.
- A lease can be renewed only while the driver has a verified, non-expired eligible vehicle, active service area, and no conflicting active trip.
- Offer submission and offer acceptance must reject expired leases, not rely only on `is_available=true`.
- Going offline, account suspension, vehicle revocation/expiry, service-area pause and trip acceptance must invalidate the lease.
- Choose the heartbeat interval and expiry window from field testing on Nigerian mobile networks. Do not hard-code an arbitrary duration before that test.

## Required tests
- Driver uploads vehicle A and B documents; approvals must remain attached to the correct vehicle.
- Vehicle A evidence expires while vehicle B remains approved.
- Driver edits plate number or replaces a vehicle; old approval must not carry over.
- Driver closes the app or loses network; lease expires and offers are rejected.
- Driver becomes unavailable while an offer is being submitted; concurrent locking prevents an invalid offer.
- Passenger approves vehicle A, then driver attempts to switch to vehicle B; pickup remains blocked until reapproval.
- A vehicle is revoked while a booking is pending or accepted; the system blocks unsafe assignment/start and invokes a documented reassignment/cancellation path.
- Driver has no vehicle, only an unverified vehicle, expired insurance, or an inactive service area; online activation is denied.
- Private evidence remains unreadable to other drivers, passengers and anonymous users.

## Safety and rollout
This is an architecture proposal only. Do not apply it to the live database until a complete backup is restorable and an isolated test project exists. Keep existing driver documents and vehicle records intact during migration; use additive, backward-compatible steps and test rollback.

## Explicit non-actions
No schema, policies, document records, storage objects, driver availability, booking, offer, payment or deployment was changed.
