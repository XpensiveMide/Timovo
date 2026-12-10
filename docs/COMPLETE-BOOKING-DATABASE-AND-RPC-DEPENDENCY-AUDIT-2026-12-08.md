# TIMOVO Complete Booking Database and RPC Dependency Audit

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Frontend branch inspected:** `feature/timovo-live-trip-map`  
**Database:** Supabase project `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of booking-related schema, columns, foreign keys, indexes, RLS policies, triggers, function definitions/ACLs and frontend call sites.  
**Change status:** No SQL writes, migrations, account actions, booking mutations, function deployments or production configuration changes.

## 1. Executive summary

TIMOVO has a meaningful database-enforced booking workflow, not just frontend button logic. Passenger booking creation is checked by database triggers and an RLS insert policy. Driver offers are checked by a validation trigger and protected by a unique booking/driver index. Offer acceptance, cancellation and trip status transitions are routed through authenticated RPCs that lock the booking row and validate the caller.

However, the current architecture has important limitations and dependencies that must be respected before changes:
- The browser still creates passenger bookings and driver offers through direct table inserts, rather than one fully idempotent RPC per intent.
- The database has no verified booking/offer expiry fields or enforced expiry worker.
- There is no verified database-wide one-active-trip-per-driver constraint.
- The customer offer list and driver job list rely on direct table reads; no complete booking-scoped realtime refresh was verified in the prior frontend audit.
- Several booking RPCs are SECURITY DEFINER and are executable by authenticated users; their internal authorization checks are therefore critical.
- A booking status protection trigger permits protected transitions only when a transaction-local custom setting is enabled by trusted database routines.
- Booking and offer records have foreign-key dependencies. Driver-offer rows cascade when a driver row is deleted, while booking customer/driver references use NO ACTION. Any cleanup or account deletion plan must preserve this dependency graph.

**Conclusion:** the existing protections should be extended, not bypassed. Do not replace direct writes or revoke grants until every client and operational path is migrated and tested.

## 2. Booking data model inspected

### 2.1 `public.bookings`

Observed columns include:
- Identity/ownership: `id` UUID primary key, `customer_id` UUID not null, nullable `driver_id`.
- Request: `service_type`, `pickup`, `destination`, `city`, nullable `state`, nullable `vehicle_type`.
- Fare: nullable `customer_offer`, `agreed_fare`, `currency` default NGN.
- Lifecycle: `status` default pending, `created_at`, `driver_arrived_at`, `trip_started_at`, `trip_completed_at`, `cancelled_at`, `cancelled_by`, `cancellation_reason`.

No `idempotency_key`, `expires_at`, `accepted_at`, `last_status_changed_at` or immutable vehicle snapshot column was present in the inspected column listing. This is a schema observation at audit time, not a recommendation to add all of these columns without a separate design review.

### 2.2 `public.driver_offers`

Observed columns:
- `id` UUID primary key.
- `booking_id`, `driver_id`, `offered_fare`.
- `status` default pending.
- `created_at`.

No offer `expires_at`, `withdrawn_at`, `accepted_at` or request idempotency field was present in the inspected listing.

### 2.3 Related records

The booking journey also touches:
- `profiles` for customer and driver identity.
- `drivers` for approval, online availability and operating city/state.
- Vehicle records for driver/vehicle details.
- `service_cities` for country/state/city activation.
- `notifications` for in-app status and offer notices.
- `driver_locations` for trip location.
- `trip_payment_attempts` for attempted payments.
- Trip chat, safety reports and trip reviews for post-assignment and post-trip support.

This audit did not inspect private customer content or read individual passenger/driver records.

## 3. Foreign keys and deletion behaviour

Observed foreign keys:
- `bookings.customer_id → profiles.id`: ON DELETE NO ACTION.
- `bookings.driver_id → drivers.id`: ON DELETE NO ACTION.
- `driver_offers.booking_id → bookings.id`: ON DELETE CASCADE.
- `driver_offers.driver_id → drivers.id`: ON DELETE CASCADE.

Implications:
- A customer profile cannot simply be deleted while referenced bookings remain.
- A driver row cannot simply be deleted while assigned bookings reference it.
- Deleting a booking would cascade to its driver offers; this is not an acceptable routine cleanup method for historical trips.
- Deleting a driver row would cascade its offer history. This can destroy useful audit context even if no assigned booking blocks deletion.
- Account closure should use a retention/anonymisation policy and preserve legally required booking/financial records, not hard-delete trip history casually.

## 4. Indexes and uniqueness

Observed booking indexes:
- Primary key on booking ID.
- Customer + created_at descending.
- Driver ID.
- City + status + created_at descending.
- Cancelled-by user.

Observed driver-offer indexes:
- Primary key on offer ID.
- Unique `(booking_id, driver_id)`.
- Booking + status + created_at descending.
- Driver + status + created_at descending.

Positive: the unique offer index prevents one driver from creating multiple offer rows for the same booking.

Limitation: this is not a general request idempotency design. It does not return the original offer cleanly after a retry, does not prevent duplicate passenger bookings, and does not define offer expiry. A duplicate insert can still surface as a database error.

No partial unique index enforcing one active booking per driver was found in the inspected index listing.

## 5. RLS policies observed

### 5.1 Bookings

Authenticated SELECT policy allows:
- The customer who owns the booking.
- The assigned driver.
- An approved, available driver in the matching active service area to view a pending booking.

Authenticated INSERT policy requires:
- `customer_id = auth.uid()`.
- `status = 'pending'`.
- `driver_id IS NULL`.

This complements the `validate_new_booking()` trigger. It is important that future client/RPC changes preserve the participant and local eligible-driver boundaries.

### 5.2 Driver offers

Authenticated SELECT policy allows:
- The driver who submitted the offer.
- The customer who owns the related booking.

Authenticated INSERT policy requires `driver_id = auth.uid()`. The `validate_driver_offer()` trigger adds the critical checks for driver approval, availability, operating area, booking status and minimum fare.

The policy does not itself enforce every business rule; the trigger is a necessary dependency.

## 6. Trigger dependency map

### 6.1 Bookings table

Observed triggers:
- `validate_booking_location_before_insert` → `validate_booking_location()`
- `validate_new_booking_trigger` → `validate_new_booking()`
- `protect_booking_records_trigger` → `protect_booking_records()`
- `trg_notify_booking_status_change` → `notify_booking_status_change()`
- `trg_clear_completed_trip_location` → `clear_completed_trip_location()`

Functional roles:
- Validate location tuple and clear passenger-entered fare.
- Enforce authenticated ownership, active city, pending status and unassigned driver on new booking.
- Protect booking UPDATE/DELETE paths.
- Insert customer/driver in-app notifications when status changes.
- Clear trip location data after terminal status changes, according to the trigger function.

### 6.2 Driver offers table

Observed triggers:
- `validate_driver_offer_trigger` → `validate_driver_offer()`
- `trg_notify_new_driver_offer` → `notify_new_driver_offer()`

Functional roles:
- Verify the signed-in user is the driver submitting the offer.
- Require offered fare at least ₦100.
- Lock the booking and driver, verify driver approval/availability/operating area, and ensure booking remains pending and is not the driver's own.
- Create an in-app notification for the passenger after an offer insert.

### 6.3 Driver table

Observed protection triggers:
- `protect_driver_sensitive_fields` → `protect_driver_sensitive_fields()`
- `protect_driver_status_trigger` → `protect_driver_status()`

Driver availability and status are not supposed to be changed freely by a browser update. Existing RPC paths and triggers are part of the protection boundary.

## 7. Booking RPC inventory

The following public functions were found by name and signature in the current schema. SECURITY DEFINER indicates that a function executes with its owner's privileges; it does not by itself prove a vulnerability. It does mean caller identity checks, fixed search_path and narrow grants matter.

| Function | Caller / purpose | Key observed behaviour |
|---|---|---|
| `customer_accept_driver_offer(p_offer_id)` | Passenger accepts one offer | Locks booking, driver and offer; validates passenger ownership, pending booking, driver approval/availability/area, pending offer; assigns driver and agreed fare; rejects competing offers; marks driver unavailable |
| `customer_cancel_pending_booking(p_booking_id,p_reason)` | Passenger cancels unassigned request | Locks booking; checks ownership and pending/unassigned state; records cancellation and rejects pending offers |
| `customer_cancel_assigned_booking(p_booking_id,p_reason)` | Passenger cancels assigned trip before start | Locks booking; checks ownership and accepted/arrived state; records cancellation and rejects pending offers |
| `driver_cancel_assigned_booking(p_booking_id,p_reason)` | Assigned driver cancels before trip starts | Locks booking; checks assigned driver and accepted/arrived state; records cancellation |
| `driver_update_trip_status(p_booking_id,p_next_status)` | Assigned driver advances trip | Locks booking; allows accepted → arrived → in_progress → completed in sequence; writes timestamps |
| `customer_get_assigned_driver_details(p_booking_id)` | Passenger views assigned driver/vehicle | Returns assigned driver details; earlier audit found vehicle data may come from latest vehicle record rather than immutable booking snapshot |
| `driver_set_availability(p_available)` | Driver goes online/offline | Controlled availability transition; must remain aligned with active-trip invariant |
| `driver_set_service_area(p_state,p_city)` | Driver changes operating city | Controlled service area update |
| `submit_trip_review(p_booking_id,p_rating,p_comment)` | Trip participant submits rating | Booking-scoped review workflow |
| `submit_trip_safety_report(p_booking_id,p_category,p_description)` | Trip participant submits safety report | Booking-scoped report creation |
| `get_trip_counterpart_profile(p_booking_id)` | Participant views other trip participant | Booking-participant scoped profile |
| `get_trip_counterpart_reputation(p_booking_id)` | Participant views reputation summary | Booking-scoped reputation lookup |

The audit also identified trigger functions and admin/driver functions in the public schema. They are not all booking transition entry points; they should be included in the broader security inventory before grants or policies are changed.

## 8. Critical RPC behaviour observed

### 8.1 Offer acceptance transaction

`customer_accept_driver_offer`:
1. Requires an authenticated user.
2. Looks up the offer's booking and driver.
3. Locks the booking row.
4. Verifies the booking belongs to the caller, remains pending and has no assigned driver.
5. Locks the driver row and checks approval, availability, exact operating state/city and active service area.
6. Locks and verifies the selected pending offer.
7. Sets transaction-local `timovo.accept_offer` and `timovo.driver_availability` flags.
8. Assigns driver and agreed fare to booking.
9. Marks selected offer accepted and other pending offers for that booking rejected.
10. Rejects other pending offers from that driver.
11. Sets driver unavailable.

Positive: booking-first then driver locking is explicitly documented in the offer validation function and acceptance routine, reducing deadlock risk for these paths.

Remaining questions:
- No verified global one-active-trip constraint protects against another active assignment through a different path or legacy inconsistent state.
- No booking/offer expiry checks exist in this routine at audit time.
- Need concurrent transaction tests across acceptance, cancellation, driver availability and any admin/manual update path.
- The function does not snapshot the exact approved vehicle onto the booking.

### 8.2 Cancellation routines

Passenger pending cancellation requires the caller to own a pending unassigned booking. Passenger/driver assigned cancellation requires accepted or arrived status and a 5–300 character reason. The routines lock the booking, record cancellation metadata and reject pending offers.

Important: the routines set a transaction-local `timovo.accept_offer` flag before changing protected booking rows. The protection trigger permits the protected update when this flag is set. Preserve the guard and do not expose a generic client-controlled update path.

### 8.3 Driver trip status

The driver status RPC accepts only `arrived`, `in_progress` or `completed`, locks the booking, verifies the caller is the assigned driver, and enforces:
- accepted → arrived
- arrived → in_progress
- in_progress → completed

It writes the corresponding timestamps. This is a useful transition boundary. Future states such as emergency termination, no-show, disputed completion or administrative correction need their own explicit transition design and audit trail; do not add them by allowing arbitrary status updates.

## 9. Function security and grants

The inspected ACL listing showed authenticated EXECUTE and service_role EXECUTE for the principal passenger/driver RPCs:
- accept offer
- cancel pending/assigned booking
- driver cancel
- driver status update
- assigned driver details

The `validate_driver_offer()` trigger function ACL did not show authenticated EXECUTE; it is invoked by its trigger.

The key review requirements:
- Keep SECURITY DEFINER functions on a fixed, safe search_path; inspected core RPC definitions use an empty search_path and schema-qualified object references.
- Every SECURITY DEFINER RPC must independently verify `auth.uid()`, ownership/participant status and allowed transition.
- Keep EXECUTE grants narrow. Do not revoke functions as a blanket hardening action without mapping all frontend and operational call sites.
- Do not create a new SECURITY DEFINER routine with dynamic SQL or unqualified table names.
- Review default privileges and function grants for future routines separately.
- Test calls as anon, authenticated customer, authenticated driver, unrelated authenticated user and service role in an isolated environment.

## 10. Frontend call-site dependency map

The inspected feature-branch `index.html` currently uses:

### Passenger
- Direct `bookings.insert(...)` to create a pending request.
- Direct SELECT of own bookings.
- Direct SELECT of driver offers for those booking IDs.
- Direct SELECT of payment attempts for those bookings.
- RPC `customer_accept_driver_offer`.
- RPC `customer_cancel_pending_booking`.
- RPC `customer_cancel_assigned_booking`.
- RPC `customer_get_assigned_driver_details`.
- RPCs for trip counterpart profile, rating and safety reports.

### Driver
- Direct SELECT of pending bookings in the driver's operating city.
- Direct SELECT of the driver's existing offers.
- Direct `driver_offers.insert(...)` to submit a fare.
- RPC `driver_set_availability`.
- RPC `driver_set_service_area`.
- RPC `driver_cancel_assigned_booking`.
- RPC `driver_update_trip_status`.
- Direct SELECT of assigned active/completed bookings.

This means the UI depends on both direct RLS-protected table access and RPC transition functions. Migrating only the passenger insert without preserving driver reads, notifications, offer acceptance and admin paths could break the live product.

## 11. Dependency graph

```text
Passenger auth/profile
      |
      v
bookings INSERT (RLS)
      |
      +--> validate_booking_location trigger
      |
      +--> validate_new_booking trigger
      |
      v
pending booking
      |
      +<-- driver SELECT via bookings RLS + active city + approved/available driver
      |
      v
driver_offers INSERT (RLS)
      |
      +--> validate_driver_offer trigger (booking lock -> driver lock)
      |
      +--> notify_new_driver_offer trigger -> notifications
      |
      v
passenger reads offers via booking ownership RLS
      |
      v
customer_accept_driver_offer RPC
      |
      +--> lock booking -> lock driver -> lock offer
      +--> assign driver + agreed fare
      +--> accept chosen offer / reject competitors
      +--> mark driver unavailable
      +--> booking status trigger -> notifications
      |
      v
accepted -> arrived -> in_progress -> completed
      |          |          |             |
      +----------+----------+-------------+--> status notifications
      |
      +--> passenger/driver cancellation RPCs before trip start
      |
      +--> completion location cleanup trigger
      |
      +--> trip chat / safety reports / reviews / payment attempt workflows
```

## 12. Risk register and required safeguards

| Risk | Evidence | Required safeguard |
|---|---|---|
| Duplicate passenger bookings | Direct browser insert; no booking idempotency key in inspected schema | Transactional idempotency RPC and safe client retry |
| Duplicate driver offer retry | Unique booking/driver index returns conflict; no idempotent response path | Return existing offer for same intent |
| Stale pending requests | No booking expiry column/process found | Server deadline and reliable expiry processing |
| Stale offers | No offer expiry column/process found | Server deadline; reject accept after expiry |
| Two active trips for one driver | No partial unique active-trip index found | Define statuses, clean legacy conflicts and add DB invariant |
| City UI/server mismatch | Inactive city shown as requestable by UI but rejected by trigger | Exact tuple validation and truthful UI |
| RPC bypass/overgrant | SECURITY DEFINER functions executable by authenticated role | Function-by-function authorization/grant review |
| Notification overclaim | Trigger inserts in-app rows only | Distinguish saved notification from human acknowledgement |
| Vehicle mismatch | Assigned-driver RPC not booking-bound to vehicle snapshot | Immutable booking vehicle assignment snapshot |
| Historical record loss | Driver-offer FK cascade on driver delete | Retention/anonymisation process; avoid casual hard deletes |
| Payment/booking mismatch | Separate payment audit NO-GO | Keep payment out of booking reliability release until reconciled |

## 13. Safe implementation order

1. Recover original SQL for applied migrations and map all schema history. The repository audit did not recover the 39 applied migration bodies.
2. Prove a full database and Storage backup, checksums and isolated restore. The current checkpoint does not show this proof.
3. Inventory all frontend, admin and Edge Function call sites that write or transition bookings/offers.
4. Define a formal state-transition table and active-driver statuses, including legacy records.
5. Correct service-area country/state/city validation and inactive-area UX.
6. Design booking idempotency with additive schema and a transactional RPC.
7. Design offer idempotency and expiry.
8. Design booking expiry and a monitored scheduler/worker.
9. Enforce one-active-trip per driver only after legacy conflicts and concurrency paths are understood.
10. Add passenger realtime/polling/reconnect handling.
11. Add booking-bound driver/vehicle snapshot.
12. Run synthetic concurrency, ownership, RLS, grant, expiry and reconnect tests.
13. Obtain explicit approval and a rollback/forward-repair plan before any production migration.

## 14. Release gates

**NO-GO for public dispatch** until:
- Booking idempotency and safe retry tests pass.
- Booking and offer expiry are enforced server-side.
- One-active-trip-per-driver is enforced and concurrency tested.
- All transition paths are race-safe.
- RLS and RPC tests prove ownership and least privilege.
- Passenger sees correct driver and booking-bound vehicle.
- Status updates and notifications are truthful and recoverable.
- Backup and isolated restore are proven.

**NO-GO for live payments** remains in force until the separate payment audit blockers are resolved, including idempotent checkout, webhook event durability, payment-to-booking atomicity, immutable ledger and refund reconciliation.

## 15. Scope limits

This review inspected schema metadata, definitions of selected functions, trigger wiring, RLS policy expressions, indexes, foreign keys, selected ACLs and frontend call sites. It did not execute a booking, create an offer, test concurrent transactions, inspect private customer content, test RLS with multiple real accounts, deploy code or run a production migration.

Database state can change after the audit. Re-run the read-only checks before implementation. The findings are not a substitute for a complete penetration test, legal review or backup restore exercise.

## 16. Final recommendation

TIMOVO already has valuable foundations: authenticated ownership checks, RLS participant boundaries, driver eligibility validation, booking row locks, offer uniqueness, explicit trip transitions and notification triggers. The right strategy is to preserve these controls and close the missing reliability guarantees around them.

**Do not replace the booking engine. Strengthen its contracts, make retries safe, enforce deadlines, prove one active trip per driver and test every transition before rollout.**