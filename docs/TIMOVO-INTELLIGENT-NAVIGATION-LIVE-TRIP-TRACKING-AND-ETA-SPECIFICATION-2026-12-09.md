# TIMOVO Intelligent Navigation, Live-Trip Tracking and ETA System Specification

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Product, technical and operational specification — proposed, not implemented  
Scope: Passenger and driver maps, routing, geocoding, live location, ETA, traffic, route changes, privacy, connectivity, provider selection and release gates.

## 1. Purpose and core promise

TIMOVO navigation must help drivers reach the correct pickup and destination while giving passengers an honest view of trip progress. It must never turn an old GPS coordinate, an estimated route or a third-party map display into a false promise of live tracking or guaranteed arrival time.

The product principle is **accurate when available, honest when uncertain**.

This specification is not evidence that TIMOVO currently has turn-by-turn navigation, a routing engine, traffic-aware ETA, geocoding, map matching or reliable background location. The current reviewed app uses an OpenStreetMap map embed and browser geolocation; no integrated routing engine, geocoder or traffic-aware ETA service was identified.

## 2. Separate the navigation jobs

TIMOVO should treat these as separate capabilities, not one generic map feature:

1. **Geocoding:** convert a user-entered place/address into a candidate coordinate and readable address.
2. **Reverse geocoding:** turn a selected coordinate into a useful nearby address/landmark.
3. **Routing:** calculate a road route for the actual vehicle/service class.
4. **Navigation guidance:** present route steps and safe manoeuvre guidance to the driver.
5. **ETA estimation:** estimate arrival using route distance, road network, travel mode, time and traffic data where available.
6. **Live trip tracking:** transmit the driver's current trip location to the authorised passenger.
7. **Dispatch location:** use sufficiently fresh driver location and service area to offer suitable bookings.
8. **Operational monitoring:** detect stale GPS, disconnected devices, route deviations and service outages without claiming that every anomaly is dangerous.

A map tile or embedded map alone does not provide these capabilities.

## 3. Driver navigation experience

The driver trip screen should provide:

- Clear pickup and destination cards, with landmark and city/state context.
- A route overview before accepting a trip where routing is available.
- A prominent next manoeuvre and distance when turn-by-turn guidance is supported.
- A route overview and safe reroute option; never require the driver to type while moving.
- A clear “GPS weak”, “location paused”, “recalculating” or “offline” state when appropriate.
- A one-tap action to open a supported external navigation app as a fallback, with destination details passed only after user action.
- Safe pickup and drop-off confirmation.
- A clear distinction between reaching the pickup area and the passenger confirming pickup.
- A route change explanation where the passenger needs to know about a material destination or fare change.

Do not instruct drivers to follow a route that violates road restrictions, vehicle limits or local law. The driver remains responsible for safe driving and must not operate the app while moving.

## 4. Passenger live-trip experience

For an assigned active booking, the passenger view should show:

- Driver and exact booking-bound approved vehicle identity.
- A map marker only while the location is fresh enough to be represented as current.
- “Last updated” time and a clear live / delayed / unavailable state.
- Route overview, pickup and destination labels where supported.
- ETA as an estimate, with a visible uncertainty caveat and last calculation time.
- Trip status from the authoritative booking record, not inferred solely from marker movement.
- A safe contact action and access to support/reporting.
- A clear notice when the driver loses connectivity or location permission.

Do not animate a stale marker, extrapolate a route as though it were a measured location, or show “driver is 2 minutes away” without a fresh location and current route estimate. If location is unavailable, retain authoritative trip status and say that live location is temporarily unavailable.

## 5. Location collection, freshness and privacy

### Explicit, trip-scoped collection
- Collect precise driver location only for a disclosed operational purpose and only during an eligible driver session or assigned trip as designed.
- Explain what is collected, when collection starts/stops, who can see it, whether an external map/routing provider receives coordinates, and applicable retention.
- Do not collect passenger location continuously by default. Ask for permission when the passenger chooses to use a location-dependent action; allow manual pickup entry.
- Do not collect location in the background unless the platform, operating system, legal basis, consent and actual implementation support it and the user has been clearly informed.
- Never use a hidden tracker or infer that a browser tab can reliably report location after suspension.

### Freshness rules
The current location record has an `updated_at` timestamp, but the reviewed passenger read policy did not enforce a maximum age. Define a freshness threshold from measured update intervals and device/network tests before launch.

At minimum:
- Fresh: show the marker as live and display the update time.
- Delayed: label it delayed; do not use it for precise proximity claims.
- Expired: hide or de-emphasise the precise marker and show “location unavailable”.
- Reconnected: accept a new authorised update and clearly restore live status.

The server, not only the client, should enforce expiry for reads used in passenger display and dispatch. A client-side label alone is insufficient.

### Access and retention
- Passenger may read only the location for their own assigned active booking.
- Driver may write only their own location for a booking they are assigned to and are authorised to update.
- A former driver loses access after reassignment.
- Support access, if needed, must be purpose-limited, role-restricted and audited.
- Stop sharing when the booking leaves the eligible active states.
- Define deletion/retention for precise location history; avoid retaining a continuous route trail longer than necessary.
- Do not expose exact coordinates in public URLs, analytics, crash reports or general logs.
- Review the current external OpenStreetMap embed: loading it with precise coordinates sends those coordinates to the map provider. Explain this disclosure or change the integration after provider/privacy review.

## 6. ETA and traffic integrity

An ETA is an estimate, not a promise.

A future ETA service should:
- Use a route appropriate to the vehicle/service class.
- Distinguish straight-line distance from road-route distance.
- Use traffic information only when the provider actually supplies it for the selected region and product.
- Show when traffic data is unavailable, stale or not supported in the city.
- Recalculate after meaningful route changes or significant new location updates, not on every tiny GPS fluctuation.
- Account for route restrictions, tolls and road closures only where provider data is available and verified.
- Avoid fake precision; round estimates to sensible intervals.
- Record route/ETA calculation time and provider/version for support investigation without keeping unnecessary personal location data.
- Never use an AI model to invent distance, traffic, route or arrival time.

If no traffic-aware provider is available in the pilot city, show a basic route estimate with an explicit limitation or omit ETA. Do not label a static duration as “live traffic”.

## 7. Geocoding and pickup accuracy

A location selection flow should:
- Let the user search for a place, choose a map point or enter a landmark manually.
- Display the resolved address/landmark and city/state before confirmation.
- Detect and ask about ambiguous or duplicate place names.
- Validate that pickup and destination are in an actually enabled service area for the requested service.
- Warn when a point appears outside the service area; do not silently snap it to a different location.
- Preserve user-entered instructions separately from the canonical coordinate.
- Avoid requiring an exact home address where a safe public pickup landmark is sufficient.
- Allow correction before a booking is confirmed.

A geocoder result is a candidate, not proof that a road is accessible, a pickup is safe or a service is available.

## 8. Route deviations and safety

A route deviation can be caused by roadworks, traffic, GPS drift, passenger instruction, road closure or a deliberate detour. It is not automatically evidence of misconduct.

Design:
- Detect only material deviations after accounting for GPS uncertainty and route recalculation.
- Give the driver a safe route-recalculation option.
- Show the passenger a neutral “route updated” message when relevant.
- Preserve a minimal, access-controlled event record for support if a dispute occurs.
- Do not automatically penalise a driver or passenger based only on a map deviation.
- Provide an easy report/contact action if a passenger feels unsafe.
- Do not expose sensitive safety heuristics or exact geofence thresholds to other users.
- Require human review for consequential account action.

For an unexpected stop or prolonged loss of location, present neutral status and support options. Do not claim an automatic emergency response exists. The currently reviewed emergency control dials 112; TIMOVO has not demonstrated a staffed emergency dispatch capability.

## 9. Dispatch and service-area integration

Navigation must not imply that a booking can be served simply because a city is listed.

Before dispatch:
- Validate exact normalized city + state + country against an active service-area record.
- Validate the requested service type is operational in that area.
- Require an approved, eligible driver and an approved vehicle for that service.
- Require a fresh online heartbeat and location when proximity-based matching is used.
- Exclude stale or inaccurate coordinates from proximity ranking.
- Do not reveal a driver's precise live location to unrelated customers or before an authorised booking.
- Handle GPS permission denial and manual location selection honestly.

The current service-city directory contains configured areas, but a prior aggregate operational review found no approved-and-available driver with a recorded operating city/state. Therefore a city flag must never be marketed as proof of live supply.

## 10. Map and routing provider strategy

Do not hard-code a provider before a cost, coverage, privacy and reliability comparison.

Assess candidate providers against:
- Nigerian city and rural road coverage.
- Address and landmark quality in local naming conventions.
- Routing support for cars, motorcycles, vans and heavier vehicles as relevant.
- Traffic data availability and quality in each pilot city.
- Road restrictions, one-way streets, tolls and road closures.
- Mobile performance, offline capabilities and low-data operation.
- Pricing, free-tier limits, billing controls and overage protection.
- Data processing location, retention, subprocessors and cross-border transfer terms.
- Service uptime, rate limits, API key restrictions and outage support.
- Terms for caching, displaying and combining map/routing data.

OpenStreetMap data and tiles are not one single hosted service; usage policies and provider terms differ. Do not assume that a free public tile endpoint is suitable for a commercial high-volume product. Respect attribution, rate limits and applicable licences.

Keep provider keys out of public source where the provider requires secret keys. Use server-side routing for privileged operations; restrict browser keys by origin, API and quota where browser access is appropriate. Set spending alerts and hard quotas before any paid integration. Do not connect a paid service until the user has explicitly approved its cost and account setup.

## 11. Connectivity, battery and low-data behaviour

- Use adaptive location update intervals based on trip state, device capability and measured battery/network impact.
- Do not stream GPS at maximum frequency continuously.
- Send only necessary coordinate precision and metadata.
- Batch or retry only where it does not create misleading live states.
- Use idempotent location updates and reject out-of-order timestamps.
- Clearly display when location permission is denied, device GPS is unavailable, or network delivery fails.
- Keep core trip status accessible even if the map provider or realtime channel is unavailable.
- Do not cache precise live locations or private routes in a shared public cache.
- Do not promise background tracking reliability in mobile Safari or other browsers without platform-specific testing.
- Provide a manual refresh and safe contact fallback.
- Test low battery, low data, airplane mode, permission revocation, app suspension, device clock drift and reconnect.

## 12. Technical architecture

Recommended flow:
1. Client obtains device location only after the appropriate permission and user action.
2. Authenticated client sends a location update with booking reference, coordinate, accuracy and timestamp.
3. Server verifies the user is the assigned approved driver, booking is in an eligible state, and location is within reasonable validation bounds.
4. Server stores only the current authorised trip location or a minimal event history required by an approved retention policy.
5. Passenger requests location through a participant-checked server path; the server enforces freshness and returns a stale/unavailable state when expired.
6. Routing/ETA service validates origin, destination, travel mode and service area, then returns provider-backed route and estimate metadata.
7. Realtime sends narrow, booking-scoped updates; the client displays connection state and reconciles with authoritative server state.
8. Booking completion, cancellation or reassignment revokes further location access and clears the current live marker according to policy.

Security controls:
- Validate latitude/longitude bounds, timestamp, accuracy, payload size and update frequency server-side.
- Reject spoofed booking IDs and client-supplied user/driver identity.
- Apply rate limits and abuse monitoring.
- Avoid broad table grants or weakened RLS.
- Use provider secrets only server-side.
- Audit administrative access to precise trip data.
- Treat map search results and route instructions as untrusted external data.
- Do not allow a map provider response to update booking status or payment state.

## 13. Testing and acceptance criteria

Before pilot release, test with controlled accounts and devices:

- Passenger A cannot read Passenger B's trip location.
- An unrelated driver cannot read or publish another driver's trip location.
- A former driver loses access immediately after reassignment.
- A completed/cancelled trip no longer exposes a live marker.
- An expired location is returned as stale/unavailable, not live.
- Out-of-order and excessively frequent location updates are rejected or safely handled.
- GPS drift does not create false route-deviation alarms.
- Manual pickup entry works when permission is denied.
- Ambiguous landmarks require user confirmation.
- A route is not presented as traffic-aware when traffic data is absent.
- Provider outage does not corrupt booking or trip state.
- Realtime disconnect/reconnect is visible and reconciled.
- No precise coordinates leak through public URLs, analytics, logs or unauthorised accounts.
- Battery and data consumption are measured on representative lower-cost Android devices and iPhones.
- iOS Safari background/suspension limitations are documented and tested.
- Existing trip, offer, booking and location behaviour remains intact.

## 14. Phased implementation plan

### Phase 0 — safety foundations
- Complete backup/restore prerequisites before schema changes.
- Correct privacy notice and consent gaps.
- Add server-enforced location freshness and participant-checked read behaviour after isolated tests.
- Define location retention and provider disclosure.
- Test current Realtime connection-state handling.

### Phase 1 — dependable trip map
- Improve current map presentation and live/stale/offline states.
- Show pickup, destination, assigned driver and approved vehicle.
- Keep manual location entry available.
- Avoid traffic or ETA claims until a provider is selected and validated.

### Phase 2 — routing and ETA pilot
- Compare providers for one operational pilot city and vehicle class.
- Implement geocoding, route calculation and ETA behind server-controlled limits.
- Validate route quality with local drivers and real journeys.
- Provide external navigation fallback.

### Phase 3 — multi-city optimisation
- Add per-city provider coverage and quality monitoring.
- Introduce traffic-aware estimates only where supported.
- Measure route quality, ETA error, map load time, battery and data use.
- Add logistics vehicle constraints and service-specific routing where needed.

### Phase 4 — advanced navigation
- Consider offline maps, fleet routing, multi-stop optimisation and predictive demand only after measured need, reliable data and a sustainable cost model.
- Do not use AI as a substitute for a routing engine or verified traffic data.

## 15. Release gates

- [ ] Location freshness enforced by server.
- [ ] Booking participant access and reassignment revocation tested.
- [ ] Privacy notice and just-in-time location disclosure published and reviewed.
- [ ] Location retention and deletion process documented and implemented.
- [ ] Map provider terms, attribution, coverage and cost approved.
- [ ] API quotas and billing protections configured before paid use.
- [ ] Route/ETA claims match the provider's actual capabilities in the pilot city.
- [ ] GPS failure, permission denial, offline and stale states tested.
- [ ] Driver-distraction and accessibility review completed.
- [ ] Emergency wording accurately reflects real operations.
- [ ] City/service operational readiness independently passed.
- [ ] Existing accounts, bookings, offers, messages, verification and trip history preserved.
- [ ] Pilot metrics and rollback plan approved.

## 16. Current-state statement and change boundary

The reviewed TIMOVO app currently uses an OpenStreetMap embed and browser geolocation. The reviewed source did not demonstrate an integrated routing engine, geocoder, traffic-aware ETA service or full turn-by-turn navigation. Live location has useful booking-scoped access controls, but freshness is not enforced by the reviewed passenger read policy. Realtime does not yet expose a complete connected/reconnecting/offline experience. The mobile web app must not promise reliable background tracking or offline maps.

This document is a specification only. No application code, database schema, driver location, booking, provider account, API key, service-area setting, production configuration or deployment was changed.
