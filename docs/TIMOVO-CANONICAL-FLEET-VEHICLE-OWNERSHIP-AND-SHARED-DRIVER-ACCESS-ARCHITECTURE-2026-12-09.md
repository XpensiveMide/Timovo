# TIMOVO Canonical Fleet Vehicle Ownership and Shared Driver Access Architecture

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Product/data architecture proposal only — not implemented  
**Purpose:** Define one physical vehicle record that can be controlled by an owner/fleet and safely authorized for one or more TIMOVO drivers without duplicating vehicle identity.

## 1. Architecture decision

TIMOVO should distinguish four separate concepts:

1. **Person or business account** — who owns or controls a vehicle.
2. **Physical vehicle asset** — the one real-world vehicle, with one canonical identity.
3. **Driver access authorization** — which driver is permitted to operate that vehicle, for what services, locations and dates.
4. **Trip assignment** — which exact vehicle and driver are assigned to one booking at a particular time.

A driver account must not be treated as the owner of the physical vehicle merely because that driver first registered it.

**Recommended model:** one canonical vehicle asset record per physical vehicle, plus multiple controlled driver-access records. A vehicle may have multiple authorized drivers over time, but it must not be dispatched to two drivers for conflicting active work. Each booking binds one driver and one canonical vehicle asset.

This resolves the current global duplicate-plate problem without weakening identity controls or creating duplicate vehicle records for every fleet driver.

## 2. Why not simply remove the unique plate constraint?

The live schema currently has a global unique constraint on `vehicles.plate_number`. Removing it or changing it to unique-per-driver would permit multiple records for the same physical vehicle. That creates:
- conflicting approval states for the same asset;
- inconsistent colour, make/model or document records;
- duplicate inspection and insurance work;
- unclear ownership and authorization;
- ability to evade suspension by registering the same vehicle under another driver;
- uncertainty about which record is shown to a passenger or attached to a trip.

The correct objective is **shared authorization, not duplicated identity**.

## 3. Proposed logical entities

Names below are logical design names. Exact SQL names and keys must be reconciled against the restored development database before migration.

### A. Owner/provider account

A fleet owner/provider may be an individual or a registered business. Keep this separate from a driver profile.

Logical fields:
- owner/provider ID;
- account type: individual or organization;
- linked TIMOVO user ID where applicable;
- legal/business display name;
- verified contact channel;
- verification status;
- authorized representative(s);
- agreement status and effective dates;
- created/updated timestamps.

Do not assume every owner must become a driver. A fleet administrator may manage assets without being permitted to drive.

### B. Canonical vehicle asset

One row represents one physical vehicle.

Logical fields:
- vehicle asset ID;
- owner/provider ID;
- registration jurisdiction/country;
- normalized plate identifier and original display plate;
- make, model, year, category/type, colour;
- seating/passenger capacity and cargo capacity where relevant;
- chassis/VIN identifier stored with strict access controls where lawfully required;
- exterior photo references;
- asset status: draft, pending_review, approved, rejected, suspended, expired, retired;
- current revision/version;
- reviewer and timestamps held in protected fields;
- registration, inspection and insurance compliance state/expiry references;
- created/updated timestamps.

A canonical asset must not be approved merely because its owner/provider account is verified.

### C. Driver-to-vehicle access authorization

A separate relationship row grants a particular driver access to a canonical asset.

Logical fields:
- access ID;
- vehicle asset ID;
- driver profile ID;
- grantor/owner/provider ID;
- authorization type: owner-driver, private partner, rental, lease, fleet employment/contract;
- permission status: pending, active, revoked, expired, suspended;
- effective-from and effective-until;
- permitted cities/operating areas;
- permitted service categories;
- permitted operating windows or restrictions where applicable;
- supporting agreement/evidence reference;
- approval actor, review timestamp and reason;
- created/updated timestamps.

One physical vehicle can have multiple authorization rows for different drivers. Each authorization is separately reviewed. Driver verification does not automatically authorize every vehicle, and vehicle approval does not automatically authorize every driver.

### D. Vehicle review and authorization audit

Keep append-only audit events for:
- vehicle identity submission and revision;
- approval/rejection/suspension/reinstatement/expiry/retirement;
- driver access grant, amendment, revocation and expiry;
- evidence replacement;
- owner/provider change;
- incident-related restriction.

Every event should include actor, timestamp, target object, previous/new state, reason, and relevant revision. Drivers must not update or delete review/audit history.

### E. Booking assignment

A booking references the canonical vehicle asset and exact driver-access authorization used for the trip.

Logical assignment snapshot:
- booking ID;
- driver ID;
- vehicle asset ID;
- access authorization ID;
- vehicle identity revision;
- passenger-visible identity snapshot;
- assigned time and assigning actor/source;
- superseded/replaced time and reason;
- passenger approval state and revision.

Historical assignment must remain stable even if the vehicle later changes owner, is retired, or is edited.

## 4. Eligibility rules

A driver may offer on or accept a booking only if all are true at the authoritative database transition:
- driver account is approved and not suspended;
- driver is available;
- vehicle asset is approved and not expired/suspended/retired;
- driver has an active, unexpired authorization for that vehicle;
- authorization allows the requested city and service category;
- the vehicle is eligible for the requested service and any explicit booking vehicle requirement;
- required registration, roadworthiness and commercial-use insurance evidence is current;
- vehicle is not blocked by a defect, incident hold or conflicting active use;
- the asset/authorization revision being checked is the same one bound to the booking.

Going online should be service-aware. A driver with an approved motorcycle but no approved passenger car may be eligible for a supported motorcycle service, but must not be shown as eligible for a car-only service.

### One vehicle, one active operating driver

Default rule for the initial Nigerian pilot:
- a physical vehicle may have several active authorization records, but only one driver may hold the live operational lock at a time;
- an accepted booking reserves the asset for that driver/booking according to dispatch policy;
- the lock is released only after completion/cancellation and any required safety hold;
- two drivers cannot accept separate overlapping trips with the same vehicle;
- a driver cannot create a second conflicting assignment using another device/session.

A later fleet scheduling system may support shift handover, but handover must be explicit, time-bound and blocked while the vehicle has an active trip or unresolved incident.

## 5. Plate normalization and duplicate handling

Do not use a bare global unique constraint on the raw display string as the final identity rule.

Recommended approach:
- store registration country/jurisdiction;
- preserve the original display value for display and evidence matching;
- compute a normalized matching value server-side (case folded; spaces and permitted punctuation normalized according to the jurisdiction's registration format);
- apply uniqueness to jurisdiction + normalized plate for active canonical vehicle assets;
- do not let the client choose the normalized value;
- keep retired/archived identity history so the same plate can be handled if officially reissued;
- route suspicious matches to human review instead of automatically declaring fraud.

A matching plate is a strong duplicate signal, not conclusive proof of fraud. The reviewer should compare vehicle identity evidence and registration jurisdiction. Never silently merge two asset records or overwrite an existing owner's data.

## 6. Ownership and authorization scenarios

| Scenario | Canonical asset owner | Driver access |
|---|---|---|
| Driver-owned car | Driver/person owner account | Owner-driver authorization |
| Family/partner car | Actual owner | Named driver authorization with explicit permission |
| Rental vehicle | Rental provider | Time-limited rental authorization covering commercial use |
| Fleet vehicle | Fleet business | One or more individually approved driver authorizations |
| TIMOVO-owned/leased fleet (future) | TIMOVO legal entity | Contracted driver authorization |

A family relationship, verbal promise, uploaded agreement or owner account alone is not enough. The exact vehicle, named driver, permitted service, operating period and commercial-use conditions must be established.

## 7. Migration from today's schema without breaking the app

Current state:
- `public.vehicles` is driver-owned by row (`driver_id` is NOT NULL).
- vehicle fields are limited to type, make, model, plate and created_at.
- the plate column has a global unique constraint.
- current UI and several RPCs expect the existing table shape.
- `bookings` and `driver_offers` do not contain vehicle IDs.

Do not rename/drop the current table, remove its unique constraint, or change `driver_id` semantics in one live step.

### Staged compatibility plan

**Stage 0 — Freeze and baseline**
- Back up database, Auth and Storage objects and prove a restore.
- Capture schema, constraints, policies, grants, triggers, functions, migration ledger and current data counts.
- Build only in a disposable restored environment.

**Stage 1 — Additive canonical model**
- Add owner/provider, canonical asset, driver-access authorization and audit entities.
- Keep current `vehicles` table and current frontend paths functioning.
- Map each existing vehicle row to a provisional canonical asset.
- Preserve original IDs and provenance; do not invent owners or mark assets approved.
- Mark migrated assets as requiring review unless authoritative existing evidence supports approval.

**Stage 2 — Compatibility bridge**
- Introduce a controlled mapping between legacy vehicle rows and canonical assets.
- New submissions create/maintain a canonical asset and an authorization relationship through a guarded workflow.
- Existing app reads continue to work through a compatibility view/RPC or a carefully staged dual-read path.
- Do not allow clients to write canonical review/owner fields directly.
- Verify that every old frontend and RPC caller still receives the expected response shape.

**Stage 3 — Booking and offer binding**
- Add nullable booking vehicle and authorization references.
- Keep historical bookings NULL; never infer the latest vehicle.
- New offers/acceptance select a currently eligible asset and authorization.
- At acceptance, lock booking, driver, asset and authorization in a documented global order; revalidate all gates; bind them atomically.
- Define treatment of pre-existing pending offers: revalidate on acceptance or expire/reject them with a clear message.

**Stage 4 — Passenger consent and trip start**
- Show the booking-bound vehicle's type, make/model, colour, plate and approved exterior photo.
- Passenger approval applies to the exact asset revision and driver/booking assignment.
- A vehicle/driver/identity revision change supersedes consent and requires a new decision.
- Database trip-start transition rejects absent, stale or rejected approval.

**Stage 5 — Legacy retirement**
- Only after every frontend, Edge Function, admin workflow and external client has migrated, consider removing legacy write paths and old constraints.
- Keep a documented rollback path and historical mapping.
- Never delete legacy data until backup/restore and retention requirements are satisfied.

## 8. Security and privacy boundaries

- Owner/provider may manage only assets they own/control and access grants they are authorized to issue.
- Driver may view only their own access grants and relevant assigned vehicle details.
- Driver may submit vehicle identity changes but cannot write approval state, reviewer fields, owner verification or audit events.
- A driver cannot grant themselves access to another person's vehicle.
- Owner cannot bypass driver licensing/identity approval or vehicle service inspection.
- Passenger can see only the current assigned vehicle's passenger-safe details for their own booking.
- Passenger must not receive VIN/chassis, registration/insurance documents, owner private address, owner phone or internal review notes.
- Private evidence stays in private Storage with narrowly scoped, short-lived access.
- Admin actions require explicit admin membership checks and audit events.
- Service-role credentials remain server-side only.
- All public RPCs must enforce caller identity/authorization, fixed search path and narrowly defined arguments.
- RLS, grants and function EXECUTE permissions must be tested independently; frontend hiding is not authorization.

## 9. Concurrency and lifecycle cases

Must be tested:
1. Two drivers attempt to reserve the same vehicle at once; only one succeeds.
2. Owner revokes permission while a booking is pending; acceptance fails.
3. Owner revokes permission during an active trip; trip is not silently deleted or reassigned; operations safety workflow is invoked.
4. Vehicle expires or is suspended between offer and acceptance; acceptance fails.
5. Vehicle identity changes after passenger approval; old approval becomes stale.
6. Vehicle becomes unavailable while passenger is reviewing; approval/acceptance checks current revision.
7. Driver account is suspended after offer creation; acceptance fails.
8. Two devices for the same driver attempt overlapping vehicle assignments; one transaction wins.
9. Fleet owner changes representative; historical grants and audit actors remain attributable.
10. Authorization expires at the boundary time; server time determines eligibility.
11. Duplicate plate submitted with different spacing/case; normalization catches the match.
12. Plate is reissued or corrected with valid evidence; reviewer-controlled lifecycle preserves history.
13. Owner account is disabled; no new access grants/assignments, but historical trips remain readable.
14. A vehicle is retired; no new trips, historical records remain.

## 10. Operational and commercial rules

Before launch, publish clear agreements covering:
- who pays for fuel, charging, servicing, tyres and repairs;
- owner/driver revenue split or rental fee and payment schedule;
- deposit and damage assessment, if any;
- insurance and excess responsibilities;
- permitted operating hours and areas;
- custody, keys and vehicle handover;
- breakdown, accident, theft and roadside assistance;
- fines, tolls, parking and traffic violations;
- cancellation, withdrawal, suspension and dispute resolution;
- data collection, photographs, telematics and retention;
- termination and return of vehicle.

TIMOVO must not advertise guaranteed vehicle access, earnings, insurance coverage or fleet partnerships before agreements, supply and operating capability are real.

## 11. Release gates

No production migration until all are true:
- full database + Auth + Storage object backup and successful restore;
- explicit approval for any paid development environment;
- exact migration owner and role/default ACL behavior verified;
- current 39 hosted migration sources reconciled against the restored schema;
- all current frontend/RPC/Edge Function callers inventoried;
- RLS, column privileges, function EXECUTE, Storage and signed URL tests pass;
- fleet/owner legal agreements reviewed for the launch jurisdiction;
- vehicle/driver eligibility and booking binding tests pass;
- race/concurrency and rollback tests pass;
- passenger approval and trip-start enforcement pass;
- no existing account, vehicle, booking, payment or message data is lost;
- separate explicit production release authorization is obtained.

## 12. Explicit non-actions

This document does not:
- create owner/fleet tables;
- modify the existing vehicles table or unique constraint;
- approve any vehicle, driver or fleet;
- create a rental/partner marketplace or legal agreement;
- change bookings, offers, RLS, grants, functions or Storage;
- change the frontend;
- create a paid Supabase project/branch;
- deploy to preview or production.

It is an architecture decision proposal for the isolated implementation phase.

## Related documents

- [Fleet owner, vehicle partner and driver access programme](TIMOVO-FLEET-OWNER-VEHICLE-PARTNER-AND-DRIVER-ACCESS-PROGRAMME-2026-12-09.md)
- [Vehicle registration, verification and fleet eligibility](TIMOVO-VEHICLE-REGISTRATION-VERIFICATION-AND-FLEET-ELIGIBILITY-SPECIFICATION-2026-12-09.md)
- [Vehicle schema, RLS and migration dependency inventory](TIMOVO-VEHICLE-ELIGIBILITY-SCHEMA-RLS-AND-MIGRATION-DEPENDENCY-INVENTORY-2026-12-09.md)
- [Vehicle eligibility implementation package and migration build contract](TIMOVO-VEHICLE-ELIGIBILITY-IMPLEMENTATION-PACKAGE-AND-MIGRATION-BUILD-CONTRACT-2026-12-09.md)
