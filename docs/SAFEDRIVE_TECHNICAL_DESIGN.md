# TIMOVO SafeDrive — Technical Design and Release Gate

**Status:** Design only. Not implemented. No production database, application code, or driver workflow is changed by this document.

## Purpose

Prevent a driver from reading, typing, reviewing fare details, or accepting a new booking while the vehicle may be moving. SafeDrive must protect drivers, passengers, pedestrians, and other road users without creating pressure to interact with a phone in traffic.

## Findings from the current production implementation

A read-only review of the production schema and `index.html` found:

- `driver_presence` stores driver ID, latitude, longitude, accuracy, heading, and update time. It has no speed, motion classification, or verified parked state.
- `driver_submit_fare_offer` is a server-side `SECURITY DEFINER` RPC. It checks authenticated driver identity, approval, availability, fresh location (90 seconds), active-trip status, operating area, licence, service-city activation, and approved vehicle/document status.
- The fare-offer RPC does **not** check vehicle movement.
- The browser currently refreshes open driver requests through realtime updates and a 30-second polling fallback.
- The existing web geolocation signal is useful for presence and location, but it is not reliable proof that a vehicle is safely parked. A speed of zero, a stale GPS fix, or a missing signal must never be interpreted as proof of safety.

## Non-negotiable interaction rules

1. While moving, hide and disable booking cards, fare inputs, accept/decline controls, and free-text chat composition.
2. Do not allow voice acceptance or voice-driven fare submission while moving. Voice interaction can still distract a driver.
3. Do not show a new actionable booking notification during a trip. Queue it.
4. If a new request arrives, at most one short, non-actionable notice may say: **“A new request is waiting. Stop safely to review.”** Avoid repeated alerts.
5. Only reveal queued requests after a trusted safe-state signal has remained valid for a short stability window and the driver has explicitly opened the app. The initial target is 15 seconds of stable parked state; this value must be validated with usability and safety testing.
6. An active trip in `accepted`, `arrived`, or `in_progress` always suppresses new offers, regardless of motion state.
7. Keep emergency/SOS access available without requiring the driver to interact with booking controls.
8. If motion state is unknown, stale, contradictory, permission-denied, or the device loses connection, fail closed: keep offers hidden and do not permit a new fare offer.
9. Navigation may remain visible in a dedicated navigation experience. Do not overlay booking actions on navigation.
10. Drivers must never be encouraged to stop in a dangerous place merely to review a request.

## Required architecture

### A. Trusted movement signal

The current browser-only TIMOVO site cannot reliably establish that a driver is safely parked, especially on iOS when a tab is backgrounded or suspended. Browser GPS speed and device-motion events are supplemental signals only.

Before SafeDrive can be enabled for real dispatch, a supported native mobile implementation must provide a documented motion signal using platform capabilities (for example, iOS Core Motion and Android Activity Recognition), with explicit permission and clear privacy disclosure.

The signal contract should include:
- authenticated driver/device session;
- classified state: `moving`, `stationary`, or `unknown`;
- source/platform and confidence metadata;
- observation timestamp and server-received timestamp;
- monotonic sequence/nonce to reject replayed or out-of-order updates;
- explicit permission/availability state.

A client-provided state is not cryptographic proof. Treat it as untrusted input, validate freshness and sequence server-side, and fail closed if the signal cannot be trusted. Do not claim that GPS or a JavaScript event alone proves the vehicle is parked.

### B. Server-side enforcement

The existing `driver_submit_fare_offer` RPC must remain the authoritative gate. Before enabling SafeDrive, a reviewed migration and regression suite must extend the server-side eligibility decision so an offer is rejected unless:

- the driver's motion signal is fresh and classified safe/stationary;
- the stationary state has satisfied the stability window;
- the session/sequence is current and not replayed;
- no active trip exists;
- the existing driver, vehicle, licence, service-area, and booking checks still pass.

Unknown, missing, stale, revoked, or contradictory motion data must reject the offer. Do not weaken existing checks or bypass the RPC with direct table writes. Keep the server check atomic with offer creation to avoid a race between a state change and an offer submission.

### C. Client behavior

- Subscribe to movement changes and immediately remove/hide actionable request UI when state becomes moving or unknown.
- Queue incoming requests without opening their details.
- Suppress repeated alerts and all fare/booking action notifications while moving.
- On return to a verified safe state, require the stability window and an explicit driver action before showing queued requests.
- Re-check the latest state immediately before sending an offer; client-side UI state is never sufficient authorization.
- On tab resume, network reconnect, account switch, permission change, or device restart, start in `unknown` until a fresh signal is confirmed.
- Do not use a timer or browser visibility state as a substitute for motion detection.

### D. Privacy and retention

Collect only the movement information needed for the safety gate. Do not store continuous raw accelerometer streams. Publish a plain-language explanation of the signal, purpose, retention, access, and behavior when permission is denied. Movement state must not be repurposed for productivity scoring or punitive driver rankings without a separate transparent policy and review.

## Release gates

SafeDrive must not be marked complete or activated for production until all gates pass:

- [ ] Supported native iOS and Android motion signal implemented and permission UX reviewed.
- [ ] Server-side motion freshness, stability, replay protection, and fail-closed enforcement implemented in a migration.
- [ ] Existing `driver_submit_fare_offer` checks preserved and audited.
- [ ] Tests prove moving, unknown, stale, replayed, permission-denied, active-trip, and account-switch cases all block offers.
- [ ] Tests prove a valid stationary signal only unlocks after the stability window.
- [ ] Concurrency tests prove a movement transition cannot race with offer creation.
- [ ] Realtime and polling paths both queue requests while unsafe.
- [ ] SOS remains available and booking actions remain unavailable while moving.
- [ ] iOS/Android real-device testing covers backgrounding, screen lock, low-power mode, poor GPS, network loss, and permission revocation.
- [ ] Safety, privacy, accessibility, and Nigerian transport/legal review completed.
- [ ] Staged rollout with monitoring and a rapid disable/rollback switch completed.

## Current decision

**Do not implement a browser-only movement toggle or infer parked status from GPS speed.** The current production schema and RPC have no trusted movement state. The correct next engineering milestone is a native motion-signal prototype plus a separate reviewed server-side migration and isolated regression tests. Until those exist, the current driver offer flow must not be described as SafeDrive-protected.

## Scope boundary

This design is independent of the profile-persistence fix in PR #36. It must be developed and reviewed separately. No production release or database change is authorized by this document.
