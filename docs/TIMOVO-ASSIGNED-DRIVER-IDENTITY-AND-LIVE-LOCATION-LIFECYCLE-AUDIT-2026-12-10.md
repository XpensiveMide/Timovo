# TIMOVO Assigned-Driver Identity and Live-Location Lifecycle Audit — 2026-12-10

## Scope and method
Read-only inspection of the hosted PostgreSQL function definitions and the feature-branch `index.html`. No database writes, code edits, user-data changes or deployments were performed for this audit.

## Findings

### 1. When the passenger sees driver and vehicle identity
- The customer booking list invokes `renderAssignedDriverIdentity()` only when a booking has a driver and status is one of `accepted`, `arrived`, or `in_progress`. It does not show the identity panel while the booking is pending.
- The panel calls `customer_get_assigned_driver_details(p_booking_id)`.
- The RPC checks that the caller is signed in, that the booking belongs to that caller, and that the booking is assigned and in an active status.
- The RPC returns driver name, phone, make, model, vehicle type, plate and driver-level verified flag.
- **Critical identity gap:** the RPC selects the driver's newest vehicle row by `created_at DESC LIMIT 1`; the booking has no vehicle binding. The identity panel can therefore show a vehicle different from the one the driver intended when accepting the booking, and a later-added vehicle can change what is shown for an already accepted trip.
- The panel is informational only. There is no passenger approve/decline action or persisted consent state.

### 2. Trip-start enforcement
- `driver_update_trip_status(p_booking_id,p_next_status)` verifies signed-in driver identity, locks the booking, checks that the driver is assigned, and enforces accepted → arrived → in_progress → completed.
- It does not check a booking-bound vehicle, vehicle approval/evidence validity, or passenger consent before changing status to `in_progress`.
- The frontend renders a “Start trip” button for every arrived trip and calls this RPC. Hiding or disabling that button alone would not fix the backend gap; the RPC must enforce the rule.

### 3. Live location lifecycle
- Location sharing is optional and initiated by the driver from an active-trip card. The browser uses `navigator.geolocation.watchPosition`; the UI explicitly tells the driver to keep TIMOVO open.
- A single browser watch can serve multiple selected active trips. Position writes are throttled to at most one batch every five seconds and upserted by booking ID.
- The browser watch requests high accuracy, accepts cached readings up to five seconds old, and has a 20-second timeout.
- On write failure, the client removes failed trips from its in-memory sharing set and attempts to delete their last saved coordinates. On geolocation error, it stops the watch, clears the in-memory set and attempts to delete all that driver's location rows.
- When the driver refreshes active trips, the frontend removes saved location rows for trips no longer in accepted/arrived/in_progress. When no selected trip remains, it clears the watch.
- The passenger booking list reads location rows only for their own assigned active bookings. It labels the timestamp and warns when a point is more than 30 seconds old.
- **Operational limitation:** browser geolocation is not a reliable background-tracking service. Closing/suspending the browser, losing permission, losing signal or device battery restrictions can stop updates. The product must never imply that location is continuously available.
- **UX gap:** the customer sees a map only when a saved location row exists. Otherwise the message says location will appear when the driver chooses to share. There is no explicit freshness/connection state beyond the last-update timestamp and 30-second label.
- **Lifecycle nuance:** the driver UI cleans up stale rows when it next loads active trips; the client also attempts cleanup on watch errors. This is useful defence-in-depth but is not a substitute for server-side expiry/retention cleanup if the app is closed before cleanup runs.

## Recommended next changes (not applied)
1. Bind an exact eligible vehicle to each booking during offer acceptance and return that immutable booking vehicle snapshot to the passenger RPC.
2. Add a customer-only approval/decline RPC and approval audit record for that exact vehicle assignment revision.
3. Add a mandatory backend check in `driver_update_trip_status` before `in_progress`; reject direct RPC calls without current passenger approval.
4. Define explicit legacy handling for existing assigned bookings with no vehicle binding.
5. Improve location UI with clear states: not shared, permission denied, updating, last update stale, temporarily disconnected, sharing stopped.
6. Add server-side location freshness/expiry handling and a privacy retention rule. Keep precise location limited to assigned trip participants and active trip lifecycle.
7. Test browser permission denial, timeout, tab suspension, network loss, stale points, multiple simultaneous trips, logout, cancellation and trip completion.

## Test cases to add
- Passenger identity RPC called by another account: denied.
- Passenger identity RPC for pending/unassigned/completed booking: denied according to current policy.
- Add a newer vehicle after assignment: passenger continues seeing the booking-bound vehicle, not the new latest vehicle.
- Passenger sees exact vehicle before pickup and can approve or decline it.
- Driver direct RPC call to start without passenger approval: rejected.
- Passenger approval for old vehicle revision followed by vehicle replacement: old approval invalidated.
- Driver disables location permission: UI reports sharing stopped and does not claim live tracking.
- Driver closes/suspends browser: passenger sees last-update age and stale warning, not a false live indicator.
- Completed/cancelled trip: location access stops and persisted location is removed according to retention policy.
- Driver sharing two active trips: one watch updates only the selected bookings; stopping one leaves the other share intact.

## Environment and safety status
- Feature branch only: `feature/timovo-live-trip-map`.
- This audit made no code commit and no database mutation.
- No migration was applied, no live booking or driver record was changed, and no deployment occurred.
- Full backup/restore verification and an isolated database remain prerequisites before any schema rollout.
