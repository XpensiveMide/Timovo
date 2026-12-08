# TIMOVO Booking, Dispatch and Driver-Offer Reliability Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend and database review. No booking, user, schema, configuration or deployment changes.

## Executive summary

TIMOVO currently operates as a request-and-offer marketplace, not an automatic dispatch system. A customer creates a pending booking; eligible local approved drivers can view it and submit a fare; the customer chooses whether to accept an offer. The interface accurately tells the customer that submitting a request does not automatically dispatch a driver.

The database has important safeguards: booking creation is constrained to the signed-in customer, driver offers are checked against driver approval/availability/service area and pending booking status, a unique index prevents the same driver creating multiple offer rows for the same booking, and offer acceptance locks the booking and driver and rejects competing offers.

The largest remaining reliability gap is duplicate customer booking creation: the client has no in-flight submission guard or idempotency key, and the bookings table has no uniqueness mechanism that makes a repeated tap/network retry return the original booking. Pending bookings and offers also have no expiry/timeout fields or automatic expiry process. A request can remain pending until the customer cancels it or an operator handles it.

## Evidence reviewed

- Feature-branch `index.html`: customer booking form submit handler, booking-history offer display/acceptance, driver open-bookings query and fare-offer submission.
- Supabase metadata: bookings and driver_offers columns, indexes, RLS policies, validation triggers, notification trigger and booking-acceptance/cancellation functions.
- No actual customer, driver, booking, fare, notification or payment rows were queried.

## Confirmed safeguards

1. The booking UI says a request is saved as pending and that no driver has been dispatched automatically.
2. Customer insert policy requires the authenticated customer to own the booking, status pending and driver_id NULL.
3. Booking validation overwrites customer_offer to NULL and booking creation sets status pending and driver_id NULL.
4. Driver open-booking list is scoped to the driver's operating state and city, pending status, and excludes the driver's own customer account.
5. Booking SELECT policy exposes pending requests only to approved, available drivers whose operating area matches an active service city; customers and assigned drivers can see their own booking.
6. Offer validation checks the authenticated driver identity, minimum fare of ₦100, approved/available driver, matching operating area, pending unassigned booking and active service city.
7. A unique index exists on `driver_offers(booking_id, driver_id)`. This prevents duplicate offer rows by the same driver for one booking. This corrects any earlier general note suggesting this uniqueness protection was absent.
8. Offer acceptance locks the booking, checks ownership and pending/unassigned state, locks and validates the driver, locks the selected offer, assigns the driver and agreed fare, rejects competing offers for that booking and marks the driver unavailable.
9. The passenger can explicitly accept an offer; the interface disables the accept button while the request is in flight.
10. A database trigger creates an in-app notification row when a new driver offer is inserted.
11. Customer and driver cancellation functions lock the booking and allow cancellation only in their defined pre-trip states; cancellation reasons are validated.

## Gaps and risks

### 1. Duplicate customer bookings on repeat taps or network retries — P0
The customer submit handler has no in-flight guard and does not disable the submit button. Each successful submit performs a new `bookings` INSERT. There is no client-generated idempotency token or database uniqueness key for an individual submission. A double tap, slow response followed by retry, or uncertain mobile network outcome can create multiple pending bookings for one intended journey.

**Recommendation:** generate a stable idempotency key before the first request, persist it through retries, enforce uniqueness per customer in the database, and return the existing booking when the same key is submitted again. Disable the form while the request is in flight, but do not rely on the button alone.

### 2. No booking request expiry or automatic close — P0
The bookings schema has no expiry/offer-deadline column. Driver queries select all matching pending bookings without an age cutoff. No scheduled expiry process or timeout RPC was identified. Old requests can remain visible to drivers and pending in customer history indefinitely.

**Recommendation:** introduce a clearly disclosed request window, server-side expiry timestamp and atomic expiry transition. Expiry must not cancel an already accepted trip. Notify the customer truthfully and allow a fresh request without creating duplicates.

### 3. No offer response deadline — P1
Driver offers have no expiry timestamp. A passenger can leave an offer pending indefinitely; the interface continues to show it while the booking remains pending. There is no offer withdrawal/expiry workflow identified.

**Recommendation:** define a customer response window, display its deadline, and atomically expire unaccepted offers. Allow drivers to withdraw an offer only while it remains pending and ensure a withdrawn/expired offer cannot later be accepted.

### 4. Duplicate offer attempts fail safely but have weak recovery UX — P1
The unique booking/driver index blocks a second offer row, but if a driver retries after a network timeout the UI reports the insert error rather than checking whether the original offer succeeded. This is safer than duplicate offers but can leave the driver uncertain.

**Recommendation:** use an idempotent offer submission path that returns the existing offer for the same driver/booking request when the payload is consistent, and clearly reports when the original quote is already recorded.

### 5. Driver can submit offers on multiple bookings before accepting one — P1
Offer validation checks availability at offer time, but an offer does not reserve the driver. A driver may submit pending offers for multiple bookings while marked available. Acceptance marks the driver unavailable, but the review found no database-enforced one-active-trip invariant in the acceptance path. Concurrent acceptances for different bookings must be prevented by a database-level driver lock/invariant, not only by UI availability.

**Recommendation:** implement the previously documented one-active-trip-per-driver database constraint and make acceptance/availability changes share the same locking and invariant. Decide whether pending offers should remain valid after a driver accepts another booking; invalidate or retain them under a clear policy.

### 6. Offer acceptance and customer cancellation race — P1
Both flows lock the booking row, which is a useful serialization point. Tests still need to prove that whichever operation obtains the lock second sees the updated status and fails cleanly, with no stale success message or orphan pending offers.

**Recommendation:** add concurrent integration tests for accept-vs-cancel, two passengers/offer acceptance attempts, and retries after lost responses.

### 7. No dispatch escalation or staffed response commitment — P1
The product does not automatically assign a driver. The UI tells customers a local driver may respond when available, but no guaranteed response time, support acknowledgement, or escalation is implemented. An in-app notification row is not proof that a human operator has seen the request.

**Recommendation:** display an honest “request received / waiting for driver offers” state and elapsed time. Do not promise dispatch or support response until a staffed operational process exists.

### 8. No robust refresh/subscription guarantee for offer arrival — P1
The customer history loads offers when bookings are refreshed. No booking-scoped realtime subscription for new driver offers was identified in the inspected path. The notification row exists, but the customer may need to refresh to see the quote in the booking card.

**Recommendation:** add scoped realtime or modest polling with backoff, plus reconnect re-fetch and clear pending/loading/error states.

### 9. Fare validation policy is minimal — P2
The database enforces a minimum of ₦100 but no upper bound, currency precision policy, quote breakdown, or route-distance context is visible in this flow. A driver sets the fare as intended, but the customer needs enough information to make a fair comparison.

**Recommendation:** establish maximum/precision safeguards, display a clear all-in quote and what it covers, and add abuse monitoring without silently changing driver-entered fares.

### 10. Service-area consistency needs tests — P1
The offer trigger checks the booking's state/city against the driver's operating area and active service city. Booking validation checks a matching state/city directory entry; the separate booking creation trigger also checks active city. Case and whitespace handling differ across parts of the current checks.

**Recommendation:** normalize state/city consistently at write time and test mixed case, whitespace, inactive city, and service-area changes during an open request.

## Recommended implementation order

P0:
1. Customer booking idempotency across double taps, refreshes and network retries.
2. Server-side pending request expiry and clear customer-facing timeout behaviour.
3. Database-enforced one-active-trip-per-driver invariant before dispatch is opened publicly.
4. Concurrency tests for offer acceptance, cancellation and driver availability.

P1:
1. Offer expiry/withdrawal and idempotent retry behaviour.
2. Customer offer refresh/reconnect handling.
3. Honest wait-time and operations escalation status.
4. Consistent city/state normalization and fare input safeguards.

## Acceptance tests

1. Double-tapping submit creates one booking only.
2. Retrying after a network timeout returns the same booking, not a second one.
3. A customer cannot create a booking for another customer.
4. A driver outside the active service city cannot see or offer on the booking.
5. An unapproved or unavailable driver cannot submit an offer.
6. The same driver cannot create duplicate offer rows for one booking; retry returns the original quote.
7. A pending booking expires at its server deadline and no new offers can be submitted.
8. An expired/withdrawn offer cannot be accepted.
9. A customer can accept only an offer on their own pending booking.
10. Two competing offers cannot both assign the same booking.
11. A driver cannot accept two bookings concurrently.
12. Accept-vs-cancel race produces one valid final state and consistent notifications.
13. A passenger sees new offers without relying on a manual refresh.
14. No message claims a driver has been dispatched until assignment actually succeeds.

## Release gate

NO-GO for public dispatch until customer booking idempotency, pending-request expiry, one-active-trip enforcement and concurrency tests pass. The current system is request-and-driver-offer based; it is not automatic dispatch. This report is documentation only; no production resources were modified.
