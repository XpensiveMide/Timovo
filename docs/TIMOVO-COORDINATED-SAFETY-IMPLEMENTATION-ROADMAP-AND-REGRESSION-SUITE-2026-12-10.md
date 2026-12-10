# TIMOVO Coordinated Safety Implementation Roadmap — 2026-12-10

## Purpose
Combine the verified vehicle-assignment, passenger-consent, trip-start and live-location findings into one dependency-ordered engineering plan. This roadmap is for the existing TIMOVO product, not a separate app or replacement platform.

**Status: planning and review only. No database migration or application code is authorized by this document.**

## Current baseline that must be preserved
- Passenger creates an authenticated booking; `bookings.customer_id` is required and the database trigger derives/checks the authenticated user. Do not weaken this to enable guest booking.
- Driver proposes a fare through `driver_offers`; passenger accepts. Keep `customer_offer = null` and do not introduce passenger bidding.
- Current offer acceptance locks the booking and driver, rechecks approved driver/availability/city, assigns one driver and rejects competing offers.
- Current assigned-driver RPC returns driver identity and selects the latest vehicle by creation time; it does not bind a vehicle to the booking.
- Current trip status RPC enforces the driver lifecycle but does not enforce vehicle evidence or passenger vehicle approval.
- Current location table has one point per booking, with RLS and a trigger checking authenticated driver, approved driver and active assignment. It overwrites `updated_at` server-side and booking terminal transitions delete the point.
- Current location freshness is not server-enforced; the browser labels points older than 30 seconds as delayed. Tracking is foreground/browser-dependent, not guaranteed background tracking.

## Release gates before any implementation
1. **Recovery gate:** create and verify a complete backup and restore. Database metadata alone is not a full backup; separately account for Auth, Storage object bytes, Edge Function source/configuration and secret names.
2. **Isolation gate:** provide a non-production Supabase project/branch. The connected project currently has no development branches. Do not create a paid branch until the user explicitly approves the cost.
3. **Product decision gate:** resolve the open decisions below before finalizing constraints or UI wording.
4. **Security gate:** independently review RLS, grants, function ownership, `SECURITY DEFINER` use, empty search paths and identity derivation.
5. **Test gate:** complete the isolated forward, regression, concurrency, rollback and re-forward tests.
6. **Release gate:** explicit authorization for production database changes and separately for deployment.

## Dependency-ordered implementation plan

### Phase 0 — Recovery and test environment
Deliverables:
- Backup inventory and checksum/size manifest.
- Secure Auth recovery/export plan.
- Storage object copy and object-count verification.
- Edge Function source/config inventory; secret values remain in approved secret storage.
- Successful restore to an isolated target with Auth, Storage, booking and payment smoke tests.

Exit criteria: a restore is demonstrated, not merely a backup file uploaded.

### Phase 1 — Vehicle eligibility and evidence
Build vehicle-level evidence records linked to a specific vehicle, not just to a driver. Include document type, private storage object path, review status, reviewer/audit timestamps and expiry/revocation fields where applicable.

Enforce:
- A vehicle belongs to the offering driver.
- Required evidence is approved and current.
- Pending, rejected, expired or revoked vehicles cannot be offered/assigned.
- Private evidence never appears in passenger-facing RPC output.
- A driver with multiple vehicles must explicitly select the vehicle for the offer; never silently select the newest vehicle.

Exit criteria: positive and negative eligibility tests pass, including cross-driver vehicle IDs and expired evidence.

### Phase 2 — Booking-bound vehicle assignment
Extend offer/assignment atomically:
1. Lock pending booking and driver.
2. Lock the selected vehicle.
3. Recheck driver, city, availability, vehicle ownership and current evidence.
4. Bind the exact vehicle ID and assignment revision to the booking.
5. Snapshot only safe vehicle facts needed to show the assigned vehicle.
6. Accept exactly one offer and reject competing offers.
7. Create passenger approval state as pending.

Use additive nullable structures first. Do not drop/rename current fields. Existing assigned bookings without a vehicle binding require an explicit legacy policy; never infer or backfill the latest vehicle as if it had been agreed.

Exit criteria: concurrent acceptance tests prove only one driver and one exact vehicle can win; legacy rows follow an approved support policy.

### Phase 3 — Passenger approval and server-side trip-start gate
Passenger sees driver and exact booking-bound vehicle facts: vehicle type/make/model/colour/plate and approved vehicle photo if available. Do not show private evidence.

Passenger approval/decline RPC:
- derives passenger identity from `auth.uid()`;
- verifies booking ownership and current assignment revision;
- records server timestamp and decision;
- is safe under duplicate/replayed requests;
- cannot approve another passenger's booking.

Driver may report arrival while approval is pending, but arrival is not consent. The database trip-status transition to `in_progress` must reject unless the current exact vehicle revision is approved by that booking's passenger. UI disabling is supplementary; backend enforcement is mandatory.

Vehicle replacement creates a new assignment revision and invalidates old approval. Revocation/expiry before start blocks the start and enters a documented reassignment/support path. If a trip is already in progress, preserve safe trip access and use a human safety escalation path rather than abruptly removing the passenger's access.

Exit criteria: direct RPC bypass, stale approval, swap-after-approval, decline, replay and cross-user tests all fail safely.

### Phase 4 — Location integrity and freshness
Preserve existing ownership and active-assignment checks. Add server-side numeric validation:
- latitude: -90 through 90;
- longitude: -180 through 180;
- accuracy and speed: non-negative when supplied;
- heading: use one documented convention, e.g. 0 inclusive to less than 360, when supplied.

Do not claim these checks prove GPS authenticity; they only reject malformed telemetry.

Add a passenger-safe freshness-aware read contract. Return an explicit state and server `last_seen_at`; do not label an old point as live. The exact freshness threshold must be a product/operations decision, not assumed from the current frontend's 30-second warning.

Suggested UI states:
- not shared;
- waiting for first update;
- updating (recent server timestamp);
- last update stale;
- permission denied;
- temporarily unavailable;
- sharing stopped.

Keep the existing terminal-status cleanup. A future lease or scheduled retention job must be bounded, observable, idempotent and must not delete a point for a genuinely active trip. Browser tracking remains foreground-dependent unless a separately supported native/background design is built and tested.

Exit criteria: range-boundary tests, cross-user privacy tests, stale-point tests, browser lifecycle tests and cleanup tests pass.

### Phase 5 — Frontend integration and operational readiness
- Passenger booking card shows the exact assigned vehicle and approval action before trip start.
- Driver view shows whether passenger approval is pending/approved/declined and does not offer a misleading start action.
- Replacement flow clearly explains that the passenger must approve the new vehicle.
- Location panel always distinguishes recent updates from last-known/stale positions.
- Add support escalation for declined vehicle, evidence expiry, vehicle swap, driver offline and location unavailable.
- Keep emergency messaging honest: the current emergency button calls 112; it does not connect to a staffed TIMOVO response centre.
- Test mobile Safari and Chrome on real phones, including locked screen, backgrounding, denied permission, flaky data and reconnect.

Exit criteria: complete end-to-end test from booking through driver offer, passenger acceptance, exact vehicle approval, arrival, trip start, live location and completion.

## Product decisions required before final SQL
1. Which vehicle facts are mandatory before a driver can submit an offer, and which are displayed to the passenger?
2. What evidence is required per vehicle (registration, insurance, roadworthiness/inspection, vehicle photos), and who is authorized to approve it?
3. What is the policy for existing accepted/arrived bookings when the feature launches?
4. If a passenger declines a vehicle, should the booking return to driver matching, be cancelled, or require support review?
5. What is the passenger-facing freshness threshold and what wording should appear after it expires?
6. What retention period and cleanup alert should apply to abandoned active-trip location rows?
7. What is the human escalation route for an in-progress trip where vehicle evidence is revoked or a safety concern is reported?

Do not invent answers to these operational decisions in SQL constraints.

## Regression and adversarial test suite
### Identity and eligibility
- Unauthenticated passenger cannot create a booking.
- Passenger cannot accept/approve another user's booking.
- Driver cannot offer on another driver's behalf.
- Unapproved driver, unavailable driver, inactive city and mismatched city remain rejected.
- Vehicle absent, foreign-owned, pending, rejected, expired or revoked is rejected.

### Assignment and concurrency
- Two offers race for one booking: exactly one assignment succeeds.
- One driver offers two vehicles: chosen ID is the one bound and displayed.
- A newly registered vehicle does not change an existing booking's snapshot.
- Assignment revision change invalidates prior passenger approval.
- Existing legacy booking follows explicit legacy policy; no implicit latest-vehicle substitution.

### Passenger consent and trip lifecycle
- Passenger approval succeeds only for their own current assignment revision.
- Passenger decline blocks start.
- Driver direct RPC call cannot start without approval.
- Arrival does not count as approval.
- Approval replay for another booking/revision is rejected.
- Vehicle swap after approval blocks start until reapproval.
- Revocation/expiry before start blocks start.
- Completed/cancelled transitions preserve current lifecycle protections and cleanup behaviour.

### Location
- Latitude endpoints -90/90 and longitude endpoints -180/180 accepted; out-of-range values rejected.
- Negative accuracy/speed and invalid heading rejected.
- Another passenger cannot read a point.
- Driver cannot write for another driver or after assignment ends.
- A point older than the approved threshold is not represented as current.
- Completed/cancelled booking removes the point.
- Permission denied, browser backgrounded, phone locked, network loss/reconnect display truthful states.
- Stopping one selected trip does not stop other selected active-trip shares.
- Repeated cleanup is idempotent and does not remove a valid current point.

### Release safety
- Forward migration applies cleanly on isolated target.
- Existing booking, offer, fare, message, payment and location regression tests pass.
- RLS/grants/advisors reviewed.
- Rollback preserves history/evidence and does not silently bypass trip-start authorization.
- Re-forward after rollback succeeds.
- Production change and deployment separately authorized.

## Current decision
**Continue with static review and test preparation only.** Current Supabase has zero development branches and the five Dropbox backup folders are empty. No database change or deployment should proceed until the recovery and isolation gates are met.

## Source documents
- `docs/TIMOVO-ENVIRONMENT-BACKUP-AND-SAFE-IMPLEMENTATION-GATE-2026-12-10.md`
- `docs/TIMOVO-VEHICLE-APPROVAL-GATE-SAFE-IMPLEMENTATION-CONTRACT-AND-TEST-MATRIX-2026-12-10.md`
- `docs/TIMOVO-ASSIGNED-DRIVER-IDENTITY-AND-LIVE-LOCATION-LIFECYCLE-AUDIT-2026-12-10.md`
- `docs/TIMOVO-LIVE-LOCATION-PRIVACY-FRESHNESS-AND-INTEGRITY-REVIEW-2026-12-10.md`

## Explicit non-actions
No SQL was executed, no migration was added to `supabase/migrations`, no database row/schema/policy/function was changed, no paid branch was created, no backup export was run, no secret was accessed/copied, and no deployment was triggered.
