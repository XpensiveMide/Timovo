# TIMOVO trip voice notes — implementation notes

Status: prepared on an isolated feature branch; NOT applied to Supabase and NOT deployed.

## Existing chat constraints
- Existing `trip_messages` remains untouched.
- Its required text body and current RLS make it unsuitable for raw audio or base64.
- Audio should be uploaded as a private Storage object, with metadata in `trip_message_attachments`.
- Upload sequence: insert metadata row first, upload to the exact object path second; if upload fails, delete the metadata row.
- Playback must use a short-lived signed URL requested by an authenticated participant.
- UI should offer record, stop, preview, send, cancel and playback; no automatic microphone activation.

## Draft migration
See `supabase/drafts/20261207_trip_voice_notes.sql`.
It limits files to 10 MB and recordings to 120 seconds, restricts access to booking participants, and permits new uploads only during accepted/arrived/in-progress trips.

## Before applying
1. Verify a database backup and restore procedure.
2. Review the current Storage RLS policies for name collisions and policy interactions.
3. Test MIME support on iOS Safari and Android browsers; browser recording MIME types vary.
4. Add client-side size/duration checks, but rely on bucket restrictions and RLS server-side.
5. Test unauthorized reads, uploads to another booking, ended trips, failed uploads, duplicate sends and signed URL expiry.


## Frontend implementation contract (reviewed before coding)

The current `renderTripChat` implementation is text-only. Keep it working unchanged and add voice notes as a separate, feature-gated attachment flow. Do not put audio bytes, data URLs, or base64 into `trip_messages.body`.

### Recording and browser compatibility
1. Show the record control only when the booking is active (`accepted`, `arrived`, or `in_progress`), the signed-in user is a booking participant, and the voice-note feature flag is enabled.
2. Request microphone permission only after the user taps **Record**. Never request it on page load or merely when opening chat.
3. Require `navigator.mediaDevices.getUserMedia` and `window.MediaRecorder`. If either is unavailable, show a clear “Voice recording is not supported in this browser” message and leave text chat usable.
4. Select a recorder type by testing supported candidates with `MediaRecorder.isTypeSupported`. Prefer a browser-supported format from WebM/Opus, Ogg/Opus, MP4/AAC, then a supported fallback. Do not assume iOS Safari and Android Chrome produce the same format.
5. After stopping, inspect `Blob.type`. Normalize only a known container type to one of the SQL allowlist values: `audio/webm`, `audio/ogg`, `audio/mp4`, `audio/aac`, `audio/mpeg`, or `audio/wav`. A codec suffix may be removed only after the recorded container is identified. If the type is empty, unknown, or inconsistent with the selected recorder type, refuse to upload rather than guessing.
6. Enforce 120 seconds and 10 MiB before upload. Enforce the 10 MiB Storage bucket cap as the server-side backstop. A client-side check is only a usability check, not a security boundary.
7. Provide explicit **Record**, **Stop**, **Preview**, **Send voice note**, and **Cancel** actions. Cancel stops the recorder, stops every microphone track, clears the preview URL, and discards the blob. Revoke preview object URLs after use.

### Upload, retries, and cleanup
1. Re-check the booking status and participant identity immediately before sending. Do not allow a send if the trip is no longer active.
2. Create a random UUID attachment ID and an object path exactly `<booking UUID>/<attachment UUID>.<validated extension>`; never use user-supplied filenames.
3. Insert the metadata row with the authenticated user's ID, exact object path, canonical MIME, and measured duration. RLS is the authority for participant and active-trip checks.
4. Upload the blob to the private `trip-audio` bucket with `upsert: false` and the same canonical `contentType`. Disable the send button while this operation is in progress to prevent double taps.
5. If upload fails, attempt to delete the metadata row. If cleanup also fails, report that cleanup needs retry and retain the attachment ID for diagnostics; do not claim the message was sent.
6. If the upload succeeds but the UI loses its response, query the metadata row by its UUID/object path before retrying. Never create a second attachment blindly.
7. Playback: fetch metadata through the participant-scoped table query, then request a short-lived signed URL for that exact object path. Do not make the bucket public and do not store signed URLs in the database.
8. For sender deletion, delete the Storage object first (while the metadata policy can still authorize the sender), then delete the metadata row. Surface partial failures and offer retry; never silently orphan the object.

### Lifecycle and accessibility
- Stop the recorder and microphone tracks on Stop, Cancel, successful send, chat teardown, sign-out, and page hide/unload where supported. Treat browser suspension or page closure as an interrupted recording, not a successfully sent note.
- Do not keep recording in the background. Display a visible recording state and elapsed time.
- Give every control an accessible label; announce recording/upload/playback errors through the chat live region.
- Keep the existing text send, refresh, and Realtime subscription behavior independent from voice-note failures.

### Required tests before enabling
- iPhone Safari and Android Chrome: permission denied, permission granted, supported/unsupported MIME, empty `Blob.type`, maximum duration, over-limit size, interrupted recording, playback and object URL cleanup.
- Auth/RLS: stranger cannot read metadata or audio; passenger and assigned driver can read only their trip; non-participant cannot upload; ended/cancelled trip cannot upload; sender cannot spoof another sender ID.
- Reliability: duplicate taps, offline upload, timeout after Storage accepted the object, metadata insert failure, upload failure, cleanup failure, expired signed URL, sender deletion and partial deletion.
- Regression: existing text chat still sends, refreshes, and receives Realtime inserts when voice-note tables/bucket are not yet installed.

**Release gate:** keep the UI feature flag off until the migration has been reviewed, a verified backup/restore exists, SQL has been applied deliberately, and both iPhone Safari and Android Chrome tests pass. No production deployment is authorized by this document.

## Calls
Voice/video calling is a separate WebRTC feature. Signalling must be private to the active booking participants, and calls must be user-initiated with visible microphone/camera permission prompts. Free STUN alone cannot guarantee connections through all mobile carrier NATs; TURN reliability may require paid infrastructure, so no TURN service is enabled.
