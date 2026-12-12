# TIMOVO live-driver discovery and fair-fare implementation

## Current-state audit
- Driver offers are already driver-priced and visible to the booking customer.
- Existing `driver_locations` are tied to a booking and are intentionally readable only by the assigned passenger and driver during an active trip.
- Existing trip chat is private to active-trip participants.
- Existing driver availability is `drivers.is_available`; driver and vehicle approval are separate gates.
- Current customer flow does not have a pre-booking nearby-driver map.
- Current database contains one pending driver, one pending vehicle, one cancelled booking, no offers, and no live location rows. End-to-end dispatch cannot yet be verified with real approved drivers.

## Feature design
1. Driver taps Go Online and grants location permission. TIMOVO upserts one presence row every 15–30 seconds while the driver remains approved and available.
2. Going Offline, signing out, or stopping location permission deletes the driver's presence row. The discovery query also ignores rows older than 90 seconds.
3. Passenger map calls `customer_find_nearby_drivers` with pickup coordinates and optional operating state/city. The RPC returns at most 30 nearest approved, available drivers with an approved vehicle.
4. Passenger response receives approximate coordinates rounded to 0.001 degrees (roughly neighbourhood-level), never the driver's exact coordinates, phone number, plate number, or trip location history.
5. Exact live tracking remains in the existing booking-bound `driver_locations` table after a driver is selected.
6. A live count is the count of currently returned nearby driver cards, clearly labelled as approximate/within the displayed radius; it must not imply all drivers in the city.
7. Realtime refreshes should be throttled and the UI should also refresh periodically, because presence changes may be missed when a mobile connection drops.

## Fair-fare principles
- Keep driver-set fares; do not silently replace them with a platform price.
- Show a suggested range only when there are enough completed, comparable trips for that route/service category and time window.
- Explain the basis and freshness of the range. If there is insufficient data, show “Not enough local trip data yet” rather than inventing a benchmark.
- Label offers below / within / above the observed range; do not imply that the lowest offer is automatically safest or best.
- Allow passenger budget preference and a flexible-pickup option, but never penalize drivers or change an agreed fare after acceptance.

## Security and rollout
- Migration creates a separate presence table; it does not weaken the existing booking-bound location policies.
- Passenger access is through a SECURITY DEFINER RPC with a fixed search_path and minimal returned fields. The table itself is not directly readable by passengers.
- This migration is staged on a feature branch only. Do not apply it to production until reviewed and tested.
- Required tests: driver offline/online, stale location expiry, denied location permission, approved vs pending driver, approved vs pending vehicle, cross-city filtering, customer cannot read raw presence table, customer sees approximate locations only, assigned-trip tracking still works, mobile background/connection interruptions.
