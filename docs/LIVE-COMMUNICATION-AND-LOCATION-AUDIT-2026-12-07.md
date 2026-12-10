# TIMOVO Live Communication and Location Audit

**Date:** 2026-12-07  
**Scope:** Read-only review of the feature branch application code and live Supabase schema/policies.  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Application file reviewed:** `index.html` (blob `5100a15a82a116718fe59cd7547dd769c3261d12`)  
**Production status:** No production code, database, storage, or configuration changes were made by this audit.

## Findings

### 1. Text chat exists

The current feature-branch UI:
- Loads up to 50 messages for a booking.
- Sends plain-text messages.
- Subscribes to Supabase Realtime INSERT events for that booking.
- Removes a previous in-page channel before subscribing again.

The live database has RLS enabled on `trip_messages`. INSERT policy requires the sender to be the authenticated user and an active assigned-trip participant (accepted, arrived, or in progress). SELECT policy limits messages to the booking's passenger or assigned driver.

**Hardening still needed:** message length and rate limits must be enforced server-side; duplicate/retry behavior and reconnect recovery need tests; subscriptions must be reliably removed when the user signs out, changes account, or leaves a trip view. The current UI sends text only.

### 2. Driver live location exists, with important limitations

The feature-branch UI uses `navigator.geolocation.watchPosition`, asks the driver for permission, and writes location updates to `driver_locations` no more often than approximately every five seconds. The UI explicitly tells drivers to keep the page open. It offers a per-trip stop-sharing action.

The live database has RLS enabled on `driver_locations`:
- The driver can publish/update/delete their own location.
- A passenger can read the location only when they are the customer on the matching booking, the same driver is assigned, and the booking is active.
- The table is included in the `supabase_realtime` publication.

**Limitations and risks:**
- This is foreground browser geolocation, not dependable background tracking. Mobile browsers may suspend a page, stop location updates, or require renewed permission.
- Browser geolocation requires user permission and a secure context.
- The current error callback clears the shared watch and removes only the booking ID captured by that callback; if one watch is serving multiple active bookings, the in-memory sharing set can become inconsistent.
- When active trips are refreshed, stale booking IDs are removed from the in-memory set, but the corresponding persisted location row is not automatically deleted there. RLS prevents passengers from reading it after the trip is no longer active, but retention cleanup is still required.
- Location writes are initiated from the browser. Production hardening should validate booking state and driver assignment server-side, enforce sensible coordinate/accuracy limits, and define expiry/retention.
- A last-known coordinate must be labelled with its timestamp and freshness; it must never be presented as a live position when updates have stopped.

### 3. Voice notes, voice calls and video calls are absent

The reviewed application file contains no implementation using `MediaRecorder`, `getUserMedia`, WebRTC, or a call-signalling service. The live Edge Function inventory contains only payment checkout and Paystack webhook functions. No voice-note upload flow, call session service, or call-signalling endpoint was found in this audit.

These features must not be advertised as available until implemented and tested.

## Recommended implementation sequence (design only)

1. **Finish location safety first:** create server-authoritative start/stop and expiry behavior; prevent location writes for completed/cancelled trips; handle multiple active trips correctly; clean stale rows; show timestamp and stale/offline state; test passenger/driver/admin access boundaries.
2. **Voice notes:** use an explicitly private Storage bucket, strict server-enforced MIME/size/duration limits, random object paths, participant-only upload/download policies, short-lived signed playback URLs, deletion/retention rules, and abuse reporting. Do not store audio as public URLs.
3. **Voice/video calls:** use WebRTC for media and an authenticated signalling layer for offers, answers, ICE candidates, ringing, busy/declined/missed states, and teardown. Signalling must authorize both users against the same active booking. Never trust client-supplied booking IDs alone.
4. **Privacy controls:** both parties must clearly see when microphone, camera, or location is active; require explicit permission; provide immediate stop/mute/camera-off controls; do not record calls by default.
5. **Operational safeguards:** test on real iPhone and Android devices, poor networks, permission denial, backgrounding, app closure, reconnects, account switching, trip cancellation/completion, and concurrent trips. Provide a support/report path before public ride operations.
6. **Cost control:** choose only a free-tier-compatible approach initially. Do not enable a paid TURN/media provider or paid storage service without a separately approved budget. WebRTC direct peer connections may fail on some carrier/NAT networks without TURN; a no-cost prototype cannot promise reliable calling everywhere.

## Release decision

**NO-GO for claiming voice/video calling or dependable background tracking today.** Existing text chat and foreground driver location sharing are partial features, not a complete communications suite. This document is an audit and implementation plan only; it does not modify production or the database.


## Additional passenger-map and lifecycle findings

The passenger booking history does render an OpenStreetMap embed and a larger-map link when a location row exists. It labels the update time and warns when it is older than 30 seconds. This is a last-known point, not turn-by-turn navigation or a continuously animated vehicle marker. Each driver-location Realtime event currently causes the passenger's full booking list to reload, which is simple but can become expensive and visually disruptive at scale.

The browser's auth-state handler removes trip-chat channels when the signed-in user changes, which is a useful safeguard. The reviewed code does not show an equivalent explicit page-visibility/page-unload lifecycle for location sharing. A browser closing or suspending the page should therefore be treated as an abrupt disconnect, not as a confirmed clean stop. The server must expire old location rows and the UI must display stale/offline state.

**Recommended next improvement:** subscribe only to the current user's active booking location rows, update the map marker without rebuilding the entire booking list, and add server-enforced freshness/expiry. Do not broaden location subscriptions to all trips or expose location rows to public/anonymous users.
