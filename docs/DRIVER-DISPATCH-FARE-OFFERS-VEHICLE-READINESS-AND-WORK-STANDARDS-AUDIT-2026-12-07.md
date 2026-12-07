# Driver Dispatch, Fare Offers, Vehicle Readiness and Work-Commitment Audit — 2026-12-07

## Scope
Read-only review of the TIMOVO feature-branch driver UI and live Supabase schema, constraints, RLS policies and selected RPC/trigger definitions. No driver accounts were accessed, no offers submitted, no availability changed, and no production data/configuration modified. This is not a real-device test or penetration test.

## Verified driver journey
- Driver registration creates a pending, unavailable driver record.
- Driver selects operating state/city and a vehicle arrangement (own, partner, rented/leased, or no vehicle).
- Driver registers vehicle type, make, model and plate.
- Driver uploads identity, licence, registration and insurance documents for admin review.
- Admin approval requires the four document categories to be approved and at least one vehicle row to exist; approval forces the driver offline.
- Approved drivers may go online if they have an eligible arrangement, a registered vehicle and an active service area.
- Online drivers can view pending bookings in their operating city and submit an NGN fare offer (minimum ₦100).
- The customer accepts one offer; the server locks booking, driver and offer, assigns the driver, records the agreed fare, rejects competing offers on that booking and marks the selected driver unavailable.
- Driver can mark accepted → arrived → in_progress → completed, or cancel before the trip starts.

## Positive protections
1. A driver can only submit an offer as their own authenticated account; the offer trigger checks driver approval, availability, exact operating state/city, booking pending status and active service area.
2. Fare offers have a server-side minimum of ₦100 and the UI uses NGN.
3. Offer acceptance is protected by row locks and rechecks that the booking is pending/unassigned, the customer owns it, the offer is pending, and the driver is approved, available and serving the active city.
4. Acceptance rejects other pending offers for that booking and the selected driver's other pending offers.
5. Driver approval requires approved identity, driver's licence, vehicle registration and insurance document records plus at least one registered vehicle; approval sets the driver offline.
6. Driver location sharing is optional and the UI explains that the page must remain open.
7. Driver UI includes ordinary cancellation reason collection, emergency assistance entry point and trip safety reporting.

## Findings

### P0 — Availability RPC does not prevent going online during an active trip
The live `driver_set_availability(true)` function checks approved driver, eligible vehicle arrangement, existence of any vehicle and active service area. It does not check whether the driver already has an accepted, arrived or in-progress booking. The UI also enables the toggle based on arrangement and vehicle count, without checking active trips before calling the RPC.
**Risk:** a driver can manually switch online while already assigned to a passenger, potentially becoming visible for new booking requests. The earlier audit found that the active-trip list can contain multiple trips; this is a critical dispatch integrity gap.
**Required:** make the database function reject online transition while any active booking is assigned to that driver; enforce the same invariant transactionally in offer creation and offer acceptance; add a database-level one-active-trip-per-driver invariant/constraint or equivalent race-safe locking strategy. Do not rely on a browser check.

### P0 — Vehicle records are not individually approved and not bound to a trip
Drivers can directly insert and update their own vehicle rows. The schema has no vehicle approval status, reviewer, review time, expiry, colour, or vehicle-specific evidence link. Driver approval only checks that at least one vehicle exists. Going online checks only that a vehicle row exists. The offer trigger and offer-acceptance RPC do not bind an exact vehicle to the offer/booking.
**Risk:** a driver can add or change vehicle details after account approval, and there is no database proof that the exact vehicle presented for a trip has been reviewed. A registered vehicle is not the same as an approved vehicle.
**Required:** separate driver identity approval from vehicle approval; version and review every vehicle; require valid registration/insurance/inspection evidence as applicable; bind an approved vehicle ID and immutable identity snapshot to the offer and booking; require passenger consent to any replacement.

### P1 — Driver fare offer submission is not visibly idempotent or duplicate-protected
The browser disables the send button while the insert is pending, but the button is re-enabled after completion and there is no stable idempotency key. The inspected `driver_offers` constraints include primary/foreign keys, fare and status checks, but no unique constraint preventing multiple offers by the same driver for the same booking. The trigger validates eligibility but does not visibly reject an existing offer from that driver for that booking.
**Risk:** retries, multiple tabs or repeated submissions can create multiple pending fare offers from one driver for one booking. The UI maps offers by booking ID, which can obscure duplicates.
**Required:** unique (booking_id, driver_id) or an explicit versioned offer model; use an update/replace RPC with immutable offer history, rate limits and concurrency-safe validation. Reconcile uncertain responses before retry.

### P1 — Driver may offer on every pending booking in their city
The driver dashboard loads all pending bookings matching operating state/city and displays them to the online driver. No server-side cap, radius/zone filter, queue reservation or workload limit was verified.
**Risk:** high-volume areas may expose more open jobs than a driver can realistically assess, while pickup distance and driver capacity are not considered.
**Required:** introduce fair dispatch ordering and practical distance/zone filtering, avoid exposing unnecessary passenger details before acceptance, and define a manageable number of simultaneous offer opportunities.

### P1 — Booking details shown to drivers are sparse
The driver open-job card shows service type, city/state and free-text pickup/destination. It does not show a verified route distance/time, pickup pin, passenger-confirmed address quality, service-specific load details or special handling requirements.
**Required:** display a passenger-confirmed pickup/destination summary and only the service-specific information necessary to price and fulfil the job; for delivery, show validated parcel/load details before the driver quotes.

### P1 — No vehicle colour or mandatory plate validation at dispatch
The vehicle form records type, make, model and plate, but not colour. The database permits nullable make/model/plate fields; the UI inserts trimmed strings but no database rule establishes completeness. Passenger identity UI can display “Not provided”.
**Required:** require colour, make/model and plate (or a legally valid vehicle identifier for the class) before review; validate format and uniqueness appropriately; do not dispatch a vehicle with incomplete or unapproved identity.

### P1 — Driver standards and fitness declarations are not a dispatch gate
The driver onboarding flow inspected does not show a versioned acceptance of driver standards, a current fitness-for-duty declaration, or a server-enforced commitment/eligibility record before going online. A written policy exists in project documentation, but documentation alone does not enforce it.
**Required:** require authenticated, versioned policy acceptance and a per-shift fit-to-drive declaration before online status; enforce server-side; provide fair handling for illness, fatigue, safety refusals and justified cancellations. Do not use arbitrary trip quotas or penalize safe refusals.

### P1 — Driver restrictions and appeals are not part of dispatch eligibility
Earlier account-safety audit found no authoritative account restriction/suspension/appeal model. Current availability/offer eligibility checks driver verification status, arrangement and area, but not a separate misconduct/safety restriction state.
**Required:** add a proportionate server-enforced account safety state to online, offer, acceptance and active-trip operations, with reasons, notice, evidence preservation, human review and meaningful appeal/reinstatement.

### P2 — No offer expiry or expiry display
The offer schema contains created_at and status but no expires_at. Drivers can see pending bookings without a booking expiry or queue reservation. Acceptance rejects stale/non-pending booking/offer states, but there is no automatic expiry deadline visible in this flow.
**Required:** server-set expiry, scheduled expiry/cleanup, and visible deadline. Expiry must be atomic with offer acceptance.

### P2 — Availability toggle has weak recovery UX
The browser disables the toggle during the RPC but does not wrap the full operation in try/finally. If a request throws or the connection drops, the control may remain disabled or the displayed state may be uncertain.
**Required:** try/finally, canonical refresh after uncertain result, clear offline/online connection state and retry only after server reconciliation.

### P2 — Driver completion action lacks a passenger confirmation step
The driver can mark the trip completed from the driver interface. No passenger confirmation or dispute window was verified in the inspected lifecycle. This may be a deliberate policy choice, but it increases the importance of immutable trip evidence and a fair “driver says completed / passenger disputes” workflow.
**Required:** preserve driver completion event, provide passenger confirmation or dispute flow, and prevent completion disputes from silently changing payment/refund records.

### P2 — Work readiness is based on vehicle count, not vehicle eligibility
The UI counts registered vehicle rows. The server online function checks existence of any vehicle row. Neither proves that the vehicle is approved, unexpired, appropriate for the service type, or currently available to the driver.
**Required:** calculate readiness from the exact approved, current, service-compatible vehicle and enforce the same predicate server-side.

## Required tests
- Driver already has accepted/arrived/in-progress booking: direct RPC attempt to go online must fail.
- Two simultaneous offer acceptances for two different bookings by the same driver must not create two active trips.
- Two simultaneous fare-offer submissions for same booking/driver must result in one current offer version.
- A driver cannot offer/accept while unapproved, restricted, offline, in an inactive city or with no approved service-compatible vehicle.
- A vehicle edit/addition after approval invalidates prior approval until reviewed.
- Passenger sees exact approved vehicle identity snapshot; substitution requires consent and is audited.
- Driver can decline unsafe/unworkable requests without punitive automatic suspension.
- Network timeout during availability/offer submission reconciles canonical server state without duplicate actions.
- Offer expiry racing with acceptance yields one deterministic outcome.
- Passenger can dispute premature completion without losing trip evidence or being charged twice.

## Decision
**NO-GO for public driver dispatch.** Driver fare proposals and customer acceptance have meaningful server-side checks, but the availability RPC does not block active-trip drivers from going online, vehicle identity is not individually approved/bound to trips, duplicate offers are not prevented, and policy/fitness/restriction gates are not enforced in dispatch.

## Evidence boundary
This review used the feature branch UI and live schema/RLS/function/constraint definitions. No state-changing test, account access, live booking, payment, driver contact, or production configuration change was performed.
