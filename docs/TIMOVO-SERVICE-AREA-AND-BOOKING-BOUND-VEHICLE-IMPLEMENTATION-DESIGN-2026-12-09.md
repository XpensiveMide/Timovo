# TIMOVO — SERVICE-AREA VALIDATION AND BOOKING-BOUND VEHICLE DESIGN
**Date:** 9 December 2026  
**Status:** Design specification only — not a database migration  
**Repository:** XpensiveMide/Timovo  
**Target branch:** feature/timovo-live-trip-map  
**Production safety:** No live database or production deployment changes authorized or performed.

## 1. Purpose and boundaries

This specification turns two verified findings into a safe implementation plan:
1. booking creation and driver-offer eligibility do not currently use one identical exact active service-area predicate;
2. passenger driver-details lookup returns the driver's latest vehicle, not a vehicle pinned to the booking.

The target is a single consistent service-area decision and an explicit, auditable vehicle identity for every assigned trip.

This document does not authorize applying SQL to the live Supabase project. The current project is on the Free plan and no complete backup/restore has been demonstrated. Build and test in a separately restored, isolated environment first.

## 2. Verified current behavior

### Service-area validation
- One booking BEFORE INSERT trigger checks for an active city name without also matching the state.
- A second booking BEFORE INSERT trigger checks exact state and city but does not require the matching row to be active.
- Driver-offer validation checks exact state + city + Nigeria + active.
- The service-area table currently has 37 Nigerian rows: 25 active and 12 inactive.
- A query found no duplicate city names across the current Nigerian rows, but this does not make the differing validation predicates safe.

### Vehicle identity
- The passenger details function checks booking ownership and active trip status.
- It then retrieves the driver's latest vehicle row by created_at DESC.
- The booking is not pinned to a particular vehicle.
- The inspected database currently has zero driver rows and zero vehicle rows.

## 3. Canonical service-area contract

Create one database-owned predicate or helper used by every server-side path that decides whether a journey may be created or offered on.

### Required input
- country code/name, constrained to Nigeria for the current pilot;
- state;
- city.

### Canonical matching rules
1. Trim leading/trailing whitespace.
2. Normalize case consistently for matching.
3. Match the exact country + state + city combination.
4. Require is_active = true.
5. Reject missing or blank state/city.
6. Never silently fall back to city-only matching.
7. Return a clear unsupported/inactive-area result without disclosing unrelated service-area records.

The same predicate must be used by:
- booking insert validation;
- driver offer creation;
- driver offer acceptance;
- any dispatch candidate selection;
- any future AI booking endpoint;
- USSD/SMS/IVR booking intake;
- admin city activation/deactivation tests.

The frontend may display active cities from service_cities, but frontend filtering is presentation only. The database must independently enforce the same rule.

### Data integrity
Before adding a unique constraint, inspect existing rows for normalized duplicates using the proposed normalization rule. If duplicates exist, resolve them with an explicit admin-approved data migration. Do not delete or merge service-area records automatically.

Preferred future integrity key: normalized country + state + city. Choose either persisted normalized columns with a unique constraint or a deterministic database expression/index, based on actual schema and query plan. Do not add generated columns or indexes to production without backup, lock-impact review and isolated rehearsal.

### Booking validation behavior
- Inactive or nonexistent exact state/city pair: reject booking.
- Active exact pair: allow authenticated booking creation subject to existing customer ownership and other checks.
- State/city mismatch: reject even if the city name exists in another state.
- Case and surrounding whitespace differences: normalize consistently; do not accept ambiguous aliases without an explicit service-area alias table.
- Driver offers and acceptance must use the same exact rule so a booking cannot be created in an area where offers are impossible.

## 4. Booking-bound vehicle identity contract

A driver may own or operate more than one vehicle. A passenger must see the vehicle selected for this booking, not whichever vehicle happens to have the newest timestamp.

### Required future relationship
- Each driver offer identifies the specific vehicle the driver intends to use for that offer.
- Each accepted booking stores the exact vehicle ID selected at acceptance.
- The vehicle must belong to the offering driver.
- The vehicle must be approved, active, roadworthy and eligible for the requested service type before the offer can be accepted.
- A vehicle cannot be silently substituted after passenger confirmation.

Suggested conceptual fields (names subject to schema review):
- driver_offers.vehicle_id — selected vehicle for this offer;
- bookings.vehicle_id — vehicle pinned to the accepted booking;
- bookings.vehicle_confirmed_at — passenger confirmation timestamp;
- bookings.vehicle_confirmed_by — authenticated passenger identity;
- bookings.vehicle_change_version or equivalent — monotonic change marker;
- vehicle-change audit events — old/new vehicle, actor, timestamp and reason.

Do not add these columns blindly. First inspect existing vehicle approval, ownership, availability, colour, photo and inspection fields and reuse appropriate normalized structures.

### Acceptance transaction
Within the existing customer_accept_driver_offer transaction:
1. Lock booking.
2. Lock selected offer.
3. Lock driver and selected vehicle in a documented consistent order.
4. Verify booking still belongs to the authenticated customer and remains pending/unassigned.
5. Verify offer remains pending and belongs to the selected driver and booking.
6. Verify driver remains approved and available for the exact active service area.
7. Verify selected vehicle belongs to the driver, is approved/active and is eligible for the service.
8. Atomically set booking.driver_id, booking.vehicle_id, agreed fare and accepted status.
9. Reject competing offers using existing rules.
10. Mark driver unavailable using existing guarded transition.
11. Emit an outbox event for passenger notification.

If any check fails, the entire acceptance transaction must roll back without partially assigning the driver or vehicle.

### Passenger vehicle preview and confirmation
After assignment, the authenticated passenger sees a verified vehicle card containing, where available and approved:
- vehicle type;
- make and model;
- colour;
- registration/plate number;
- current approved vehicle photo;
- driver identity and verification status.

The passenger must explicitly confirm that the displayed vehicle matches the vehicle arriving. Persist the confirmation against the booking and the current vehicle-change version.

The driver must not mark arrived or start the trip until:
- the booking's vehicle_id is present;
- the vehicle remains approved and linked to the assigned driver;
- the passenger has confirmed the current vehicle version.

If the driver changes vehicles:
- require a new vehicle selection and server-side eligibility check;
- invalidate the previous passenger confirmation;
- record the old/new vehicle and reason;
- send the updated preview;
- require explicit passenger reconfirmation before pickup/trip start.

If the passenger cannot confirm or reports a mismatch, provide a safe cancel/report path. Do not pressure the passenger to accept a mismatch.

### Privacy
- Keep vehicle documents and sensitive verification evidence private.
- Passenger-facing vehicle data should be limited to information needed to identify the assigned vehicle.
- Do not expose internal document URLs, driver identity documents or admin notes.
- Continue checking booking ownership on every passenger-facing RPC.
- Do not allow a booking UUID alone to authorize access.

## 5. Required migration order in an isolated environment

1. Restore a complete database and separately restore Auth identities and Storage object bytes.
2. Record baseline schema, policies, triggers, grants, RPC definitions and test data.
3. Add canonical service-area helper and unit tests without changing existing triggers.
4. Add a new booking/offer validation path behind a controlled test branch.
5. Add vehicle approval/eligibility fields only if existing tables do not already represent them.
6. Add offer vehicle selection and booking vehicle binding.
7. Update acceptance RPC atomically.
8. Update passenger vehicle-details RPC to read only booking.vehicle_id; remove latest-vehicle fallback.
9. Add passenger vehicle confirmation and vehicle-change audit events.
10. Guard arrived/start-trip transitions on current vehicle confirmation.
11. Add outbox events and asynchronous notification delivery.
12. Run the complete regression suite and compare schema/security behavior with baseline.
13. Test rollback from the migration on a disposable restored copy.
14. Only after a successful restore and regression rehearsal, prepare a separate production change proposal for explicit approval.

## 6. Acceptance test matrix

### Service-area tests
- [ ] Exact active state/city pair allows authenticated booking.
- [ ] Inactive state/city pair is rejected.
- [ ] Nonexistent city is rejected.
- [ ] Existing city name paired with the wrong state is rejected.
- [ ] Case and surrounding whitespace are normalized consistently.
- [ ] Booking and offer paths return the same active-area decision.
- [ ] Driver offer is rejected if service area becomes inactive before offer creation.
- [ ] Offer acceptance is rejected if area becomes inactive before acceptance.
- [ ] AI/USSD/SMS intake uses the same canonical predicate.
- [ ] Frontend cannot bypass database area enforcement.

### Vehicle tests
- [ ] Driver with two approved vehicles can select one for an offer.
- [ ] Acceptance pins the selected vehicle, not the latest vehicle.
- [ ] Offer referencing another driver's vehicle is rejected.
- [ ] Unapproved, inactive or service-incompatible vehicle is rejected.
- [ ] A vehicle change invalidates passenger confirmation.
- [ ] Passenger can confirm only their own assigned booking's current vehicle.
- [ ] Another passenger cannot confirm or read the vehicle using a guessed booking ID.
- [ ] Driver cannot mark arrived/start trip before current vehicle confirmation.
- [ ] Vehicle change is audited with actor, timestamp and reason.
- [ ] Passenger sees only the public identification fields, never private verification documents.

### Concurrency and rollback tests
- [ ] Two customers cannot accept competing offers for the same booking.
- [ ] Two simultaneous acceptances cannot assign two drivers/vehicles.
- [ ] Vehicle becomes inactive between offer and acceptance: acceptance rolls back.
- [ ] Service area becomes inactive between offer and acceptance: acceptance rolls back.
- [ ] Failed outbox/notification delivery does not roll back a valid booking transition.
- [ ] Retry of the same provider delivery does not create duplicate notifications.

## 7. Rollback strategy

- Keep the old schema and RPC definitions available in the isolated environment until the new path passes all tests.
- Use additive migration steps first; avoid destructive renames or drops.
- If the migration fails, stop and restore the isolated environment from its baseline snapshot.
- Do not attempt a production rollback by manually reversing partial SQL.
- Any production migration must include a reviewed forward migration, rollback plan, backup evidence, expected lock impact and explicit approval.

## 8. Go/no-go conditions

**No-go for production implementation until all are true:**
- a complete database backup exists and restore has been tested;
- Auth identity export/recovery is accounted for;
- Storage object bytes are separately backed up and restored;
- isolated environment reproduces the relevant schema and security policies;
- all service-area and vehicle tests pass;
- no existing authenticated booking, cancellation, payment, review, messaging or safety-report behavior regresses;
- deployment and rollback steps are documented;
- user explicitly approves the production change.

## 9. Current action log

| Action | Status |
|---|---|
| Read-only database inspection | Complete |
| Canonical service-area design | Documented |
| Booking-bound vehicle design | Documented |
| Acceptance and rollback tests | Documented |
| Live SQL changes | None |
| Auth/Storage changes | None |
| Edge Function changes | None |
| Production deployment | None |

**Decision:** The next implementation work must happen in a restored isolated environment. Until the backup and restore gate is met, keep the live project unchanged.
