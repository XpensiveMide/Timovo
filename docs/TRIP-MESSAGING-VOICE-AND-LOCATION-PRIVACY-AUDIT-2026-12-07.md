# TIMOVO — trip messaging, voice-note readiness and location privacy audit

**Date:** 7 December 2026  
**Status:** Read-only audit and design recommendations; no production changes  
**Branch:** `feature/timovo-live-trip-map`

## Executive summary

Current frontend implements text chat and foreground driver location sharing. The inspected `index.html` contains no `MediaRecorder`, `getUserMedia`, `RTCPeerConnection`, or call-signalling implementation. Voice notes and voice/video calls therefore remain planned work, not working app features.

The database has participant-based chat access and active-trip-only message sending, but participants can continue reading historical messages without a trip-status/time boundary. Location sharing is permission-based and foreground/browser-dependent. Cleanup exists in client code, but there is no verified server-side retention/deletion schedule or guarantee that cleanup runs when the browser closes unexpectedly.

## Verified current behaviour

### Text chat

- `renderTripChat` loads up to 50 messages ordered oldest-first, sends plain text up to 1,000 characters and subscribes to Realtime INSERT events.
- Chat input is rendered only when the container says the trip is accepted, arrived or in progress.
- The database INSERT policy checks sender identity, booking participation, assigned driver and active booking status.
- The SELECT policy checks only whether the caller is the customer or assigned driver on that booking. It does not enforce an active-trip or post-trip retention window. Old participants can therefore read historical messages while their participant relationship remains.
- The realtime channel is stored in an in-memory map and replaced when the same booking chat is reopened. A clear app-wide teardown on trip completion, sign-out, page hide or loss of participant access was not verified.
- Message body is rendered with `textContent`, which avoids treating message text as HTML in this component.

### Voice notes and calls

- No browser implementation for recording, playback, microphone/camera capture, WebRTC peer connections or call signalling was found in the inspected frontend.
- Existing voice-note SQL and call-signalling documents are design/draft material only. They must not be represented as active features.
- No media bucket, upload policy, file validation, recording lifecycle or retention enforcement was verified as deployed.

### Driver location sharing

- Driver location is captured using browser geolocation `watchPosition`, high accuracy, maximum cached age 5 seconds and timeout 20 seconds.
- Client throttles writes to roughly one update every five seconds and stores coordinates, accuracy, heading, speed, booking and driver IDs.
- The UI tells drivers to keep TIMOVO open. Background/closed-browser continuity is not guaranteed.
- RLS permits the driver to read their own location and the assigned customer to read location only while booking status is accepted, arrived or in progress.
- Driver can insert/update/delete their own location row. The policies shown do not by themselves prove all writes are bound to a currently active booking; the separate trigger validation previously audited provides additional validation.
- Client attempts to delete locations after stop, geolocation error and when loading active trips discovers stale booking IDs. If the browser is closed, the device loses power, or deletion fails, client cleanup may not execute.
- Customer UI displays update time and warns when the location is older than 30 seconds. It may show an OpenStreetMap embed around the current coordinates.
- A server-side expiry/retention job was not verified. Precise location should not be retained indefinitely.

### Notifications

- Users can read their own notifications and update their own read timestamp under RLS.
- This is an in-app notification inbox, not proof of push delivery, emergency paging or guaranteed real-time delivery.

## Priority risks and design changes

### P0 — Message privacy lifecycle

1. Define chat access window: active trip plus a documented short post-trip support window; after that, ordinary participant reads should stop unless a narrowly scoped dispute/safety/legal hold applies.
2. Preserve evidence through controlled retention/legal hold rather than cascade deletion. Provide an audited restricted process for support/legal access.
3. Ensure message sender identity is always derived from `auth.uid()` server-side, not trusted from client payload.
4. Add rate limits, abuse reporting/blocking and content-size/type validation at server boundary.
5. Close Realtime channels on trip completion, sign-out, booking switch, page lifecycle events and auth loss; reload authoritative status after reconnect.
6. Never show a report's confidential content to the reported participant.

### P0 — Location lifecycle and consent

1. Show explicit passenger-facing and driver-facing disclosure: what is collected, when, who can see it, why and when it stops.
2. Start location sharing only for an assigned active trip after permission and clear driver action; never collect continuously when offline or between trips.
3. Add server-side expiry for location rows, independent of browser cleanup. Delete or irreversibly reduce precision after trip completion plus a defined short operational window unless a documented safety/legal hold applies.
4. On completion/cancellation/safety exit, server-side state transition must stop eligibility for new location writes and customer reads immediately.
5. Do not rely on browser timers, page unload or the driver's next login for privacy cleanup.
6. Record location freshness and accuracy; avoid implying a stale coordinate is live.
7. Test permission denial, weak signal, backgrounding, app closure, reconnect and failed deletion.

### P1 — Voice notes

1. Use a private storage bucket; never public media URLs.
2. Validate MIME type, actual file signature, size, duration and ownership server-side; do not trust file extension or client metadata.
3. Use short-lived signed playback URLs and participant checks on every request.
4. Limit duration and file size to keep free-tier usage sustainable; establish quotas and abuse controls.
5. Do not automatically download or autoplay audio.
6. Allow users to report abusive media; retain evidence only under a documented policy.
7. Define deletion, retention and legal-hold rules before enabling uploads.
8. Provide text fallback for accessibility and weak connections.

### P1 — Voice/video calls

1. Implement authenticated call signalling with booking participant and active-trip checks; reject unrelated users and stale/completed bookings.
2. Use WebRTC for media; signalling messages must not expose session credentials or be readable by other users.
3. Decide whether a TURN relay is needed for reliable mobile connectivity; assess its cost before enabling. Do not promise free global call reliability without testing.
4. Ask for microphone/camera permission only after a user starts a call; show clear mute/camera/end controls and connection state.
5. Calls must never be silently recorded. Any recording requires explicit consent and legal/privacy review.
6. Add rate limits, call timeout, missed-call state, abuse reporting and safe fallback to text.
7. Test iOS Safari and Android Chrome, weak networks, permission denial, interrupted calls and background/foreground transitions.

## Recommended server-side invariants

- A chat/voice/call session belongs to exactly one booking and only its two verified participants.
- New sends/uploads/call signalling require an eligible booking state and participant identity derived from the authenticated session.
- Read access follows the documented retention window, not simply historical participation forever.
- A trip completion/cancellation/safety-exit event immediately ends live location and new communication eligibility according to the policy.
- Location expires on the server even if the driver device disappears.
- Safety/legal holds are explicit, reasoned, time-bounded/reviewed and audited; they do not create general staff access.
- All admin access to private messages, audio and precise location is least-privilege and logged.

## Minimum acceptance tests

1. Unrelated account cannot read, send or subscribe to a trip chat.
2. Passenger and driver can send only while the booking is eligible.
3. Historical chat read expires according to the policy; legal hold is narrow and audited.
4. Realtime channels close on sign-out and trip terminal state.
5. Spoofed sender ID is rejected or ignored in favour of authenticated identity.
6. Driver location is readable only by the assigned customer during active states.
7. Location writes fail after terminal state even if a client keeps sending.
8. Server expiry clears old location without requiring a driver to reopen the app.
9. Voice uploads reject wrong MIME/signature, oversized, too-long and unauthorized media.
10. Voice playback URL expires and cannot be reused by an unrelated account.
11. Call signalling rejects nonparticipants, stale trips and expired sessions.
12. iOS Safari and Android Chrome tests cover permission, background, reconnect, low bandwidth and interrupted media.

## Free-first delivery order

1. Confirm authoritative migration history and establish verified DB plus Storage backup/restore.
2. Implement message retention and location expiry using database-native scheduled capabilities only if available and safely configured; do not assume a scheduler is enabled.
3. Fix honest UI claims and lifecycle cleanup.
4. Test text chat and location on real iOS/Android devices.
5. Implement voice notes using private storage and strict limits; test storage quota impact before rollout.
6. Implement call signalling and WebRTC only after evaluating reliable TURN needs and actual cost.
7. Roll out in a small controlled pilot with monitoring and support coverage.

## Release decision

**NO-GO for public launch of voice/video or full location guarantees.** Text chat and foreground location have working foundations, but historical message access, server-side location retention and lifecycle guarantees need tightening. Voice notes and voice/video calls are not implemented in the inspected frontend. No SQL, production data, settings or deployment were changed in this audit.
