# TIMOVO GPS, Live Location and Passenger Map Integrity Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend and database review. No source, data, settings or deployment changes.

## Executive summary

TIMOVO has a meaningful location privacy foundation: only the assigned passenger can read a driver's location while the booking is active, the write trigger validates the authenticated approved driver and active assigned booking, and a booking-status trigger deletes the stored location after the trip leaves its active states.

The main remaining problem is freshness and accuracy communication. The passenger screen labels a location as possibly delayed after 30 seconds, but still renders the map marker. There is no client-side timer to age the label while the page remains open and no continuous passenger location subscription or polling path was found in the inspected booking screen. The driver shares GPS while the page remains open; the frontend requests high accuracy, accepts cached readings up to five seconds old and writes no more often than every five seconds. No accuracy threshold prevents a low-confidence GPS fix from being presented as a precise marker.

## Evidence reviewed

- Feature-branch `index.html`: `startTripLocationSharing`, `stopTripLocationSharing`, `loadDriverActiveTrips`, passenger `loadBookings`, map iframe construction and status labels.
- Supabase metadata: `driver_locations` columns, RLS policies, write-validation trigger and completed-trip cleanup trigger.
- No individual driver location rows, booking rows, user data or personal coordinates were queried.

## Confirmed safeguards

1. Driver location records include latitude, longitude, horizontal accuracy in metres, heading, speed and server-side `updated_at`.
2. The browser requests `enableHighAccuracy:true`, `maximumAge:5000` and a 20-second geolocation timeout.
3. The frontend throttles writes to at most one every five seconds.
4. Each location write is checked for errors. Failed booking shares are removed from the in-memory share set and a database cleanup is attempted.
5. A geolocation watch error clears the browser watch, clears in-memory shares and attempts to delete that driver's stored location rows.
6. A driver can stop sharing a trip location explicitly.
7. Database write validation checks that the authenticated user is the driver, the driver is approved, and the booking is assigned to that driver in accepted/arrived/in_progress state. The trigger sets `updated_at` using database time.
8. RLS lets the driver read their own location and lets only the assigned customer read it while the booking is active.
9. A booking status trigger deletes the associated location when status leaves accepted/arrived/in_progress.
10. The passenger sees a timestamp and a “Location may be delayed” label when the fetched point is older than 30 seconds.

## Gaps and risks

### 1. A stale map marker remains visible
When the point is older than 30 seconds, the UI changes its text to “Location may be delayed” but still renders the map iframe and marker. A passenger may continue to treat it as the driver's current position. A stale marker should be visibly greyed/labelled “Last known location”, and after a stricter cutoff (recommended 2 minutes) hidden from the live map while retaining the timestamp.

### 2. Staleness is calculated only when bookings are loaded
The age is calculated once during `loadBookings`. There is no visible timer that updates the age every few seconds. If the page stays open and the driver stops sending updates, the label can remain “Recent update” even as the point ages. Add a client freshness timer and server-state refresh on reconnect/resume.

### 3. Passenger live updates are not continuous
The inspected passenger path fetches location rows as part of `loadBookings`. No subscription to `driver_locations` or periodic location refresh was identified in that path. The passenger may need to refresh bookings to see a new point. Add a booking-scoped realtime subscription or modest polling with backoff, and always re-fetch authoritative state after reconnect.

### 4. GPS accuracy is stored but not evaluated
The browser records `accuracy_m`, but the passenger query selects only latitude, longitude and updated_at. No minimum accuracy threshold is applied before displaying the marker. Show the reported accuracy and distinguish precise, approximate and poor/unknown fixes. Do not silently represent a poor fix as an exact vehicle location.

### 5. No outlier/jump detection
No server-side validation was identified for latitude/longitude ranges, implausible speed, sudden jumps, stale client timestamps or poor accuracy. The server timestamp prevents a client from choosing the displayed update time, but it does not prove the GPS fix is physically accurate. Validate coordinate ranges and flag suspicious jumps for review rather than snapping the marker blindly.

### 6. Foreground-only limitation
The UI itself tells drivers to keep TIMOVO open while sharing. A browser geolocation watch is not a dependable background tracking service on mobile Safari or other mobile browsers when the page is suspended, closed or the phone locks. The product must not promise uninterrupted background tracking in the current web app.

### 7. Global watch and share set require lifecycle reconciliation
One browser watch services a set of booking IDs. The code removes a share on write failure and supports explicit stop, but a robust lifecycle must reconcile the set against server-side active bookings after completion, cancellation, reassignment, sign-out and page resume. A stale in-memory booking ID must never continue to receive location writes.

### 8. Location cleanup failure needs a visible privacy state
When the app cannot delete a stored location after stopping, it displays an error. Keep this fail-closed behaviour, but add a server-side cleanup/reconciliation job and an operational alert. The passenger must not be told that sharing has fully stopped until the server confirms the location is no longer accessible.

### 9. No explicit permission-denied guidance
The geolocation error handler stops sharing and reports the browser error, but the UX should distinguish permission denied, position unavailable and timeout. Explain how the driver can enable permission without pressuring them to share outside an active assigned trip.

### 10. External map embeds disclose location to a third-party map service
The passenger map uses an OpenStreetMap iframe with the driver's coordinates in its URL. This is a normal map-rendering approach, but it sends the coordinates to the external map provider. Disclose this clearly and consider a map implementation with a privacy-reviewed tile provider and no unnecessary third-party tracking.

## Recommended live-location behaviour

- **Fresh (0–15 seconds):** show “Live location” with last update time and reported accuracy.
- **Delayed (15–30 seconds):** amber status, show last-known marker distinctly and warn that the driver may have moved.
- **Stale (30–120 seconds):** show “Last known location — not live”; do not animate or imply current position.
- **Expired (>120 seconds):** hide the marker from the live map; show only the time of last update and “Waiting for a new location”.
- **No permission / GPS unavailable:** driver sees a clear explanation; passenger sees “Location unavailable”, never a fabricated marker.
- **Reconnect/resume:** re-fetch booking status and current location, then resume scoped updates only if the same driver remains assigned and the booking is active.
- **Trip terminal/reassigned:** immediately stop sharing, remove realtime subscriptions, and rely on the database trigger to clear the old point.

Thresholds should be validated in real road tests before production; they are proposed UX defaults, not measured performance guarantees.

## Recommended implementation order

P0:
1. Do not present stale points as live; hide or clearly mark last-known coordinates.
2. Add a freshness timer and passenger realtime/polling refresh with backoff.
3. Include `accuracy_m` in the passenger response and apply a transparent accuracy policy.
4. Reconcile driver share IDs and stop location updates on completion, cancellation, reassignment, sign-out and app resume.
5. Add coordinate bounds and suspicious jump/accuracy validation server-side.
6. Verify server-side deletion and access revocation after terminal trip state.

P1:
1. Improve permission-denied, timeout and unavailable-GPS guidance.
2. Disclose third-party map coordinate processing.
3. Add monitored cleanup/reconciliation for failed deletion.
4. Test on real iPhone Safari, Android browsers, poor network, low-power mode, app backgrounding and location permission changes.
5. Only promise background tracking if a native mobile implementation actually supports and passes it.

## Acceptance tests

1. A passenger cannot read location for another passenger's booking.
2. A passenger cannot read location after completion, cancellation or reassignment.
3. A driver cannot write a location for another driver's booking or an inactive trip.
4. A 31-second-old point is not presented as a live position.
5. A point older than the configured expiry cutoff is removed from the live map.
6. Freshness labels update even when the passenger leaves the page open.
7. New driver positions appear without requiring a manual page refresh, while network use remains bounded.
8. Low-accuracy GPS is clearly labelled and does not masquerade as precise.
9. Invalid coordinates and implausible jumps are rejected or flagged server-side.
10. GPS permission denied, timeout and unavailable states are distinct and recoverable.
11. When the app is backgrounded and tracking pauses, the UI clearly indicates that live tracking may be interrupted.
12. When a trip ends, the old location is deleted and realtime access stops.
13. If cleanup fails, the app shows that location sharing may not yet be fully stopped and retries safely.
14. The map's third-party coordinate disclosure is visible in the privacy notice.

## Release gate

NO-GO for public dispatch until stale markers cannot be mistaken for live positions, passenger updates refresh reliably, GPS accuracy is disclosed, and terminal-trip location access is tested. Background tracking must not be promised by the current browser implementation. This report is documentation only; no production resources were modified.
