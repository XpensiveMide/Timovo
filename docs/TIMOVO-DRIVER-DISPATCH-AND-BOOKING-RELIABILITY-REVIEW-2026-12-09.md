# TIMOVO Driver Dispatch and Booking Reliability Review — 2026-12-09

## Scope

Read-only review of current Supabase driver/booking/offer/location policies, constraints, indexes, dispatch RPCs and triggers, plus the driver request and availability UI on `feature/timovo-live-trip-map`.

No booking was created or changed. No driver availability, offers, trip status, location, database object, source code, secret, or deployment was modified. No concurrent or multi-account runtime test was performed.

## Positive controls

1. **Driver eligibility:** offer insertion checks the caller is the driver, approved, currently marked available, in the exact booking state/city, and that the exact Nigerian service-area row is active.
2. **Offer locking:** offer validation locks the booking row and then the driver row before inserting an offer.
3. **One offer row per driver/booking:** a unique index on `(booking_id, driver_id)` prevents duplicate offer rows for the same driver and booking.
4. **Customer acceptance:** `customer_accept_driver_offer` locks the booking, checks it is still pending and belongs to the customer, locks the driver, rechecks approval/availability/area, then locks and validates the offer. It assigns the driver, sets the agreed fare, marks the selected offer accepted, rejects other pending offers on that booking, rejects the selected driver's other pending offers, and sets the driver unavailable.
5. **Trip status:** the driver status RPC checks the authenticated caller is the assigned driver and enforces accepted → arrived → in_progress → completed.
6. **Location ownership:** location writes require the authenticated driver to own the row, be approved, and have the exact booking assigned in an active trip state. The trigger refreshes `updated_at`.
7. **Location audience:** a passenger can read location only for their own assigned active trip; the driver can read their own location. A booking has one current location row.
8. **Trip end cleanup:** a database trigger deletes the live location row when the trip leaves accepted/arrived/in_progress.

## Findings

### P0 — A driver can manually go online again while an active trip is assigned

The acceptance RPC sets `drivers.is_available=false`, which is a good default. However, `driver_set_availability(true)` checks approval, service-area activation, vehicle arrangement and vehicle registration, but does not check whether the driver already has an accepted, arrived, or in-progress booking.

The offer-insert trigger and customer acceptance RPC rely on `is_available=true` and do not independently reject a driver who already has another active assignment.

**Impact:** A driver may toggle online during an active trip, submit offers on another booking, and potentially be assigned a second passenger before completing the first trip. The UI's offline state after assignment is not a sufficient database safety boundary.

**Required:** Enforce a single-active-trip invariant in the database, not only in the UI. Availability RPC must refuse online while an active assignment exists; offer insertion and customer offer acceptance must independently recheck no other active assignment under a consistent driver-row lock. Add a partial unique index or equivalent transaction-safe invariant where the schema permits it. Test two customers accepting different offers concurrently for the same driver.

### P0 — No heartbeat or automatic stale-driver expiry

The `drivers` table has a boolean `is_available`, but no last-seen/heartbeat timestamp, online-session identifier, or availability expiry. The app does not demonstrate a server-side heartbeat that expires availability after lost connectivity or app termination.

**Impact:** A driver who loses internet, closes the app, runs out of battery, or loses GPS may remain marked available in the database. Customers may see a request as dispatchable even though the driver is no longer reachable. The driver may also miss incoming offers.

**Required:** Add a server-authoritative heartbeat/availability lease with a short expiry and last-seen time. Dispatch eligibility must require a fresh heartbeat, not only a boolean. Expire stale online sessions automatically; do not cancel an already accepted trip automatically without a recovery/escalation path. Display stale/offline states honestly to operations and customers.

### P0 — Live location freshness is not enforced for passenger display

The location-write trigger sets `updated_at`, but the reviewed customer SELECT policy does not require a recent timestamp. The front end reads the coordinate and timestamp; the prior review found no reliable maximum-age gate before showing a live point.

**Impact:** If a driver loses GPS/network, the passenger may continue seeing an old coordinate as if it were current.

**Required:** Enforce a freshness window in a server-side view/RPC and show explicit states such as Live, Last updated X minutes ago, Signal lost, and Location unavailable. Never animate a stale coordinate or imply the driver is moving. Stop/clear sharing at trip end, and retain only the minimum audit data needed.

### P1 — Rejected offers cannot be resubmitted by the same driver

A unique index permanently limits one row per `(booking_id, driver_id)`. The driver UI maps an existing offer by booking and displays its status; when an offer exists (including rejected), it does not show a resubmit action.

**Impact:** If a passenger rejects a driver's fare or the driver needs to correct a quote, that driver cannot submit a revised offer for the same booking using the current UI/schema. This may be intentional to prevent spam, but there is no visible retry path.

**Required:** Decide and document the product rule. If revised offers are allowed, keep immutable offer history with versioning and enforce a reasonable retry limit/cooldown rather than deleting the old offer. If not allowed, clearly tell the driver the offer is final and allow the passenger to continue receiving other drivers' quotes.

### P1 — No explicit offer expiry or customer decision timeout

The reviewed `driver_offers` statuses are pending/accepted/rejected. No expiry timestamp or server-side offer timeout was found. The driver can submit a quote, but a quote may remain pending until the passenger acts or the booking is otherwise resolved.

**Impact:** Old offers can appear actionable after a long delay or while the driver is no longer online/reachable. No visible offer expiry is communicated.

**Required:** Add `expires_at` and server-side acceptance validation. Show countdown/expiry clearly. On expiry, mark the offer expired and notify the passenger. Recheck driver availability, heartbeat, and no-active-trip at acceptance time.

### P1 — Driver offline action does not itself explain or resolve an existing trip

Availability is a separate boolean from trip status. The availability RPC can set the driver offline while an active trip exists; this is not necessarily wrong (drivers should be able to stop receiving new requests), but the app needs to distinguish “offline for new requests” from “currently serving an assigned trip.” Ensure an active trip remains visible and location sharing continues only as explicitly authorized until trip completion/cancellation.

### P1 — Browser UI depends on connectivity and foreground execution

The driver app loads pending requests and relies on Supabase Realtime plus manual dashboard refresh. The UI handles channel error/timeout with a manual refresh message, but no robust queued/retry workflow or persistent mobile push delivery was demonstrated. Geolocation uses browser `watchPosition`, which is not a dependable background tracking mechanism when an iPhone browser tab is suspended or the app is closed.

**Impact:** Drivers may not receive requests promptly while the app is backgrounded, and location updates may stop when the browser suspends.

**Required:** Before claiming background dispatch/live tracking, implement and test a supported mobile app/push strategy. Until then, clearly state that the driver must keep the app open and online, and show connection/last-sync status. Never claim an offer was delivered or accepted until the server confirms it.

### P1 — No automated dispatch recovery/escalation was found

The current flow lets drivers see pending jobs in their configured area and submit fares; the customer chooses a fare. No automated dispatch timeout, fallback to adjacent zones, or operations escalation was demonstrated.

**Required:** Keep driver-set pricing, but add transparent request lifecycle states: searching, quotes received, no nearby drivers, request expired, customer cancelled, and support escalation. Do not silently broaden the service area or invent an ETA. Any future radius expansion must be explicitly configured and only use active service areas.

### P2 — Concurrency and race tests are still missing

Row locks and unique indexes are useful, but static code inspection does not prove all race conditions are safe under production concurrency.

**Required tests:** simultaneous offer insertions, two customer acceptance attempts for one booking, one driver offered two different bookings, customer cancellation racing with offer acceptance, driver going offline racing with offer submission, stale driver heartbeat during acceptance, and location update racing with trip completion.

## Required pre-launch tests

- Same driver cannot be assigned two active trips, even if they manually toggle online.
- Two customers cannot concurrently assign the same driver to different active bookings.
- A driver who loses heartbeat expires from new dispatch eligibility.
- An accepted trip is not silently cancelled merely because the driver loses connectivity.
- Stale GPS is clearly labelled and is never shown as live.
- Passenger cannot read location for another customer's booking or after trip completion.
- Driver cannot publish location for another driver's booking or an inactive trip.
- A stale/expired offer cannot be accepted.
- Rejected-offer retry behaviour matches an explicit product rule.
- A driver who cancels or completes a trip remains offline until they explicitly choose to go online again.
- Realtime outage produces a visible reconnecting/offline state and a safe manual refresh path.
- All customer-facing messages distinguish quote sent, offer accepted, driver assigned, and driver actually online/reachable.

## Priority order

1. **P0:** Enforce one active trip per driver across availability, offer insertion, and acceptance.
2. **P0:** Add server-side heartbeat/availability lease and stale-driver expiry.
3. **P0:** Enforce location freshness and honest stale/offline UI.
4. **P1:** Define offer expiry and rejected-offer retry policy.
5. **P1:** Add mobile foreground/background delivery strategy or clearly limit current behaviour.
6. **P1:** Add dispatch lifecycle and recovery/escalation.
7. **P1:** Run multi-account concurrency and network-loss tests before any launch.

## Change log

- Report only. No database, user data, driver availability, booking, offer, location, source code, branch deployment, or production setting changed.
