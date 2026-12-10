# TIMOVO Trip Communication, Privacy and Media Readiness Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend, schema, RLS, trigger and storage review. No code, data, settings or deployment changes.

## Executive summary

TIMOVO currently has text-only trip chat and a direct phone-call link to the driver's phone number. Database rules restrict sending new chat messages to the two assigned participants while a trip is active. However, read access to old trip messages continues for booking participants after the trip ends, and the frontend does not visibly close a chat channel when a trip becomes inactive. Driver phone numbers are exposed to the assigned passenger through the driver-details RPC. Voice notes, in-app voice calls and video calls are not implemented in the inspected frontend.

The highest-priority privacy repair is to define a limited post-trip message-access period and ensure both the database and client enforce it. Realtime channel teardown should follow trip completion/cancellation as well as sign-out/account changes.

## Evidence reviewed

### Frontend
Read-only review of feature-branch `index.html`:
- `renderTripChat`
- `renderAssignedDriverIdentity`
- `tripChatChannels` lifecycle
- auth state-change cleanup
- driver location rendering and geolocation calls

### Database
Read-only inspection of:
- `trip_messages` columns and RLS policies
- `driver_locations` columns and RLS policies
- `notify_trip_message` trigger function
- `clear_completed_trip_location` trigger function
- relevant notification policies and Storage bucket metadata

No message bodies, phone numbers, location rows, user accounts or private files were queried.

## Confirmed current behaviour

### Text chat
- Messages are stored in `trip_messages` with booking ID, sender ID, body and timestamp.
- Frontend loads the latest 50 messages for a booking, ordered oldest-first in the returned page.
- The message input is limited to 1,000 characters in the browser.
- New messages can be inserted only by the signed-in sender when they are the booking's passenger or assigned driver and booking status is accepted, arrived or in_progress.
- An INSERT trigger creates an in-app notification for the other assigned participant.
- Realtime listens for new INSERT events for that booking.
- On an auth user change, the frontend removes all currently tracked trip chat channels.

### Message access after a trip
The SELECT RLS policy allows either booking participant to read messages for that booking without checking booking status. The INSERT policy does check that the trip is active. Therefore:
- sending stops after the trip is no longer active;
- reading old messages does not stop at trip completion/cancellation;
- no retention cutoff is encoded in the inspected SELECT policy.

This may be intentional for receipts/disputes, but indefinite access is not a privacy policy. TIMOVO needs an explicit, documented post-trip access window and a secure support/evidence retention process.

### Channel lifecycle
The frontend removes an existing channel if the same booking chat is rendered again and clears all tracked channels when the signed-in account changes. The inspected code does not show channel removal when a booking becomes completed/cancelled, when a trip card is removed, when the page is hidden, or on a dedicated trip-close event. This can leave unnecessary subscriptions active for the remainder of the page session.

### Direct phone contact
The passenger's assigned-driver identity card obtains a driver phone number from `customer_get_assigned_driver_details` and renders a `tel:` link. This is a direct dialler handoff, not an in-app call or masked relay. No equivalent passenger-number disclosure to the driver was confirmed in this inspection. Direct phone contact can reveal personal numbers and enable contact outside the trip; it should be an explicit consent-based choice.

### Location
The database policy allows a driver to read their own location and the assigned passenger to read that location only while the booking is accepted, arrived or in_progress. The location-write trigger verifies that the authenticated driver owns the location, is approved, and has the active assigned booking. A booking-status trigger deletes location rows when the booking leaves the active states. This is a good database-side privacy boundary to preserve.

### Voice and video
No `MediaRecorder`, `getUserMedia` or `RTCPeerConnection` implementation was found in the inspected frontend. No dedicated voice-note/call/video signalling tables or media storage bucket were identified in the targeted schema/bucket review. These features are not currently implemented and should not be advertised as available.

## Risks and gaps

1. **Post-trip message visibility has no time limit.** Former trip participants can continue reading the old thread through RLS.
2. **Realtime teardown is incomplete.** Auth changes clear channels, but trip completion/cancellation does not visibly remove the matching channel.
3. **Phone privacy is weak.** The assigned passenger receives the driver's direct phone number and can call outside TIMOVO. There is no masked relay or per-trip consent switch in the inspected UI.
4. **No report/block controls in chat.** The chat UI has no visible block/mute/report shortcut, although a separate trip safety report panel exists.
5. **No server-enforced message length rule was confirmed.** The 1,000-character limit is set in the browser; enforce the same bound in the database or a validated RPC.
6. **No media moderation/retention model exists.** Voice notes and video would introduce sensitive audio/video and storage costs, consent requirements and abuse risks.
7. **No call signalling or TURN design exists.** Direct peer-to-peer WebRTC alone cannot guarantee reliable connections across mobile networks/NATs. TURN bandwidth can create recurring cost, so do not activate this without a cost and abuse-control plan.
8. **No call/voice safety controls exist.** There are no call consent prompts, call state/timeout, emergency hang-up, abuse reporting metadata or controls to prevent repeated unwanted calls.
9. **Realtime delivery is not a durable guarantee.** Users still need a refresh/re-fetch path and clear sent/delivered/read semantics; a realtime subscription alone is not proof that a recipient saw a message.

## Recommended communication policy

### During an active assigned trip
- Keep text chat limited to the assigned passenger and driver.
- Use in-app relay calling by default; do not expose personal phone numbers unless both participants explicitly consent.
- Show only the minimum identity and trip information required.
- Provide block/report and emergency assistance controls without implying that TIMOVO dispatches emergency responders.
- Preserve an accessible text option for people who cannot or do not want to use voice/video.

### After a trip
- Stop new messages and tear down realtime channels immediately when the trip becomes terminal.
- Permit read-only access for a defined short window (recommended starting point: 30 days) for receipts, disputes and safety reports, subject to legal/privacy review.
- After the window, restrict ordinary participant access while retaining only records required for a documented legal, payment or safety case.
- Provide a clear notice explaining the retention window and how a participant can request a copy or raise a dispute.

### Voice notes
- Use a private Storage bucket with strict authenticated upload/download policies tied to the booking and sender.
- Enforce size, duration, MIME/container and rate limits server-side.
- Use short-lived signed URLs; do not use public buckets.
- Define deletion/retention, evidence preservation for an open case, and protection against malicious files.
- Offer text fallback and explicit recording/send controls; never record automatically.

### Voice and video calls
- Require explicit call initiation and recipient acceptance; no auto-answer.
- Use authenticated, booking-scoped signalling; only the two current participants may join.
- Calls should expire when the trip is terminal, participant assignment changes, or either person ends the call.
- Use short-lived tokens, rate limits, abuse reporting, blocking, and no recording by default.
- Plan for TURN infrastructure and bandwidth cost before release. Do not add paid infrastructure without explicit budget approval.
- Provide clear camera/microphone permission prompts and visible camera/mic indicators.
- Do not expose phone numbers as a fallback without consent.

## Recommended implementation order

P0:
1. Change message SELECT policy to allow only active participants plus a defined post-trip access window; preserve a separately controlled support/evidence process.
2. Enforce message body length on the server/database, not only the browser.
3. Remove the booking's realtime chat channel when its status becomes terminal, and on page hide/unload where appropriate; always re-fetch state on return.
4. Replace automatic driver-number exposure with consent-based in-app relay or explicit mutual number sharing.
5. Add report/block controls within chat and an accessible text fallback.
6. Document and disclose retention and notification semantics.

P1:
1. Add voice notes only after private media storage, validation, quotas and retention are ready.
2. Add authenticated call signalling, recipient consent, call timeout and TURN cost plan.
3. Add video only after voice call abuse controls, permissions, bandwidth and privacy review pass.
4. Add durable delivery state only if it can be truthfully measured; distinguish sent, delivered and read.

## Acceptance tests

1. A non-participant cannot read or send messages for a booking.
2. An assigned passenger and driver can exchange text only while the booking is active.
3. When a trip completes or is cancelled, the realtime channel is removed and new sends are rejected server-side.
4. After the documented post-trip window, ordinary participants cannot read messages; authorised case access remains audited and purpose-limited.
5. A 1,001-character message is rejected by the server even if submitted outside the browser UI.
6. A user cannot subscribe to another booking's realtime channel and receive message content.
7. Auth sign-out/account switch clears every chat subscription.
8. The driver phone number is not revealed without the required explicit consent; relay calling does not reveal either phone number.
9. Voice-note upload rejects oversized, unsupported or expired media and is never publicly accessible.
10. Calls require the other participant's acceptance and expire on terminal trip state.
11. A blocked participant cannot repeatedly initiate unwanted calls/messages.
12. Location access stops when the booking leaves active states and the corresponding stored location is removed.
13. Realtime interruption does not lose authoritative state; reconnect refreshes booking and message state.

## Release gate

NO-GO for public dispatch until post-trip message access, realtime teardown and phone-number disclosure are resolved. Voice notes, voice calls and video calls remain future features and must not be represented as live capabilities until their privacy, safety, cost and reliability gates pass. This review is documentation only; no production resources were modified.
