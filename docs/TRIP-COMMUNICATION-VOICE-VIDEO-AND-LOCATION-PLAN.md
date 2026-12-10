# TIMOVO Trip Communication: Voice Notes, Voice Calls, Video Calls and Live Location

**Status:** architecture and implementation plan only — not deployed  
**Review date:** 2026-12-07  
**Target:** `feature/timovo-live-trip-map`  
**Production safety:** no database, Storage, Edge Function, secret, payment or production-site changes were made for this review.

## 1. Current verified position

The current feature-branch `index.html` already contains optional driver-to-passenger live location sharing:

- The driver explicitly starts sharing for an active booking using browser geolocation.
- Location writes are throttled to at most one write every five seconds.
- The driver can stop sharing; the browser page must remain open while sharing.
- The passenger view displays the latest saved location and its age.
- The browser implementation uses `navigator.geolocation.watchPosition`; it cannot promise background tracking after the browser is closed, suspended, or permission is withdrawn.

The live Supabase schema currently has:

- `driver_locations`: booking/driver IDs, latitude/longitude, accuracy, heading, speed and update time.
- `trip_messages`: booking ID, sender ID, text body and creation time.
- `trip_updates`: booking ID, status, optional note and creation time.
- `driver_locations` and `trip_messages` are in `supabase_realtime`.

Current RLS policies restrict location reads to the driver and the customer assigned to that active booking; writes/deletes are limited to the driver. Trip message inserts require the sender to be one of the booking participants and the booking to be accepted, arrived or in progress. Message reads are limited to booking participants.

No voice-note table, voice/video call table, call signaling table, voice-note bucket, or browser WebRTC implementation was found in the inspected schema and feature-branch HTML. This means voice notes and in-app voice/video calls must not be advertised as working today.

## 2. Product behavior

Communication must only be available to the customer and assigned driver for a specific booking. It must not become a general-purpose public calling or messaging system.

### Phase A — voice notes

1. Add a record action only inside the active trip conversation.
2. Request microphone permission only after the user taps record.
3. Record with `MediaRecorder` using a browser-supported MIME type selected at runtime; do not assume every iPhone browser supports the same codec.
4. Show recording duration, playback preview, cancel and explicit send actions.
5. Upload to a **private** Storage bucket under an unguessable booking-scoped path.
6. Store metadata only in a database row: booking ID, sender ID, object path, MIME type, byte size, duration, creation time and deletion/expiry state.
7. Generate short-lived signed playback URLs only after server-side participant and active-trip authorization.
8. Enforce limits server-side: maximum duration, maximum bytes, allowed audio MIME types, per-user rate limits and per-booking limits. Client checks are convenience only.
9. Never expose the bucket publicly or place signed URLs in logs, analytics or push notifications.
10. Define retention and deletion behavior before launch; trip completion must not silently make private recordings public or permanent.

### Phase B — in-app voice and video calls

Use browser WebRTC for media and a narrowly scoped signaling channel for session setup. The database/realtime layer carries signaling metadata only; audio/video media should not be relayed through Postgres or Realtime.

A call must:
- Be initiated by one assigned participant and ring only the other assigned participant.
- Be limited to a single booking and valid trip state.
- Require explicit recipient accept/decline; never auto-enable camera or microphone.
- Show a clear camera/microphone indicator, mute, camera-off, hang-up and connection state.
- End when either participant hangs up, the trip is cancelled/closed, the call expires, or authorization is revoked.
- Avoid storing call audio/video by default.
- Use short-lived, server-authorized signaling access and validate every offer/answer/ICE message against caller, callee, booking and call state.
- Reject replayed, stale, oversized or out-of-order signaling messages; rate-limit call attempts and ringing.
- Avoid exposing raw phone numbers as a substitute for in-app calling.

**Network reliability caveat:** WebRTC can connect peer-to-peer in some networks using STUN, but carrier NATs and restrictive networks may require TURN relay. A free STUN-only setup is not a reliable production guarantee. Do not promise calls will connect everywhere until real-device tests across Nigerian mobile networks and a secure TURN plan are completed. Do not introduce a paid service without the owner's explicit approval.

## 3. Proposed data model (draft only)

Use a private schema or tightly restricted tables, not client-writable public signaling rows.

### `trip_voice_notes`

- `id uuid primary key`
- `booking_id uuid not null`
- `sender_id uuid not null`
- `object_path text not null unique`
- `mime_type text not null`
- `byte_size bigint not null`
- `duration_ms integer not null`
- `created_at timestamptz not null`
- `expires_at timestamptz`
- `deleted_at timestamptz`

No client-supplied sender identity is trusted. Insert and signed-download authorization must verify `auth.uid()` and booking participation on the server. Storage policies must independently enforce the same booking-scoped ownership and access rules.

### `trip_calls`

- `id uuid primary key`
- `booking_id uuid not null`
- `caller_id uuid not null`
- `callee_id uuid not null`
- `media_kind text check in ('audio','video')`
- `state text check in ('ringing','accepted','declined','ended','expired','failed')`
- `created_at timestamptz not null`
- `expires_at timestamptz not null`
- `accepted_at timestamptz`
- `ended_at timestamptz`

Enforce at most one live ringing/accepted call per booking with a concurrency-safe database constraint or transaction. A server-side RPC creates calls after checking the caller and recipient are exactly the booking participants and the booking is active.

### `trip_call_signals` (or ephemeral Realtime Broadcast)

Prefer ephemeral Realtime Broadcast for offers, answers and ICE candidates when supported by current Supabase authorization configuration. If durable rows are required, keep them short-lived, tightly scoped to the call participants, bounded in size, and automatically cleaned up. Never grant broad table SELECT/INSERT to all authenticated users.

## 4. Security and privacy gates

- Do not use user-editable profile metadata as authorization.
- Do not trust booking ID, sender ID, callee ID, object path, MIME type, duration or byte size supplied by the browser without server validation.
- Check booking participation and trip status on every operation, not only when opening the chat.
- Revoke or expire call/signaling access on cancellation and trip completion.
- Do not permit a driver to call a passenger after assignment changes.
- Do not let a passenger enumerate driver/customer IDs or private media paths.
- Do not record calls by default. If recording is ever proposed, it requires a separate explicit product, legal, consent and retention review.
- Add abuse controls: block repeated ringing, message/audio spam, malicious media uploads and harassment reports.
- Add admin access auditing; support staff should not have routine access to private voice recordings.
- Keep location sharing optional, visibly active, trip-scoped and stoppable. Remove stale location rows on trip closure according to a documented retention policy.
- Never describe TIMOVO as an emergency dispatch service. Keep the existing clear 112 guidance.

## 5. Implementation order

1. Complete database and private Storage backup plus a successful restore rehearsal.
2. Fix and test existing trip-message and live-location behavior on real iPhone and Android devices.
3. Implement voice notes with private Storage, server-side validation, signed playback, quotas and deletion tests.
4. Implement call state transitions and participant authorization before enabling media.
5. Implement WebRTC audio first; test permission denial, interruptions, network switching, reconnect, hang-up and simultaneous call attempts.
6. Add video only after audio reliability and camera privacy controls pass.
7. Validate on multiple Nigerian mobile networks and Wi-Fi, including poor bandwidth and background/screen-lock behavior.
8. Roll out to a small controlled pilot; only then consider broad activation.

## 6. Acceptance tests

- A non-participant cannot read messages, voice-note metadata, media objects or call state.
- A passenger cannot initiate a call to a driver who is not assigned to that passenger's booking.
- A driver cannot ring a passenger after reassignment, cancellation or trip completion.
- Two simultaneous call attempts cannot create two active calls for one booking.
- Expired/replayed signaling messages are rejected.
- Microphone/camera permissions are requested only after user action and can be revoked.
- Audio/video never starts before recipient acceptance.
- Private audio URLs expire and cannot be reused after access revocation.
- Oversized, unsupported or spoofed media uploads are rejected server-side.
- Recording cancellation leaves no accessible orphan object.
- Location stops on explicit user action and trip closure; stale data is clearly identified.
- Calls and notes degrade gracefully when the browser lacks MediaRecorder/WebRTC or the network cannot establish a connection.
- No payment or booking lifecycle regression is introduced.

## 7. Release decision

**Not launch-ready for these features.** Live location is present as an optional foreground-browser feature, but voice notes, voice calls and video calls are not implemented in the inspected code/schema. The design above is a safe path to build them without falsely promising background tracking or universal call connectivity.

No paid provider is assumed. A production TURN relay may be necessary for dependable calling; because the owner has no budget, do not activate a paid relay or represent STUN-only calling as production-reliable.
