# TIMOVO booking lifecycle — communication shutdown and driver availability safeguards

**Status:** verified production-schema findings and implementation contract; design only.
**Review date:** 2026-12-07
**Branch:** `feature/timovo-live-trip-map`
**No production changes:** this review used read-only SQL. No booking, driver, location, payment, function, or policy was changed.

## 1. Verified live database behavior

### Booking transitions

The current live functions use row locks and authenticated ownership checks:

- `driver_update_trip_status` locks the booking and enforces `accepted -> arrived -> in_progress -> completed`.
- `customer_cancel_assigned_booking` locks the booking and permits the customer to cancel their own assigned trip only while `accepted` or `arrived`.
- `driver_cancel_assigned_booking` locks the booking and permits the assigned driver to cancel only while `accepted` or `arrived`.
- Cancellation requires a trimmed reason between 5 and 300 characters and rejects pending driver offers.
- All three functions use a transaction-local `timovo.accept_offer` setting to pass the booking-protection trigger.

### Existing location cleanup

The live `bookings` table has an `AFTER UPDATE OF status` trigger named `trg_clear_completed_trip_location`. Its function `clear_completed_trip_location()` deletes the matching `driver_locations` row whenever the new status is not one of `accepted`, `arrived`, or `in_progress`.

This is a useful server-side safeguard: the stored last-known location is removed on completion/cancellation even if a browser tab remains open. The client still needs to stop its geolocation watch and must treat failed location writes as a hard stop. The trigger does not itself stop a browser sensor or WebRTC peer connection.

### Existing notifications

A booking status trigger sends customer and assigned-driver notifications for accepted, arrived, in-progress, completed and cancelled states.

### Driver availability

The live `drivers` table has `is_available`, but no separate explicit offline-preference or availability-intent field. Trip acceptance sets availability false. Completion and cancellation do not automatically set it true.

**Do not auto-set `is_available=true` on trip close.** Without a separately stored driver intent, the server cannot distinguish “was online and should be offered another trip” from “wants to remain offline.” An unconditional update could put a driver online against their wishes.

## 2. Required communication shutdown contract

When a booking transitions to `completed` or `cancelled`:

1. The database remains the authority: every call-control and signaling operation must re-read the booking and reject closed states.
2. Any future call state for that booking must be transitioned to `ended` (or invalidated) within the same transaction or through a reliable idempotent close handler.
3. No new call may be created or accepted after closure, even if a client has a stale UI or an old Realtime subscription.
4. Private signaling authorization must reject the closed booking immediately; it must not depend only on a browser receiving a notification.
5. Both clients must stop local microphone/camera tracks, close peer connections, remove call channels and clear call UI on a terminal booking event, sign-out, or authorization error.
6. Voice-note upload, playback URL creation and deletion must independently check active booking participation. A stale signed URL should be short-lived; do not rely on UI hiding to protect an object.
7. The existing `clear_completed_trip_location` trigger remains in place. The driver client must also clear its `watchPosition` handle on terminal booking state, sign-out, page teardown and explicit Stop sharing.
8. Passenger UI must clear its map marker when the location row is deleted and must not retain stale coordinates in local state after the booking closes.

A Realtime event is a UI accelerator, not the security boundary. If the event is missed, server-side authorization still rejects the request.

## 3. Call close integration design

When the future `trip_calls` table exists, add a small internal close operation that:
- takes a booking UUID and terminal status;
- locks the booking first, then the live call row in a consistent lock order;
- ends only `ringing` or `accepted` calls for that booking;
- sets `ended_at` once and records a server-generated end reason such as `booking_completed` or `booking_cancelled`;
- is idempotent when called repeatedly;
- is not executable by arbitrary authenticated clients;
- does not expose signaling payloads or media to notification records.

Integrate it into the existing completion and cancellation transactions only after the call schema is deployed and tested. Do not create a placeholder trigger against a table that does not yet exist. The booking-close path must remain reliable even if Realtime delivery is unavailable.

If transactional integration is not possible for the selected architecture, use a durable outbox/queue pattern and ensure all call APIs fail closed by checking booking status synchronously. A best-effort browser event alone is insufficient.

## 4. Driver availability: safe future design

Do not silently bring a driver online after a trip. Before automating availability, introduce a distinct server-controlled intent such as `wants_to_receive_trips` or `availability_preference`, updated only through the driver's explicit online/offline action.

Then define effective availability as all of:
- driver explicitly wants to receive trips;
- driver verification is approved;
- at least one eligible, approved vehicle is available;
- required vehicle arrangement and operating city are valid and active;
- no other accepted/arrived/in-progress booking exists;
- account is not suspended or otherwise restricted.

A single server-side recomputation function should derive effective availability after a trip closes and after relevant eligibility changes. The UI should say “Trip completed — go online when ready” until the driver explicitly chooses online. This avoids accidental dispatch and respects offline intent.

The existing vehicle-approval gap must be fixed before this recomputation can safely make a driver available: current vehicle rows do not have their own approval lifecycle.

## 5. Test matrix before implementation

### Terminal booking and communications
- Complete a trip while both clients are connected: call ends, mic/camera tracks stop, channels are removed, location row disappears.
- Cancel before trip start as passenger and as driver: same cleanup occurs.
- Race call creation against completion/cancellation: no call remains ringing or accepted after the terminal transaction commits.
- Race accept against cancellation: one transaction wins; the losing operation returns a safe conflict.
- Disconnect Realtime before completion: subsequent call, signaling, voice-note and location operations are still denied by server checks.
- Keep an old browser tab open after closure: no new media or location write can succeed.
- Sign out during a call or recording: all local tracks and temporary media resources are released.
- Confirm a third account cannot inspect call state, private media metadata or signaling.

### Driver availability
- Driver who explicitly went offline before trip acceptance stays offline after close.
- Driver who opted to remain available is not re-enabled unless all eligibility checks pass.
- Driver with another active booking is never made available.
- Driver with unapproved/missing vehicle is never made available.
- Cancelled/completed trip cannot be used to publish location or create a call.

### Regression
- Existing booking transitions, customer/driver notifications, text chat, location cleanup, fare agreement, payment state and cancellation authorization remain unchanged.
- Verify row-lock order and deadlock behavior under concurrent status changes and call transitions.

## 6. Release gates

- Keep voice notes and voice/video calls disabled until their tables, private Storage and private signaling authorization are implemented and audited.
- Back up the database and private Storage and complete a restore rehearsal before schema changes.
- Test on real iPhone Safari and Android Chrome devices, including poor mobile networks and page suspension.
- Do not enable live payments or public launch based on this document; the separate pre-launch NO-GO items remain open.

**Decision:** current database already deletes stored trip location when a booking closes. Voice/video shutdown must be built into future server-authoritative call APIs. Driver auto-online must remain disabled until explicit availability intent and vehicle approval are implemented.
