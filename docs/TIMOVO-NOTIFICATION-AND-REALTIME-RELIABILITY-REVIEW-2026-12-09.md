# TIMOVO Passenger/Driver Notifications and Realtime Reliability Review
Date: 2026-12-09
Branch: feature/timovo-live-trip-map
Status: Read-only code and database review. No application or database changes.

## Scope
Reviewed the feature-branch index.html notification UI and realtime subscriptions, plus Supabase notification schema, RLS, triggers, and Realtime publication membership.

## Confirmed current design

### Notification records
The public.notifications table contains:
- recipient user_id
- optional booking_id
- notification_type, title and body
- read_at and created_at

Authenticated users can SELECT only their own notifications and UPDATE only their own rows, with both USING and WITH CHECK bound to auth.uid(). The UI also adds a user_id filter when reading and marking a notification read.

The UI loads the latest 30 records, displays title/body/time, counts unread rows in that loaded page, and provides a per-row Mark as read action. Text is rendered with textContent, which avoids interpreting notification content as HTML.

### Events that currently create notification rows
Database triggers create in-app notification rows when:
- a driver offer is inserted (customer receives fare quote)
- a booking changes to accepted, arrived, in_progress, completed, or cancelled (customer and, if assigned, driver receive a status notice)

These triggers insert notification records inside the same database transaction as the offer or booking change. This gives transactional consistency for the in-app record, but it also means a notification insert failure can fail the triggering transaction. This behavior should be explicitly tested and considered before adding more notification work to critical status transitions.

### Realtime
The table is included in supabase_realtime publication. The client subscribes to changes for the signed-in user's notifications and calls loadNotifications when an event arrives. It also subscribes to bookings, driver_locations and driver_offers and refreshes booking/driver views.

The subscription handler surfaces CHANNEL_ERROR and TIMED_OUT with a manual-refresh instruction. The reviewed callback does not visibly handle SUBSCRIBED, CLOSED, or a successful resubscription state with a clear connection indicator. A user can therefore be left unsure whether live updates are currently connected. This is a UI observability gap, not proof that automatic reconnection fails.

## Gaps and risks

1. In-app only: the inspected design creates database notification rows and listens through an open Realtime channel. It does not demonstrate APNs/FCM push delivery, SMS, email, or a background notification service. If the app is closed or suspended, do not promise that a user will receive an immediate alert.
2. No explicit delivery/acknowledgement state: read_at tracks whether the user marked a row read; it does not prove the device displayed or the person saw the message.
3. Limited history: the UI loads 30 records. The unread badge is the unread count in that loaded page, not necessarily the user's total unread count.
4. No notification preferences or quiet hours were found in the reviewed schema.
5. No visible navigation action from a notification to the related booking was found in the reviewed notification renderer.
6. No clear connected/reconnecting/offline status is shown for Realtime; only channel error/timeout gets a manual refresh message.
7. Realtime handlers reload whole views on broad table events. Under growth, this may cause excess reads and UI churn. Use narrow filters and refresh only the affected booking where practical.
8. Notification insert triggers are synchronous with the underlying offer/status transaction. Test behavior if notification insert is unavailable, and keep any future external push delivery asynchronous so third-party outages cannot block trip state changes.
9. There is no evidence in this review that push permissions, device tokens, APNs/FCM credentials, or server-side push dispatch exist. Do not tell users push notifications are active.

## Recommended design (additive; not implemented)

### Phase A — make current in-app alerts dependable
- Add an explicit Realtime state indicator: Connecting, Live, Reconnecting, Offline.
- On SUBSCRIBED, show Live; on CHANNEL_ERROR, TIMED_OUT or CLOSED, show the appropriate degraded state.
- Provide a clear manual refresh control and ensure booking status remains authoritative from the database, never inferred from a toast.
- Keep notification list reads scoped to the signed-in user's RLS-protected rows.
- Add a server-side total unread count (or a separately verified count query) so the badge is not misleadingly limited to the newest 30.
- Add a safe “Open booking” action only when booking_id is present and the current user is a participant; load the booking through existing authorized queries/RPCs.
- Consider grouping repeated non-critical events while preserving audit history.

### Phase B — reliable background notifications (only after privacy/security design)
- Introduce a device-registration model with user ownership, platform, token hash/status, timestamps, and revocation; never expose provider secrets.
- Use a server-side queue/outbox and Edge Function or equivalent worker for APNs/FCM delivery. External delivery must not run synchronously in booking status transactions.
- Track delivery attempts, provider response, retry schedule, invalid-token cleanup, and idempotency. Distinguish queued, sent, failed, and read; “sent” is not “seen”.
- Request OS notification permission contextually and offer in-app alternatives when permission is denied.
- Do not include sensitive pickup/destination or identity details in lock-screen text by default.
- Add user preferences and quiet hours only after urgent safety-critical alert policy is separately designed.
- Test duplicate events, delayed delivery, offline device, expired token, sign-out/account switching, and multiple devices.

### Phase C — safety and trip-critical messaging
- Prioritize clear status changes, driver identity/vehicle confirmation, arrival, trip start/completion, cancellation, and safety case updates.
- For safety alerts, define escalation and staffed response before promising monitored emergency support.
- A push notification is not an emergency dispatch system and must never be presented as one.

## Required test matrix
- Passenger receives a driver-offer in-app record; unrelated users cannot read it.
- Passenger and assigned driver receive the correct booking status record; unrelated users cannot read either.
- Mark-as-read affects only the recipient's row and updates the unread count correctly.
- More than 30 notifications: badge count remains accurate and pagination/older history works.
- Realtime connects, disconnects, times out, reconnects, and recovers after app foregrounding; manual refresh always retrieves authoritative state.
- A notification arriving during sign-out/account switch never appears in another user's session.
- Notification insert failure behavior is tested in an isolated environment; critical booking state changes must have an intentional, documented failure policy.
- Duplicate/replayed events do not create confusing duplicate external pushes once push delivery is added.

## Release gate
No production code, schema, notification records, or Realtime settings were changed. This is a static review. Full DB/Auth/Storage backup and isolated restore remain incomplete. Do not implement push infrastructure or modify production triggers until the recovery gates, privacy policy, provider credentials, and explicit approval are in place.
