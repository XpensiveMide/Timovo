# TIMOVO in-app calling — signaling security design

**Status:** design only; no SQL, Edge Function, Realtime policy, client code or production setting changed.
**Branch:** `feature/timovo-live-trip-map`
**Purpose:** secure, low-cost-first voice/video calls between the passenger and the assigned driver for one active booking.

## 1. Non-negotiable constraints

- Voice/video calls are not implemented or live today.
- Preserve existing text chat, trip booking, payments and location sharing.
- No automatic microphone or camera activation. The user must tap Call, and the recipient must accept before media starts.
- Do not record calls or store media by default.
- Do not expose phone numbers as a workaround.
- No paid TURN provider, paid upgrade, or new recurring bill. STUN-only tests are development experiments, not a promise of reliable production calls.
- Calls must not be described as emergency service. Keep existing emergency guidance.

## 2. Recommended architecture

### Call control plane
Use a server-authoritative call state machine. A narrowly scoped Supabase Edge Function (or a carefully audited database RPC) must:
1. Authenticate the caller from the bearer token using Supabase Auth `getUser`; never trust a client-supplied user ID.
2. Load the booking from the database and verify that the caller is exactly its customer or assigned driver.
3. Verify the booking is in an allowed active state: `accepted`, `arrived`, or `in_progress`.
4. Derive the other participant from the booking. Do not accept arbitrary callee IDs from the browser.
5. Create a call with a short ringing expiry, e.g. 45 seconds, and enforce one live call per booking using a database transaction/unique partial index.
6. Make accept, decline, end and expiry transitions conditional and atomic. A late accept must not revive an expired or ended call.
7. Reject requests after cancellation, completion, reassignment or participant/session revocation.

The browser must not be allowed to insert or update authoritative call-state rows directly.

### Signaling plane
Use a private Realtime Broadcast channel scoped to the generated call UUID, e.g. `trip-call:<call-uuid>`. Never use a predictable booking-only public topic.

Preferred safe path: clients send offer/answer/ICE envelopes to an authenticated signaling Edge Function. The function validates the caller's current membership and call state, validates the event type and payload size, then broadcasts to the private call channel. The recipient listens only while the call is ringing/accepted. This avoids treating a client-supplied `sender_id` as proof of identity.

Private-channel RLS must authorize only the two current call participants, and must verify the call is still in a live state and its booking is still active. Use the current Supabase Realtime private-channel authorization documentation when implementing this. Do not copy broad example policies that allow every authenticated user to read or write every private channel.

Signaling payloads may contain only the minimum required WebRTC data:
- call UUID and event kind (`offer`, `answer`, `ice`, `hangup`, `renegotiate`)
- validated SDP or ICE candidate envelope
- server-generated sequence/expiry metadata where practical

Never include access tokens, phone numbers, profile data, payment details, exact location or private Storage paths. Bound payload sizes, reject unknown event types, and expire/ignore stale messages. Do not persist SDP/ICE in ordinary trip messages or logs.

### Media plane
WebRTC carries audio/video peer-to-peer when network conditions allow. Use STUN for initial development tests only. Some mobile carrier networks require TURN relay; without a reliable TURN plan, calls may fail to connect or recover on some networks. Do not claim universal connectivity.

Start with audio only. Add video only after audio is stable. Camera must remain off until the user explicitly enables it, with a persistent camera-on indicator. Mute, camera-off, speaker/audio route where supported, hang-up and connection state must be visible.

## 3. Suggested authoritative call record

A future `trip_calls` table should contain:
- `id` UUID primary key
- `booking_id` UUID foreign key
- `caller_id` and `callee_id` derived by trusted server logic
- `media_kind` constrained to `audio` or `video`
- `state` constrained to `ringing`, `accepted`, `declined`, `ended`, `expired`, or `failed`
- `created_at`, `expires_at`, `accepted_at`, `ended_at`
- server-controlled state/version fields to reject stale transitions

A partial unique index or equivalent transactional lock must prevent more than one `ringing` or `accepted` call for a booking. Confirm exact PostgreSQL index semantics and existing schema before writing a migration. Do not assume a client-side “check then insert” is concurrency-safe.

Do not grant authenticated clients direct INSERT/UPDATE/DELETE on this table. Participant-scoped SELECT may be granted only after RLS is verified; all state transitions go through the trusted server path.

## 4. State machine and race handling

Allowed transitions:
- `ringing -> accepted`
- `ringing -> declined`
- `ringing -> expired`
- `accepted -> ended`
- `accepted -> failed`

All other transitions are rejected. A scheduled cleanup or request-time expiry check should mark abandoned ringing calls expired. Either participant may end an accepted call. Repeated end/decline requests should be idempotent. A second caller while a call is ringing/accepted receives a safe “call already in progress” response.

The server must re-check booking status and assigned participant on every control-plane request. A booking cancellation/completion should atomically prevent further call operations; any active call is ended or invalidated.

## 5. Abuse, privacy and operational safeguards

- Rate-limit call creation per user and booking; add cooldown after repeated unanswered calls.
- Prevent repeated ring notifications and duplicate call creation.
- Set a maximum ringing lifetime and a maximum call duration policy before public release.
- Avoid logging raw SDP, ICE candidate addresses, tokens or call media.
- Store only minimal call audit metadata: call ID, booking ID, participant IDs, transitions, timestamps and failure category.
- Provide report/block/escalation workflow before enabling calls to the public.
- Do not allow support/admin staff to listen to calls; no recording exists.
- Handle permission denial, browser interruption, tab close, network switch, ICE failure, stale offer, recipient decline and simultaneous call attempts.
- On sign-out, trip closure or authorization loss, stop local media tracks, close peer connections and unsubscribe from the private channel.

## 6. Required verification before pilot

1. Two real accounts assigned to one active booking can ring/accept/end an audio call.
2. A third account cannot subscribe, receive signaling or create a call.
3. A driver cannot call after reassignment; a passenger cannot call a non-assigned driver.
4. Cancelled/completed bookings cannot create or accept calls.
5. Concurrent call creation results in exactly one live call.
6. Expired calls cannot be accepted; replayed/stale signaling is ignored.
7. Recipient acceptance is required before any remote audio is played.
8. Microphone and camera permission denial leaves text chat usable.
9. Hang-up, sign-out, page close and booking closure release tracks and connections.
10. Test poor bandwidth, mobile data/Wi-Fi switching and multiple Nigerian carrier networks.
11. Confirm the free STUN-only path's actual failure rate; do not generalize from one successful test.
12. Run regression tests for existing booking, text chat, payment and location features.

## 7. Rollout gates

- First: verified database and Storage backup plus restore rehearsal.
- Then: implement and test the server-authoritative call state machine and scoped signaling authorization.
- Then: audio-only internal test on iPhone Safari and Android Chrome.
- Only after audio reliability: video controls and camera tests.
- Controlled pilot before broad availability.
- Keep calling feature flag disabled until every security and device test passes.

**Decision:** no call code is being enabled by this design. No production deployment or paid service is authorized.
