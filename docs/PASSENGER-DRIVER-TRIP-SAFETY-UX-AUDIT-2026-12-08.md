# Passenger and Driver Trip-Screen Safety UX Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend review; no application changes made.

## Executive summary

The current frontend already exposes useful trip actions: passenger/driver cancellation before trip start, driver arrival/start/completion controls, emergency dialler access, trip chat, and safety-report submission. However, the UI currently overstates safety-team notification, lacks a visible offline/reconnect state, does not offer an in-progress safety exit, and displays incomplete vehicle identity. These are launch blockers because users need accurate information during stressful situations.

## Evidence reviewed

Read-only review of `index.html` on the feature branch (file length 94,797 characters at inspection). Relevant code includes:
- `renderAssignedDriverIdentity`
- `addTripSafetyReport`
- `addEmergencyAssistance`
- `requestCancellationReason`
- passenger `loadBookings` and cancellation controls
- driver `loadDriverActiveTrips`, cancellation controls and `driver_update_trip_status` UI
- driver vehicle registration form

No user account rows, messages, or private documents were accessed. No frontend, database or deployment changes were made.

## Confirmed strengths

1. Passenger and driver cancellation actions ask for a reason and call role-specific RPCs.
2. The driver UI follows the server-side trip progression: accepted -> arrived -> in_progress -> completed.
3. Trip chat has an accessible live-region message list and bounded message input.
4. Safety report submission calls a server RPC with a category and bounded description.
5. Emergency assistance clearly states that the 112 link opens the phone dialler and TIMOVO does not itself contact emergency services or dispatch responders.
6. Driver active-trip loading checks active booking states and removes stale location rows belonging to that driver.
7. Vehicle registration currently asks for type, make, model and plate number.

## Launch-blocking UX gaps

### 1. Safety report success message is misleading
After `submit_trip_safety_report` succeeds, the UI says: “Report received ... TIMOVO's team has been notified.” The database function only inserts a report and returns an ID. No evidence of a staffed alert delivery, acknowledgement or responder workflow is present in the inspected code. Replace this wording with “Your report has been recorded. Reference: … If you are in immediate danger, call 112. TIMOVO support acknowledgement is not yet confirmed.” Only show “team notified” or “acknowledged” after a verifiable delivery/acknowledgement state exists.

### 2. No safety exit during an active trip
The UI includes an emergency dialler and a report form, but no dedicated “I need to end this trip safely” flow for an incident during `in_progress`. Do not implement this as ordinary cancellation. It needs the separate server-side safety-exit process, safe-location guidance, evidence preservation, staffed escalation and a controlled trip terminal state.

### 3. No visible network state or reconnect recovery
The inspected frontend has no `navigator.onLine` handling and no reconnect handler. There is no clear offline banner, queued-action indicator, retry state or explicit refresh-from-server recovery after a connection returns. Add a persistent “You're offline — trip updates may be delayed” notice, disable non-safe writes while offline, preserve unsent text locally only if privacy rules permit, and re-fetch authoritative booking state after reconnect. Never optimistically mark arrival, trip start, completion, cancellation, or payment success while disconnected.

### 4. Passenger vehicle identity is incomplete
`renderAssignedDriverIdentity` currently shows driver name and make/model/type plus plate. It does not display colour. The RPC uses the driver's latest vehicle rather than a vehicle ID bound to the booking. The vehicle form does not collect colour. Do not claim the vehicle is trip-verified until a specific approved vehicle is attached to the booking and the returned identity matches that immutable assignment.

### 5. Cancellation copy implies notification without delivery proof
Passenger and driver cancellation success messages say the other party “has been notified.” The RPCs update booking and offer records; the inspected code does not establish verified push/SMS/email delivery or recipient acknowledgement. Use truthful wording such as “Cancellation recorded. The other participant may need to refresh to see the update” until reliable notification delivery is implemented.

### 6. No clear reassignment consent UI
No passenger consent screen for a replacement driver and replacement vehicle was identified in the inspected sections. Reassignment must be a proposal showing the new driver's identity and exact approved vehicle; passenger must explicitly accept before it becomes the active assignment.

### 7. No completion confirmation / dispute handoff
The driver can mark a trip completed directly. Add a clear completion receipt state with fare, timestamps and the option for each party to report a dispute. Do not let a passenger's lack of immediate response silently reverse a valid server-side completion, but preserve a review path for contested completion.

### 8. Vehicle registration lacks colour and explicit review status
The form currently collects vehicle type, make, model and plate number only. It does not ask for colour or explain the per-vehicle approval lifecycle. Once vehicle-level review is implemented, show Pending review / Approved / Rejected / Suspended and a clear reason/appeal path. Any plate, colour, make, model or registration-document change should invalidate approval pending review.

## Recommended user-facing status vocabulary

Use consistent, truthful labels:
- Booking requested
- Driver offers received
- Driver and vehicle assigned — awaiting pickup
- Driver has arrived
- Trip in progress
- Trip completed
- Cancellation recorded
- Safety report recorded — acknowledgement pending
- Reassignment proposed — passenger approval required
- Offline — updates may be delayed
- Reconnected — refreshing trip status

Do not use “notified”, “responding”, “verified”, “paid”, or “refunded” unless the corresponding state is verified by the server/provider.

## Acceptance tests

1. Safety report insert succeeds while no alert service exists: UI says recorded, not team notified.
2. Offline during accepted trip: persistent banner appears; no status action is optimistically completed.
3. Reconnect: client re-fetches booking, offer, payment and active vehicle state; duplicate actions are not submitted.
4. Driver completes trip: server state is reloaded; receipt displays authoritative fare and timestamps.
5. Cancellation succeeds: UI says recorded; no unsupported delivery claim.
6. Safety exit during in_progress: ordinary cancel is unavailable; dedicated safe-exit flow appears.
7. Passenger sees exact assigned vehicle type, make, model, colour and plate from immutable booking assignment.
8. Replacement driver/vehicle: new identity is shown and passenger consent is required before assignment changes.
9. Driver vehicle edit: UI shows pending review and driver cannot offer/accept trips with the unapproved vehicle.
10. Screen reader announces state changes; actions have clear disabled/loading/error states.
11. App hidden/reopened: fetch authoritative active trip; never assume old client state is current.
12. Stale location: show “Location last updated …” and do not imply live tracking when data is stale.

## Priority order

P0 before public dispatch:
- remove unsupported “team notified” and “other party notified” claims;
- add explicit offline/reconnect handling and server-state refresh;
- bind and display exact approved vehicle identity;
- enforce one-active-trip database invariant;
- provide in-progress safety exit and audited reassignment design.

P1 before broad rollout:
- completion receipt and dispute workflow;
- accessible status announcements;
- clearer notification delivery/acknowledgement states;
- vehicle review status and change invalidation UI.

## Release gate

NO-GO for public dispatch until P0 items are implemented, tested on a restored staging copy, and staffed safety escalation is operational. This audit is documentation only; no source code or production resources were modified.
