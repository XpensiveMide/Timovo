# TIMOVO Live-Location Privacy, Freshness and Integrity Review — 2026-12-10

## Scope
Read-only review of hosted PostgreSQL metadata, RLS policies, trigger definitions and the feature-branch browser implementation. No rows were changed and no SQL or code was applied.

## Verified protections
- `driver_locations` stores one current point per booking (primary key on `booking_id`), driver ID, latitude/longitude, optional accuracy/heading/speed and server timestamp `updated_at`.
- SELECT is limited to the driver who owns the row or the passenger who owns the matching booking while the same driver is assigned and booking status is accepted, arrived or in_progress.
- INSERT is limited by RLS to the authenticated driver's own `driver_id`.
- UPDATE and DELETE are limited by RLS to the authenticated driver's own rows.
- A BEFORE INSERT OR UPDATE trigger independently checks `auth.uid() = new.driver_id`, approved driver status, and that the booking is assigned to that driver in an active trip status. It overwrites `updated_at` with server `now()`.
- A booking status trigger deletes the location row whenever a booking leaves accepted/arrived/in_progress. This covers completion and cancellation.
- The client also attempts cleanup after tracking errors and when it next reloads active trips and finds stale booking IDs.

## Gaps and limitations

### 1. No server-enforced freshness window
- A location row remains readable for as long as its booking remains active, even if the driver's browser has stopped sending updates.
- The frontend displays the age and adds a delayed warning after 30 seconds, but this is presentation logic. It does not make the server stop returning stale coordinates.
- The passenger UI can continue rendering the last saved map point; consumers must treat it as a last-known point, never guaranteed live location.

### 2. No coordinate or telemetry range validation in the write trigger
- The trigger checks identity, approval and active assignment, but does not validate latitude/longitude bounds or plausible numeric ranges for accuracy, heading and speed.
- The client obtains values from browser geolocation, but clients are untrusted. Server-side range checks should reject latitude outside -90..90, longitude outside -180..180, negative accuracy/speed, and heading outside the defined 0..360 convention.
- Range checks cannot prove that GPS coordinates are genuine or prevent all device-level spoofing; they only reject malformed values.

### 3. Availability and browser lifecycle
- The browser watch is foreground/browser-dependent and can stop when the phone suspends the page, the user revokes permission, the network drops or the browser is closed.
- The current product copy tells the driver to keep TIMOVO open, which is appropriately cautious. Passenger wording should say “last location update” and explicitly label stale data.
- There is no server-side heartbeat/lease that expires a driver's sharing state. A server timestamp on the last point is useful evidence, but it is not a tracking guarantee.

### 4. Retention and operational recovery
- One point per booking limits accumulation, and the status trigger deletes it when the trip becomes terminal.
- If cleanup trigger fails, or an abnormal operational path leaves a booking active indefinitely, there is no separate scheduled expiry/retention mechanism evidenced in this review.
- A future retention job should be bounded, observable, idempotent and scoped to old active-trip points; it must not delete a current point for a genuinely active trip without a product-approved policy.

## Recommended design
1. Add server-side coordinate and telemetry range validation to the existing write trigger, preserving the authenticated-owner and active-assignment checks.
2. Add a read-only customer RPC or freshness-aware query that returns a point only when its server timestamp is within a defined threshold; otherwise return `stale` / `last_seen_at` without presenting the old coordinates as live. Agree the threshold with product/operations before implementing.
3. In the passenger UI distinguish: not shared, permission denied, updating, last update recent, stale, stopped, and temporarily unavailable. Display timestamp and age in all cases where a last-known point is shown.
4. Consider a short-lived sharing lease renewed by successful location writes. The lease must be server-owned and tied to driver, booking and active status. It must not imply background tracking.
5. Keep the existing terminal-status cleanup trigger. Add monitored periodic cleanup only after retention rules, operational alerts and failure handling are agreed.
6. Document that location is shared only during assigned active trips, with consent/notice, and is not an emergency response service.

## Tests required before rollout
- Latitude -90 and 90 accepted; values outside rejected.
- Longitude -180 and 180 accepted; values outside rejected.
- Negative accuracy/speed and invalid heading rejected.
- Passenger from another account cannot read location.
- Assigned passenger can read only their own active trip location.
- Driver cannot write for another driver's booking or after assignment ends.
- Driver verification revoked during active trip: policy for continued safety/location access must be explicit; do not accidentally strand a passenger mid-trip.
- Location older than freshness threshold is labelled stale and not shown as current.
- Booking completed/cancelled: row is deleted and no longer visible.
- Browser permission denied, page backgrounded, phone locked, network disconnected and reconnected: status is accurate.
- Multiple active trips share only the selected booking IDs; stopping one does not stop others.
- Repeated cleanup is safe and does not remove current valid points.

## Explicit non-actions
This is a review and design proposal only. No schema, RLS, trigger, function, frontend code, data, secrets, deployment or production configuration was changed. No location points were read or exposed as part of this audit.
