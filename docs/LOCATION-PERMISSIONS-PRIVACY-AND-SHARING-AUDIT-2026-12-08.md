# TIMOVO location permissions, privacy and sharing audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Inspected:** feature-branch `index.html`, live Supabase table policies, grants, triggers and function definitions.  
**Method:** Static source and read-only database inspection. No location was requested from a device, no user data was changed, and no production code or database changes were made.

## Executive summary

**Current assessment: partial protections exist; additional privacy controls are required before public dispatch.**

The customer app does not request browser geolocation in the inspected frontend. Driver location sharing is an explicit, optional action initiated from an active trip card. Database policies restrict passenger access to the location of their own assigned driver during accepted, arrived or in-progress trips. A database trigger validates driver identity, approval and active assignment before location writes.

However, the map embeds OpenStreetMap with the driver's exact coordinates in the URL, meaning the browser sends those coordinates to a third-party map service. The app also depends on client-side watch cleanup and some UI refresh paths. Location permissions, retention, stale-location hiding, and failure handling need clearer end-to-end guarantees. Static inspection does not prove the browser's actual permission prompt or operating-system behaviour.

## 1. What is already protected

### Collection and consent
- The inspected frontend uses `navigator.geolocation.watchPosition` only in the driver live-location sharing function.
- The driver must press a per-trip control to start sharing. The page describes sharing as optional and asks the driver to keep the page open.
- The customer booking form does not request browser geolocation in the inspected source.
- Browser watch options request high accuracy, accept cached positions up to five seconds old and use a 20-second timeout.
- Location writes are throttled to at most one write every five seconds.

### Database authorization
- RLS is enabled on `public.driver_locations`.
- Authenticated SELECT policy permits a driver to read their own rows, and permits a customer to read a row only when the matching booking is assigned to that driver, belongs to that customer and is in accepted, arrived or in-progress status.
- INSERT policy is limited to the authenticated driver's own `driver_id`.
- UPDATE policy is limited to the driver's own row.
- DELETE policy is limited to the driver's own row.
- A database trigger checks `auth.uid() = new.driver_id`, requires an approved driver, and requires the matching booking to be assigned to that driver and in an active status. It sets `updated_at` using database time.
- The trigger prevents a driver from publishing a location for another driver's booking or a non-active trip.

### End-of-trip cleanup
- An AFTER UPDATE trigger on bookings deletes the corresponding `driver_locations` row whenever the new booking status is outside accepted, arrived or in-progress.
- The driver dashboard also looks for the driver's location rows whose bookings are no longer active and attempts to delete them.
- The passenger history renderer only fetches locations for bookings that are currently active and assigned.

### Current live data snapshot
- Location rows: **0**
- Active bookings: **0**
- Location rows linked to non-active bookings: **0**

This is only a point-in-time count; it does not prove all future lifecycle paths are safe.

## 2. Privacy and reliability gaps

### P1 — Third-party map disclosure
The passenger map is an embedded OpenStreetMap page. Its URL contains a bounding box and exact latitude/longitude marker. The browser therefore sends the driver's coordinates to the map provider when loading the map. The current UI does not show a clear just-in-time notice explaining this external disclosure.

**Recommendation:** Before showing the map, disclose that the live position is sent to the external map provider. Prefer a map implementation that avoids sending precise coordinates to a third party where feasible. If an external map remains, document provider, purpose and privacy implications in the policy and in the live-sharing UI.

### P1 — Stop-sharing is partly client-dependent
The explicit stop action deletes the driver's row and clears the browser watch when no trip remains selected. The UI also clears in-memory selected trips when it refreshes active trips. However, browser closure, suspension, network loss, tab discard or a failed delete can leave a last-known row until database lifecycle cleanup or a later retry runs.

**Recommendation:** Add server-side expiry/heartbeat semantics and a scheduled cleanup mechanism; hide expired positions on the passenger side even if a stale row remains. Do not treat a stopped browser watch as proof that the stored point was deleted.

### P1 — Stale location display
The passenger renderer calculates age when it renders the booking. It labels updates older than 30 seconds as potentially delayed, but the inspected code still renders the marker and map. It does not establish a continuously updated stale/expired state.

**Recommendation:** Define server-time freshness states and stop displaying the exact marker after a short, clearly disclosed expiry threshold. Show “location unavailable / last update at…” rather than implying live tracking. Recompute age while the screen remains open.

### P1 — No explicit customer-facing privacy explanation
The driver sees an optional sharing prompt, but the inspected customer UI does not clearly explain when tracking begins, what exact data is collected, who can see it, the external map provider, or when the data is deleted.

**Recommendation:** Show a concise notice to both parties. Explain that sharing is optional, only starts for the assigned active trip, is visible to that passenger, and ends when the trip ends. Do not collect customer location unless a separate feature and consent flow are introduced.

### P1 — Browser permission denial and lifecycle states
The watch error callback clears the watch and attempts to delete the driver's location rows. The inspected code does not show dedicated handling for browser permission state changes, page visibility changes, page restore, or a network reconnect event. Browser backgrounding and operating-system suspension may interrupt updates.

**Recommendation:** Handle permission denied, unavailable and timeout distinctly; handle page hide/restore and account changes; on resume, revalidate the active booking and require a fresh position before claiming sharing is live. Show a visible sharing indicator and last successful update time.

### P1 — Exact-location minimisation
The database stores latitude, longitude, accuracy, heading and speed. The passenger renderer reads latitude/longitude and update time. Heading and speed are not needed for the basic map marker and increase the sensitivity of the stored record.

**Recommendation:** Confirm whether heading and speed are genuinely needed. If not, stop collecting them. If retained, disclose the purpose, access and retention. Enforce accuracy thresholds and reject implausible jumps server-side.

### P1 — Account and session transition
The auth-state code clears the browser geolocation watch and in-memory selected booking IDs when the user signs out. This is useful, but location deletion is not visibly coupled to every session transition. A cleanup failure must not leave the interface suggesting that sharing has ended successfully.

**Recommendation:** On sign-out/account change, stop the watch, attempt deletion, show the true cleanup result, and rely on server expiry as the final safety net. Never transfer an old watch or selected booking list to a different signed-in account.

### P2 — Broad table privilege
The live database grant inspection shows authenticated has table-level DELETE, UPDATE and TRUNCATE privileges on `driver_locations` in addition to the ordinary CRUD grants. RLS policies constrain row-level operations, but TRUNCATE is not governed by row-level policies. This is a destructive privilege issue rather than evidence that another user can read a driver's coordinates.

**Recommendation:** Address this as part of the existing database privilege/default-ACL remediation. Remove broad TRUNCATE and other unnecessary table-level privileges through a reviewed migration only after original migration provenance and backup/restore gates are satisfied. Do not make an ad-hoc production grant change.

## 3. Recommended privacy design

1. Customer location remains off by default and is not requested by the current booking flow.
2. Driver sharing is off by default and requires an explicit per-trip action after assignment.
3. Only the assigned passenger can read the assigned driver's current location during an active trip; no public or unauthenticated access.
4. The UI shows an unmistakable “Sharing live location” state, the passenger recipient, and the last successful server update.
5. Location expires automatically on the server; expired coordinates are not returned to passenger clients.
6. Trip completion, cancellation, reassignment, driver suspension, account sign-out and permission revocation all stop sharing and clear or expire the stored point.
7. The map's third-party disclosure is clearly disclosed before coordinates are sent.
8. Store only the minimum location fields for the shortest justified period; do not retain route histories by default.
9. Apply rate limits, accuracy checks, coordinate-jump checks and audit controls to location writes.
10. Provide a privacy notice and a way to report suspected tracking misuse.

## 4. Required verification tests before pilot

- Unassigned customer cannot read any driver location.
- Customer A cannot read Customer B's driver's location.
- Driver A cannot write a location against Driver B's booking.
- Unapproved driver cannot publish a location.
- Driver cannot publish after trip completion/cancellation.
- Passenger stops seeing coordinates immediately after trip status becomes terminal.
- Browser permission denial, GPS timeout, network loss, app backgrounding, tab closure and sign-out never leave the UI claiming that sharing is live.
- Failed deletion is visible and server expiry removes the stale point.
- Expired location is hidden even if a row remains.
- Third-party map disclosure is visible before loading the external map.
- No exact location is available to anonymous users or unrelated authenticated users.
- Location table grants and default privileges are least-privilege and tested.

## 5. Release decision

**NO-GO for public dispatch remains unchanged.** The database has meaningful access controls and terminal-trip cleanup, but external map disclosure, expiry/staleness, lifecycle handling, data minimisation and broad table privileges need remediation and tests.

No production changes, schema changes, policy changes, location collection or deployments were performed.
