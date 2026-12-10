# TIMOVO — Network interruption, reconnection and trip continuity audit

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Live backend inspected:** Supabase project `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only frontend and database-policy inspection.  
**Change status:** No production code, database data, settings or deployments were changed.

## Executive summary

TIMOVO has useful partial resilience: realtime subscription errors are surfaced to the user, a manual refresh path exists, and driver GPS write failures stop affected location sharing rather than pretending it is healthy.

However, the inspected frontend has no explicit browser online/offline event handling, no page visibility/resume recovery handler, no bounded retry/backoff strategy for application reads, and no clear recovery state machine for an interrupted trip session. Realtime subscription errors are reported, but the code does not explicitly schedule a resubscribe/recovery attempt. Mobile browser suspension can pause GPS and realtime work without a reliable user-facing explanation.

**Release assessment: NO-GO for public rides until reconnect and foreground/resume recovery are implemented and tested.** The app must never display stale location or imply that a booking action succeeded when the network result is unknown.

## 1. What exists today

### Realtime subscriptions

The account refresh wrapper removes the prior live channel, clears the driver GPS watch and in-memory shared-trip IDs on sign-out, and subscribes to booking, notification, verification-document, driver-location and driver-offer changes for the signed-in user.

The subscription callback displays a message when status is `CHANNEL_ERROR` or `TIMED_OUT`: live updates are unavailable and the user should refresh bookings manually.

No explicit recovery timer, bounded retry/backoff, online-event resubscribe or visibility-resume resubscribe was found in the inspected frontend. The callback handles those two error statuses, but a complete reconnect lifecycle is not implemented there.

### Manual refresh

A manual booking refresh path is present and is mentioned in the realtime failure message. This is a useful fallback, but it depends on the user noticing the message and tapping refresh. It is not a substitute for automatic safe recovery.

### Driver GPS

Driver location uses browser geolocation `watchPosition`, with high accuracy requested, a 5-second minimum write interval, maximum cached age of 5 seconds and a 20-second location timeout.

When one or more database upserts fail, the code removes those booking IDs from the in-memory sharing set, attempts to delete their stored coordinates, and stops the GPS watch if no trip remains. A geolocation error clears the watch and attempts to delete the driver's saved locations. The UI reports if cleanup itself fails.

When active trips are loaded, the frontend compares saved location rows with active trip IDs and attempts to delete stale rows. This is useful cleanup, but it runs only when that loader runs; it is not a guaranteed server-side expiry.

The UI tells drivers to keep the page open while sharing. This is important because mobile browsers can suspend background tabs, lock-screen pages or browser processes.

## 2. Gaps and risks

### P0 — No explicit network-state UX

No `online`/`offline` event listener or `navigator.onLine` handling was found. Users may not receive an immediate, consistent indication that their device has lost connectivity. Browser online status is only a hint; every important request still needs a server-confirmed result.

### P0 — Realtime recovery is incomplete

The subscription reports `CHANNEL_ERROR` and `TIMED_OUT`, but no explicit retry/backoff or recovery state machine was found. A channel may remain unavailable until another account refresh recreates it. Do not assume a failed realtime channel automatically recovers in every client/network condition.

### P0 — Unknown booking-action outcome needs safe reconciliation

For create booking, offer submission, offer acceptance, cancellation, trip status changes and payment checkout, a dropped connection can occur after the server commits but before the client receives the response. The UI must not blindly submit a second mutation. This risk aligns with the previously documented lack of booking submission idempotency and payment retry idempotency.

### P1 — No page resume / visibility recovery

No `visibilitychange`, `pageshow` or equivalent resume handler was found. On return from a locked phone or background tab, the app should refresh authoritative booking state, verify the assigned driver/trip status and location freshness, and re-establish realtime.

### P1 — GPS is foreground-dependent

The browser geolocation watch is not a guaranteed background tracking service. If the page is suspended, the passenger may see an old marker. The app should show a clear stale/paused state and never imply the driver is moving live when the last coordinate is old.

### P1 — Persisted location cleanup is client-dependent

The code attempts deletion on GPS error, write failure, explicit stop and when it next loads active trips. If the browser crashes, closes, loses power or cannot reach Supabase, cleanup may not run. A server-side expiry/cleanup mechanism is needed so old coordinates become inaccessible and are purged even when the client disappears.

### P1 — Realtime is not the source of truth

A realtime event can be missed during disconnection. After reconnect, the client must re-query authoritative booking, offer, notification and trip state. Replaying only missed UI events is insufficient.

## 3. Required recovery design

Use a small, explicit client state machine:

- **Connected:** requests and realtime are healthy; show the last server-confirmed update time.
- **Offline:** browser reports network loss or requests fail; disable duplicate-sensitive actions and preserve the current screen with a clear banner.
- **Reconnecting:** network appears available; recreate realtime channel with bounded exponential backoff and jitter.
- **Syncing:** fetch authoritative bookings, offers, active trip, driver assignment, notifications and current location freshness.
- **Recovered:** only after successful server reads; re-enable actions and show the last successful sync time.
- **Needs help:** if recovery fails beyond a defined interval, show safe instructions and support contact/status without claiming a human has been notified.

Browser online events should trigger a reconnect attempt, not be treated as proof that Supabase is reachable. Use request timeouts and bounded retries only for safe reads. Mutations must use stable idempotency keys and reconcile by request ID before any retry.

## 4. Safety rules for trip actions

- Never create a second booking because the first response timed out. Reconcile using a client-generated stable request ID and a database uniqueness constraint.
- Never submit a second driver offer blindly; fetch the existing offer for the same booking/driver and return its state.
- After acceptance/cancellation/status-change timeout, re-fetch the booking and determine the committed server state before offering another action.
- Keep active trip actions disabled while their outcome is unknown.
- Never infer trip completion, cancellation, payment or refund from a client toast alone.
- If the assigned driver or booking state changed while offline, replace stale controls with the current server-authoritative state.
- Keep an explicit safe assistance route available when the user cannot reconnect.

## 5. GPS and location freshness rules

- Show the timestamp of the last server-confirmed location.
- Suggested UX states: fresh up to 15 seconds; delayed 15–30 seconds; stale 30–120 seconds; hide the live marker after 120 seconds and show “Live location unavailable.” These are proposed product thresholds, not measured performance or legal standards.
- Do not extrapolate a driver's position from stale coordinates.
- When the page resumes, revalidate that the trip is still active and restart sharing only after the driver is clearly informed and location permission remains valid.
- On trip completion/cancellation, stop the watch and remove the trip's location promptly.
- Add a server-side expiry process for location rows; do not rely only on a browser cleanup path.
- Test GPS permission denial, poor accuracy, device sleep, app backgrounding, browser termination, network loss during upsert and network restoration.

## 6. Test matrix before pilot

Use synthetic accounts and trips in a non-production environment:

1. Lose network before booking submit; restore; confirm no booking is created twice.
2. Lose network after server accepts booking but before response; restore; confirm the same booking is recovered.
3. Lose network during offer submission and acceptance; verify no duplicate offer or conflicting assignment.
4. Lose network during cancellation and trip status update; reconcile from server state.
5. Force realtime timeout; verify bounded retry, channel replacement and authoritative resync.
6. Keep the page backgrounded/phone locked; return; verify status and location are marked stale until refreshed.
7. Lose network during GPS upsert; verify no false “sharing” state and confirm server-side cleanup/expiry.
8. Complete/cancel a trip while the other participant is offline; verify their next sync reflects the final state.
9. Sign out during reconnect; verify old channels and location watches cannot resume under the previous account.
10. Simulate repeated reconnect failures; verify useful recovery/support guidance and no infinite rapid retry loop.

Capture logs with correlation IDs and timestamps, but do not log full coordinates, message bodies, tokens or identity documents.

## Release gate

**NO-GO for public dispatch until** network-state UX, bounded realtime recovery, resume reconciliation, idempotent mutation handling, GPS stale-state UX, server-side location expiry and the test matrix pass in a non-production environment.

No production changes were made during this audit.
