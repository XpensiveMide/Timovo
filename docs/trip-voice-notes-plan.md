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

## Calls
Voice/video calling is a separate WebRTC feature. Signalling must be private to the active booking participants, and calls must be user-initiated with visible microphone/camera permission prompts. Free STUN alone cannot guarantee connections through all mobile carrier NATs; TURN reliability may require paid infrastructure, so no TURN service is enabled.
