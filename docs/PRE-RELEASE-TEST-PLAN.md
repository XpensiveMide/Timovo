# TIMOVO Pre-Release Test Plan

This plan is for controlled testing only. It does not authorize production deployment or public launch.

## Passenger live-location panel
- Test a booking in each active state: accepted, arrived, in_progress.
- Confirm the location panel is absent for pending, completed, and cancelled bookings.
- With the driver sharing location, confirm the passenger sees only the driver assigned to that booking.
- Confirm a new driver_locations update causes the passenger booking panel/map to refresh through Realtime.
- Confirm the displayed update time changes and stale positions are clearly labelled.
- Deny browser geolocation and verify the driver sees a clear error without false "sharing" success.
- Disable network during sharing; verify errors are visible and the UI does not claim fresh location.
- Stop sharing; verify the passenger no longer sees a fresh position.
- Complete/cancel the trip; verify the database cleanup trigger removes the location row.
- Test on iPhone Safari and Android Chrome, including low-bandwidth mobile data.

## Map privacy and reliability
- Verify that only the assigned passenger can read a trip's location under RLS.
- Verify unrelated authenticated users and anonymous users cannot read driver_locations.
- Confirm coordinates are never placed in public URLs, analytics, or logs.
- Check OpenStreetMap embed loading on mobile networks and with content blockers.
- Treat the current embedded map as a live-updating position marker, not a turn-by-turn navigation route or ETA.
- Confirm map failures do not block booking, chat, cancellation, or trip status actions.

## Voice notes (not implemented)
- Do not store audio bytes in trip_messages.body.
- Test private bucket policies against passenger, assigned driver, unrelated user, and anonymous user.
- Enforce file size, MIME type, and duration on both client and server.
- Use short-lived signed URLs; do not make audio objects public.
- Test upload interruption, retry, deletion, retention, and access after trip completion.
- Do not record or upload until the user explicitly taps record/send.

## Voice/video calls (not implemented)
- Only the assigned passenger and driver may signal a call for an active booking.
- Request microphone/camera permission only after explicit user action.
- Test accept, decline, busy, timeout, hang-up, reconnect, network switching, and permission denial.
- Test iOS Safari and Android Chrome.
- Do not claim calls are reliable on all mobile networks until TURN relay behaviour is tested; a free STUN-only setup is not a production guarantee.
- Never record calls by default.

## Payment and booking integrity
- Test duplicate checkout clicks and concurrent checkout attempts.
- Verify webhook signatures and server-side transaction status before marking a payment successful.
- Test wrong amount, currency, reference, payer, booking owner, duplicate webhook, and delayed webhook.
- Confirm no client-side action can mark a booking paid or change an agreed fare.
- Test cancellation at every permitted booking state and verify payment/refund handling.

## Release gate
No production merge or launch until:
- A database export is completed and restore-tested.
- Storage objects are separately backed up.
- RLS and authorization tests pass for all roles.
- Payment webhook end-to-end tests pass in test mode.
- Core flows pass on real iOS and Android devices.
- Known limitations and incident/support procedures are documented.
- The owner explicitly approves the controlled release.
