# TIMOVO Vehicle Safety and Passenger Identification — Consolidated Implementation Blueprint
Date: 2026-12-07

## Purpose

This blueprint consolidates the vehicle onboarding, evidence storage, administrator approval, dispatch assignment and passenger identity display requirements. It is a design and implementation checklist, not an applied migration or production release.

## Non-negotiable passenger promise

After a driver accepts a passenger's booking, the passenger must be able to identify the exact vehicle assigned to that trip without needing GPS or a map.

The assigned vehicle card must show, where approved and available:
- vehicle photograph(s);
- colour;
- make and model;
- vehicle type/class;
- registration plate;
- a clear vehicle verification state.

Driver name and verification are displayed separately. Driver approval must never be presented as proof that the vehicle itself is approved.

## Current verified blockers

1. `vehicles` currently has only ID, driver ID, type, make, model, plate and creation time. No colour, photo, year/capacity, or vehicle review state.
2. `driver_offers` has no vehicle ID.
3. `bookings` has no vehicle ID or immutable passenger-facing vehicle snapshot.
4. Offer creation and acceptance do not validate a specific approved vehicle.
5. The assigned-driver details RPC selects the driver's newest vehicle rather than the exact vehicle assigned to the booking.
6. Driver availability checks for the existence of any registered vehicle, not a vehicle approved for dispatch.
7. Admin UI reviews driver documents but has no distinct vehicle approval queue.
8. Driver document storage is private, but the reviewed bucket has no server-enforced size or MIME allowlist. Driver-document upload validation is currently frontend-only.
9. Vehicle photos are not currently collected through the reviewed registration form and have no dedicated controlled storage workflow.
10. The passenger screen places the existing assigned-driver card after the map section and currently lacks colour/photo fields.

## Target architecture and implementation order

### Phase 0 — Protect existing data and recover migration provenance

- Obtain a complete database logical backup and a separate Storage object backup.
- Verify checksums and restore both into a disposable project/environment.
- Recover exact historical migration SQL or reconstruct a reviewed baseline against the live schema; do not invent migration history from migration names.
- Preserve existing accounts, listings/bookings, messages, verification records and user data.
- Keep all changes on a feature branch and a disposable staging project until tested.
- Do not merge to production or run production migrations until restore and staging gates pass.

### Phase 1 — Vehicle data model

Design a migration that adds the minimum necessary vehicle data:
- colour;
- optional year and passenger capacity where relevant;
- vehicle approval status (review-needed/pending, approved, rejected, suspended);
- reviewer ID, reviewed timestamp and rejection reason;
- passenger-display photo reference(s);
- timestamps and audit history for material changes.

Add vehicle-specific evidence records linked by vehicle ID and driver ID. Keep identity, registration and insurance evidence private. Separate passenger-facing photos from private evidence.

Legacy vehicle rows must enter a review-needed state. Never auto-approve old rows simply because the driver is approved.

### Phase 2 — Secure uploads and evidence integrity

- Create a dedicated private vehicle evidence bucket and a separate controlled passenger-photo workflow.
- Enforce allowed MIME types and size limits at storage/server level, not only in browser JavaScript.
- Validate file signatures/content, normalize image formats, generate server-controlled object names, reject path traversal and avoid overwrite.
- Bind every evidence object path to the authenticated driver and exact vehicle ID.
- Keep evidence private; issue short-lived authorized access only to admins.
- Expose only explicitly approved passenger-display photos through a controlled delivery mechanism.
- Handle partial failures and orphan cleanup with retryable records and monitoring.
- Do not store permanent public URLs for private evidence.

### Phase 3 — Vehicle-specific admin review

- Add a separate vehicle review queue to the admin dashboard.
- Admin authorization must be enforced server-side, not merely by hiding frontend controls.
- Review plate, colour, make/model/type, photos, registration and insurance evidence.
- Record reviewer, timestamp, decision and reason.
- Any material change to plate, colour, make/model, registration evidence or display photo suspends approval and requires review.
- Driver users must never be able to write approval/reviewer fields directly.
- Keep an auditable history of decisions and changes.

### Phase 4 — Bind exact vehicle to offer and booking

- Add a vehicle reference to each driver offer.
- Driver selects a vehicle they own/control from their eligible registered vehicles.
- Offer creation validates that the selected vehicle belongs to the driver, is approved, is eligible for the booking's requested service class and is not blocked by an active conflicting assignment.
- At passenger acceptance, transactionally lock and revalidate booking, driver, offer and vehicle in a consistent lock order.
- Persist the exact selected vehicle ID on the booking.
- Preserve the accepted offer's vehicle reference for audit.
- Availability and dispatch must require at least one currently approved eligible vehicle.
- Prevent material edits or deletion while a vehicle is bound to an active trip.
- Vehicle substitution must be a controlled transaction with an audit record and passenger notification/confirmation before pickup.

### Phase 5 — Passenger identity RPC and UI

- Change the booking-owner-checked RPC to join through the booking's exact vehicle ID.
- Never select the latest vehicle by timestamp.
- Return only passenger-safe fields: approved photo reference, colour, make/model, type and plate, plus separately verified driver identity.
- Do not expose private evidence paths, internal review notes, or administrative metadata.
- Render the vehicle card first for accepted, arrived and in-progress trips, before map/location content.
- The card must remain visible when GPS permission is denied, no location row exists, the map provider fails, or location is stale.
- If the exact vehicle is unavailable or cannot be verified, display a clear safety warning and do not substitute another vehicle.

### Phase 6 — Tests and staged rollout

Required automated/database tests:
- cross-driver vehicle IDs are rejected;
- unapproved/rejected/suspended vehicles cannot be offered or accepted;
- driver approval does not imply vehicle approval;
- concurrent acceptance and vehicle edit cannot bypass approval;
- accepted booking retains the exact vehicle if another vehicle is registered later;
- only the booking owner can retrieve assigned vehicle details;
- material identity changes suspend approval;
- vehicle replacement requires passenger confirmation;
- storage policies prevent cross-user reads/writes and public evidence access;
- passenger identity card renders without GPS or map availability.

Required device tests:
- iPhone Safari and Android Chrome;
- slow/interrupted mobile network;
- denied location permission;
- stale/missing location;
- signed image expiry and refresh;
- small screens and accessibility.

Roll out only after staging tests, security review, backup/restore rehearsal and operational support readiness.

## Launch and cost constraints

- No paid service is required to write or review this blueprint.
- Do not add paid TURN, paid image services, or paid monitoring as part of this work without explicit budget approval.
- Existing free-tier limitations must be stated honestly; STUN-only calling may not connect on every carrier/network.
- Do not activate cities or claim service availability without verified local drivers, approved vehicles, support and safety procedures.
- Launch remains the final step, after all critical safeguards and real-device tests pass.

## Completion status

**BLUEPRINT ONLY — NOT IMPLEMENTED.** No production schema, storage bucket, RLS policy, RPC, admin UI or passenger UI was changed by this document.
