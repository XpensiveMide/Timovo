# TIMOVO hybrid fare negotiation — implementation plan

Status: design and compatibility review only. This document does not change the database or production application.

## Existing workflow confirmed on `main`

The production application already:
- creates passenger bookings with `customer_offer`;
- allows eligible drivers to submit one `driver_offers` row with `offered_fare` and `vehicle_id`;
- displays pending offers to the passenger;
- lets the passenger accept an offer through `customer_accept_driver_offer`;
- refreshes booking and driver views on Realtime changes.

The live schema currently has `driver_offers.status` constrained to `pending`, `accepted`, and `rejected`. Do not add new statuses casually: existing application filters depend on these values.

## Required product behavior

1. Drivers may set a private minimum acceptable fare in driver settings. It must never be exposed to passengers or other drivers.
2. A driver quote must be at or above that minimum. The server must enforce this; browser validation is only convenience.
3. A passenger may send a counteroffer against a pending driver quote.
4. The quoted driver may accept, decline, or counter the passenger's counteroffer.
5. Only one active negotiation may exist for a driver/booking pair. Every proposal is immutable history, attributed to its author and timestamp.
6. The passenger chooses the final driver offer. A driver response never assigns a booking by itself.
7. Acceptance must be atomic: lock the booking and offer, confirm booking is still pending and offer belongs to it, verify driver and vehicle are still eligible, set the agreed fare/driver/vehicle, accept the selected offer, and reject competing pending offers in one transaction.
8. Expired or withdrawn quotes must not appear as available choices. Expiry must be checked by the server when reading/responding, not only by a client timer.
9. All amounts remain NGN for the current Nigerian launch. Never silently alter a previously agreed fare.
10. No payments, transfers, commission deductions, or production dispatch behavior are part of this feature.

## Proposed additive data model (not yet migrated)

- Add `minimum_fare` to the driver profile only after deciding whether the minimum is global or per service/vehicle category. Prefer a per-service/category table if pricing needs to differ.
- Add `driver_offer_negotiations` as an append-only event table:
  - `id` UUID primary key
  - `booking_id` UUID references bookings
  - `offer_id` UUID references driver_offers
  - `actor_id` UUID references auth.users
  - `actor_role` constrained to passenger/driver
  - `proposal_fare` numeric, minimum 100 NGN
  - `event_type` constrained to passenger_counter, driver_counter, driver_accept, driver_decline
  - `created_at` server timestamp
- Add quote expiry to driver offers only after confirming all booking scheduling rules and existing queries. Use server-generated timestamps.

## Security requirements before implementation

- Do not permit clients to update `offered_fare`, `status`, `driver_id`, `booking_id`, `agreed_fare`, or vehicle eligibility fields directly as a shortcut.
- Use narrowly scoped database functions for state transitions. Validate `auth.uid()`, booking ownership, driver ownership, current booking status, and verified vehicle eligibility inside each function.
- Avoid a public SECURITY DEFINER function without explicit identity checks and restricted EXECUTE grants.
- RLS on the event table must allow only the booking passenger and assigned/quoted driver to read negotiation history; clients should not directly insert arbitrary events.
- Keep the existing `customer_accept_driver_offer` path working and make any new acceptance logic share the same atomic validation.
- Never reveal a driver's private minimum fare to passengers.

## Test matrix

- Passenger can counter only a pending offer on their own booking.
- Driver can respond only to their own offer.
- Unrelated authenticated user cannot read negotiation events or alter offers.
- Counteroffer below driver minimum is rejected server-side.
- Two simultaneous acceptances cannot assign two drivers.
- A stale/expired offer cannot be accepted.
- Vehicle revoked after quote cannot be accepted.
- Existing no-counteroffer bookings continue to accept ordinary driver offers.
- Fare is unchanged after assignment; payment is outside this feature.

## Implementation gate

Before writing a migration, inspect the full definitions of the existing acceptance RPC, driver-offer policies, booking policies, and the migration history from the exact release base. Then create the migration using the repository's Supabase CLI workflow, replay the complete schema in a disposable database, run RLS/function tests, and open a draft PR. Do not apply migrations to the live Supabase project or merge/deploy without separate approval.
