# TIMOVO Driver Fare and Booking Acceptance Review

Review date: 2026-12-07

Scope: read-only review of the feature-branch frontend and live production database functions, policies, and constraints. No booking was created, no offer accepted, and no production schema or application code was changed.

## Confirmed intended flow

1. Passenger booking form creates a pending booking with `customer_offer: null`.
2. Passenger does not enter a fare in the inspected frontend.
3. An approved, available driver in the active service city can submit a `driver_offers` row with `offered_fare`.
4. The driver-offer trigger checks the authenticated driver identity, minimum fare, approved/available status, matching operating state/city, pending booking, and active service city.
5. Passenger sees the driver's quoted fare and can accept that specific offer.
6. `customer_accept_driver_offer(p_offer_id)` locks the booking row, checks passenger ownership and pending/unassigned state, locks and rechecks the driver, checks the offer is pending, then sets `bookings.agreed_fare` from `driver_offers.offered_fare`.
7. The acceptance function rejects other pending offers for the same booking and other pending offers by the accepted driver, and marks the driver unavailable.
8. The payment checkout function reads `bookings.agreed_fare`; the client cannot send a different payment amount.

## Security protections confirmed

- Booking SELECT is restricted to the passenger, assigned driver, and eligible local drivers viewing pending requests.
- Booking INSERT policy requires the authenticated user to be the customer and the row to be pending/unassigned.
- Booking UPDATE/DELETE is protected by a trigger requiring the authorized offer-acceptance path for authenticated users.
- Driver-offer SELECT is limited to the offer's driver and the booking's customer.
- Driver-offer INSERT requires the offer's driver ID to equal the authenticated user; the trigger performs further eligibility validation.
- The customer acceptance RPC is executable by authenticated users, not anon.
- The booking row lock and pending-state check serialize competing acceptances: only one offer can win for a booking.
- The accepted fare is copied from the chosen driver's offer, not from the passenger.

## Hardening item found

The current booking insert trigger validates `customer_offer` only when it is non-null and rejects values less than or equal to zero. The current frontend correctly sends `customer_offer: null`, and the accepted fare comes from the driver's offer, so this does not currently let a passenger dictate the accepted fare. However, a modified client can still submit a positive `customer_offer` value into the unused legacy column.

Recommended hardening: enforce `NEW.customer_offer := NULL` (or reject non-null values) inside the server-side `validate_new_booking()` trigger for every new booking. This makes the driver-sets-fare rule a database invariant rather than relying on the current frontend. Before applying, inspect historical usage and test on a recoverable copy; do not rewrite old booking records.

## Additional review points

- `driver_offers` has no unique constraint on (booking_id, driver_id), so the same driver may create multiple pending quotes for one booking if the UI's existing-offer check is bypassed or requests race. Consider a partial unique index for one pending offer per driver per booking, after checking for existing duplicates.
- The acceptance function correctly rechecks driver approval, availability, location, booking state, and offer status at acceptance time.
- The inspected function sets the accepted fare directly from the chosen offer. Payment checkout later uses that server-side value.
- A driver can choose a quote, but there is no inspected customer counter-offer flow; the passenger accepts or declines a driver's quote.

## Release decision

**The core driver-sets-fare acceptance path is present and server-enforced.** Before release, make the legacy passenger `customer_offer` field impossible to populate for new bookings and consider the duplicate pending-offer constraint. Test competing acceptances, repeated offers, unavailable drivers, wrong passenger, stale offer, and fare tampering.

## Change record

Read-only review. Production database, deployed functions, existing bookings, and live site were not modified.
