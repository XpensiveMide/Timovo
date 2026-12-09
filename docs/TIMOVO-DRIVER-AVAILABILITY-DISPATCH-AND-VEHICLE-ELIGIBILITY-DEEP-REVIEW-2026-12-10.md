# TIMOVO Driver Availability, Dispatch and Vehicle Eligibility Deep Review — 2026-12-10

## Scope and safety
This review used read-only inspection of the live Supabase schema, RLS policies, database functions and feature-branch `index.html`. No database rows, policies, functions, secrets, bookings, offers or driver settings were changed. No test booking, payment, or deployment was performed.

## Confirmed controls already present
- Driver applications are inserted as `pending` and `is_available=false`.
- A driver can change online availability through `driver_set_availability(p_available)`; the function requires authentication.
- Going online requires an approved driver, an active configured service city, an accepted vehicle arrangement (`own_vehicle`, `partner_vehicle`, or `rented_leased`), and at least one vehicle row.
- Driver offers are validated server-side: the driver must be the authenticated user, approved, available, assigned to the same state/city as the pending booking, and the service city must be active.
- Accepting an offer locks the booking and driver, rechecks eligibility, accepts one offer, rejects competing pending offers and sets the selected driver offline.
- Driver location writes are restricted to the authenticated approved driver and an active booking assigned to that driver. Location sharing is visible to the assigned customer only during accepted/arrived/in-progress states.
- Location rows are deleted by a booking-status trigger when a trip leaves the active lifecycle.

## Critical gaps / release blockers

### 1. Vehicle registration is not yet vehicle verification
The live `vehicles` table currently has only:
`id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, and `created_at`.

There are no vehicle approval, verification status, inspection expiry, insurance expiry, registration evidence, photo, or roadworthiness fields on this table. The `driver_set_availability` function only checks that at least one vehicle row exists. Therefore “vehicle registered” is not equivalent to “vehicle verified and eligible.” Do not describe this as completed vehicle verification.

### 2. Availability has no server-enforced expiry / heartbeat
The driver record uses a persistent boolean `is_available`. The inspected schema has no `available_since`, `availability_expires_at`, or last-online heartbeat. The availability RPC sets the boolean, while the offer validator checks that boolean. A driver who closes the app or loses connectivity may remain marked online until another action changes the flag. This can create stale dispatch availability.

Recommended design: store an explicit online lease/heartbeat timestamp and expiry, require fresh heartbeats to keep a driver offer-eligible, automatically fail closed after a short configurable interval, and provide an explicit offline action. The timeout must be chosen and tested for Nigerian network conditions; do not guess a final duration.

### 3. Passenger vehicle confirmation is not booking-bound yet
The live booking schema has no `vehicle_id`. Earlier review found the assigned-driver detail path selects the driver's latest vehicle by creation time. That does not guarantee the vehicle shown to the passenger is the vehicle used for that particular trip. A fleet driver may have more than one vehicle, and the vehicle could change after assignment.

Required design: store the selected, verified `vehicle_id` on the booking when assignment is made; validate that it belongs to the assigned driver and is approved/current; show its details and evidence-backed identity to the passenger; require passenger approval before pickup; block pickup or vehicle changes until reapproval.

### 4. City availability is configuration, not operational supply
Offer validation checks that the booking city is active, but city activation alone does not guarantee an eligible online driver, verified vehicle, fresh location, support coverage or incident response. City rollout must have separate readiness gates.

## Next implementation sequence
1. Complete a restorable backup and restore test.
2. Establish an isolated test project/database before changing schema or policies.
3. Design vehicle verification records, evidence storage, review/expiry workflow and an auditable approval state.
4. Design a booking-bound vehicle assignment and passenger approval gate.
5. Design availability leases and heartbeat freshness; make dispatch and offer validation reject expired availability server-side.
6. Add automated tests for stale availability, unverified vehicles, vehicle changes after passenger approval, multiple vehicles, revoked approval, driver offline, city paused, and simultaneous offer acceptance.
7. Only after these pass should a migration and frontend integration be prepared for review.

## Explicit non-actions
No live schema or policy was changed. No driver was marked online/offline. No vehicle was approved or modified. No booking or offer was touched. No migration, function deployment, production deployment, or payment occurred.
