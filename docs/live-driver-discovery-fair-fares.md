# TIMOVO live-driver discovery and fair-fare implementation

## Current-state audit
- Driver offers are already driver-priced and visible to the booking customer.
- Existing `driver_locations` are tied to a booking and are intentionally readable only by the assigned passenger and driver during an active trip.
- Existing trip chat is private to active-trip participants.
- Existing driver availability is `drivers.is_available`; driver and vehicle approval are separate gates.
- Passenger booking screen now has a nearby-driver map/list interface and a location-search action on the feature branch.
- Driver dashboard starts a location watch while online, throttles database presence writes to one attempt about every 20 seconds, and removes presence when going offline or signing out.
- The database overwrites each presence timestamp with server time, so a client cannot keep an old location appearing fresh by submitting a future timestamp.
- Direct EXECUTE permission on the trigger function is revoked from `PUBLIC`, `anon`, and `authenticated`; it runs only as the table trigger.
- The passenger screen refreshes nearby results every 30 seconds and uses approximate driver pins. It falls back to the driver list if map tiles fail.
- Current database contains one pending driver, one pending vehicle, one cancelled booking, no offers, and no live location rows. End-to-end dispatch cannot yet be verified with real approved drivers.

## Nationwide service-coverage audit
A read-only production query found 31 active Nigerian service cities across 24 states plus the FCT. The following 12 states currently have no active city in `service_cities`: Borno, Gombe, Jigawa, Katsina, Kebbi, Nasarawa, Niger, Plateau, Sokoto, Taraba, Yobe and Zamfara.

The nearby-driver RPC deliberately filters to active service cities. Do not activate every state simply to make the map look nationwide: add/activate each area only when driver onboarding, vehicle verification, safety operations and dispatch support are ready there. This preserves honest availability and avoids promising rides where TIMOVO cannot currently fulfil them.

## Feature design
1. Driver taps Go Online and grants location permission. The feature-branch UI upserts one presence row every 20 seconds while the driver remains approved and available.
2. Going Offline, signing out, or stopping location permission deletes the driver's presence row. The discovery query also ignores rows older than 90 seconds.
3. Passenger map calls `customer_find_nearby_drivers` using the passenger's current GPS coordinates and a 5 km radius. The RPC returns at most 30 nearest approved, available drivers with an approved vehicle.
4. Passenger response receives approximate coordinates rounded to 0.001 degrees (roughly neighbourhood-level), never the driver's stable account UUID, exact coordinates, phone number, plate number, or trip location history.
5. Exact live tracking remains in the existing booking-bound `driver_locations` table after a driver is selected.
6. A live count is the count of currently returned nearby driver cards, clearly labelled as approximate/within the displayed radius; it must not imply all drivers in the city.
7. Realtime refreshes should be throttled and the UI should also refresh periodically, because presence changes may be missed when a mobile connection drops.

## Fair-fare principles
- Keep driver-set fares; do not silently replace them with a platform price.
- Passenger booking now has a Check TIMOVO fair fare guide action. The RPC uses completed trips from the last 90 days on the exact same pickup, destination, city, state, service and vehicle type.
- Show the 25th–75th percentile range and median only after at least 10 comparable completed trips. Otherwise show “Not enough completed trips yet” and do not invent a benchmark.
- Explain the basis and freshness of the range. If there is insufficient data, show “Not enough local trip data yet” rather than inventing a benchmark.
- Label offers below / within / above the observed range; do not imply that the lowest offer is automatically safest or best.
- Allow passenger budget preference and a flexible-pickup option, but never penalize drivers or change an agreed fare after acceptance.

## Security and rollout
- Migration creates a separate presence table; it does not weaken the existing booking-bound location policies.
- Customer access is through a SECURITY DEFINER RPC with a fixed search_path and minimal returned fields. The RPC checks the existing database role value `customer` (the app presents this as the passenger workspace). The table itself is not directly readable by passengers.
- This migration is staged on a feature branch only. Do not apply it to production until reviewed and tested.
- Required tests: driver offline/online, stale location expiry, denied location permission, approved vs pending driver, approved vs pending vehicle, customer-only RPC access, customer cannot read another driver's raw presence row, approximate locations only, assigned-trip tracking still works, mobile background/connection interruptions.
- The feature-branch UI has a visual-only Cloudflare preview; the SQL migration has not been applied anywhere. The migration must be reviewed and applied to an isolated staging database before end-to-end testing. The map currently depends on Leaflet and OpenStreetMap tile availability.


## Preview deployment and release gate (12 December 2026)
- Cloudflare Pages project `timovo` now includes `feature/live-driver-discovery-fair-fares` in its custom preview-branch allow-list. The production branch remains `main`; production auto-deploy remains enabled.
- A new commit on this feature branch can be deployed to a Cloudflare preview. The latest preview commit is `2231d42ea7f70aede3397989fc9f06b875e1ec9f`; it blocks all production database reads/writes, RPC calls, storage access and auth/session access.
- Supabase currently exposes only the default `main` branch for this project; no isolated development branch exists. Do not run the migration against production just to obtain a test environment. A separately provisioned staging project or an eligible Supabase plan is required before runtime testing.
- The Cloudflare build/deploy smoke test verifies repository clone, Worker compilation and asset publishing only. It does not parse or execute browser-side JavaScript. Runtime tests require an isolated Supabase staging project and test accounts. In that environment, test on an iPhone-sized viewport and desktop: customer/driver role separation; GPS allow/deny; driver online/offline; stale presence expiry; pending driver/vehicle exclusion; passenger location as search centre; map/list fallback; and scheduled-booking snapshot wording.
- Before any production rollout, verify database role grants/RLS as customer and driver JWTs, verify no exact driver coordinates or identifiers leak to customers, and complete a real two-account test with an approved driver and approved vehicle. Confirm existing booking, offers, trip chat and assigned-trip location tracking still work.
- Release gate: do not merge or deploy this feature until the migration is applied in a testable environment and the end-to-end checks above pass. Do not describe TIMOVO as nationwide operational until driver supply and dispatch support are actually available in each activated service area.
