# TIMOVO — Vehicle Approval Migration History and Frontend Caller Compatibility Inventory

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch reviewed:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only repository and frontend caller inventory to prepare the booking-bound vehicle assignment and passenger confirmation change.  
**Status:** Inventory only — no SQL, application code, database, or deployment changes.

## 1. Executive result

The frontend integration surface is small enough to identify precisely in the current single-file app, but the database migration chain is not present in the checked-in `supabase` directory on this branch.

Repository directory inspection found:
- root contains `index.html`, `docs/`, `supabase/`, and static PWA files;
- `supabase/` contains `drafts/`;
- `supabase/drafts/` contains `20261207_trip_voice_notes.sql`;
- no checked-in `supabase/migrations/` directory or ordered migration SQL chain was visible in this branch snapshot.

This does **not** prove that the hosted Supabase project has no migration history. It means the repository alone cannot currently provide the full ordered migration source needed to safely generate a production-compatible migration. The hosted Supabase migration ledger was subsequently read directly: it contains **39 migration entries**, each with its recorded SQL statement array. All 39 SQL sources have now been restored as timestamped files under `supabase/migrations/` on this feature branch. This restores the source-control record; it does not apply or replay any migration.

## 2. Frontend callers found in `index.html`

The checked feature-branch file is approximately 95 KB. The following references were found by reading the branch file and inspecting the surrounding functions.

| Area | Approx. line | Current operation | Compatibility requirement |
|---|---:|---|---|
| Customer booking create | 497 | Direct `db.from("bookings").insert(booking)` | New vehicle fields must remain nullable for pending/unassigned bookings; do not change customer insert contract without migration plan |
| Passenger vehicle/driver identity | 629 | RPC `customer_get_assigned_driver_details({p_booking_id})` | Preserve a compatible response or update this one caller atomically; do not retain “latest vehicle” selection |
| Passenger trip reviews | 556, 568 | Reads `trip_reviews`; RPC `submit_trip_review` | Preserve completed-trip review eligibility and booking ownership |
| Passenger counterpart profile | 613 | RPC `get_trip_counterpart_profile` | Preserve counterpart visibility rules |
| Passenger safety report | 659 | RPC `submit_trip_safety_report` | Vehicle mismatch/rejection must integrate with safety/support case flow |
| Passenger trip messages | 735, 757, 766 | Reads/inserts `trip_messages`; Realtime subscription | Do not expose vehicle documents or new audit tables through chat policies |
| Payment | 774 | Edge Function `trip-payment-checkout` | Booking identity/status/payment lifecycle must remain intact |
| Passenger offer list | 796–803 | Reads `driver_offers` and payment attempts | Offer state and vehicle assignment must not become inconsistent |
| Passenger accepts driver offer | 932 | RPC `customer_accept_driver_offer({p_offer_id})` | This is a critical integration point: decide whether offer acceptance also assigns a vehicle or creates a distinct dispatch assignment stage |
| Passenger cancellation | 953 | RPC `customer_cancel_assigned_booking({p_booking_id,p_reason})` | Must define cancellation while awaiting vehicle approval and after rejection |
| Driver vehicle registration | 1192 | Direct insert into `vehicles` with driver/type/make/model/plate | New readiness fields should be nullable during a controlled transition; approval must not be inferred from registration |
| Driver active bookings | 1372 | Reads `bookings` status and timestamps | New assignment/confirmation state must be loaded without exposing private evidence |
| Driver active trip status | 1470 | RPC `driver_update_trip_status({p_booking_id,p_next_status})` | Mandatory server-side gate before `arrived → in_progress` |
| Driver open bookings | 1500 | Reads pending bookings by operating city/state | Preserve local dispatch filters |
| Driver offer submission | 1560 | Direct insert into `driver_offers` | Do not let offer insertion assign or approve a vehicle by itself |
| Driver vehicle list | 1610 | Reads `vehicles` fields type/make/model/plate | Extend display to show safe readiness state and exact vehicle identity |
| Realtime subscriptions | 1660, 1695 | Subscribes to `bookings` and `driver_offers` changes | Decide which safe booking/vehicle assignment updates need realtime refresh |

Line numbers are approximate for this exact branch snapshot and can shift as code changes.

## 3. Detailed current behaviour confirmed in the source

### A. Booking creation — lines around 497

The passenger creates a pending booking with:
- authenticated `customer_id`;
- service type, pickup, destination, city and state;
- requested vehicle type;
- `customer_offer: null`;
- `currency: "NGN"`.

The insert does not supply driver or vehicle identity. The new `bookings.vehicle_id` relationship therefore needs to remain null until an authorized assignment is made. Do not require a vehicle at booking creation.

The UI explicitly says a request is pending and that no driver has been dispatched yet. Keep this truthful distinction.

### B. Driver offer acceptance — lines around 932

The passenger accepts an offer through `customer_accept_driver_offer(p_offer_id)`. The previously inspected live RPC assigns the driver, accepted status and agreed fare, but does not assign a vehicle.

A design decision is required before migration:
1. change the acceptance transaction so the offer is bound to a specific eligible vehicle; or
2. preserve fare/driver acceptance and add a separate authorized dispatch step that assigns the vehicle before passenger confirmation.

The current `driver_offers` row has no inspected `vehicle_id` field. Do not silently assume one exists. If offers are to identify vehicles, that needs an explicit schema and workflow decision.

### C. Driver vehicle registration — lines around 1192

The frontend directly inserts `driver_id`, `vehicle_type`, `make`, `model`, and `plate_number` into `vehicles`.

The UI currently reports that vehicle details were saved while separately stating the driver's verification status. This confirms that registration and approval are distinct concepts in the current UX. Preserve that distinction and add a separate vehicle approval/inspection lifecycle.

A migration must review table grants and RLS for this direct insert. Do not trust browser-provided approval, inspection status, reviewer identity, or expiry fields.

### D. Passenger identity — lines around 629

The passenger UI calls `customer_get_assigned_driver_details` and renders:
- verified-driver label;
- driver name;
- vehicle make/model/type;
- plate number;
- call-driver link when phone is returned.

There is no accept/reject button, colour/photo display, assignment version, or recorded confirmation state in this component.

The revised contract should return the booking-bound vehicle and current assignment version, plus a safe approval state. Add passenger accept/reject controls that call the new decision RPC. Do not rely on client-only state.

### E. Driver start trip — lines around 1470

The driver UI maps:
- `accepted` → mark arrived;
- `arrived` → start trip;
- `in_progress` → complete trip.

All transitions call `driver_update_trip_status`. This is the single mandatory server-side enforcement point identified in the current UI. The frontend can improve the waiting/disabled state, but the RPC must reject trip start if current passenger approval is missing or stale.

## 4. Caller inventory outside the direct vehicle path

The new vehicle workflow intersects with other trip lifecycle operations. The following must be inspected before writing SQL:

- `customer_accept_driver_offer`: driver assignment and agreed fare;
- `driver_update_trip_status`: arrival/start/completion;
- `customer_cancel_assigned_booking`: customer cancellation;
- `driver_cancel_assigned_booking`: driver cancellation;
- `customer_get_assigned_driver_details`: passenger identity display;
- `get_trip_counterpart_profile`: identity visibility;
- `submit_trip_review`: review eligibility;
- `submit_trip_safety_report`: mismatch/unsafe vehicle incident handling;
- `trip-payment-checkout` and `paystack-webhook`: payment state and idempotency;
- notifications triggered by booking status and offers;
- booking and driver-offer Realtime subscriptions.

A schema migration must preserve the semantics and grants of these existing operations, or replace each affected caller in one coordinated rollout. Do not rename/drop an RPC until all app and edge-function callers are inventoried.

## 5. Migration-history recovery result

A read-only query of `supabase_migrations.schema_migrations` confirmed **39 rows**, with a total of approximately 82,299 SQL characters in the recorded statements. The files were restored using the exact recorded version, migration name and statement text to:

- `supabase/migrations/20261206080843_restrict_internal_trigger_function_execution.sql`
- through
- `supabase/migrations/20261207121935_add_fare_snapshot_and_secure_payment_attempt_foundation.sql`

The 39 files were added to `feature/timovo-live-trip-map` in one commit. The repository previously had no `supabase/migrations/` directory; it contained only a draft SQL file. This change restores migration source control and does **not** run, replay, or apply any SQL against the hosted project.

Before relying on the recovered directory for CLI operations, verify the local/remote migration list and compare source hashes in a controlled local environment. Supabase CLI v3 changed defaults: database commands target the local stack unless `--remote` is specified, and hosted changes require explicit confirmation. Do not run `db push` or any hosted migration command as part of this recovery step.

Still required before the vehicle migration can be implemented:
1. compare all 39 restored SQL files against the hosted ledger in a local controlled environment;
2. inspect all affected table definitions, indexes, constraints, triggers, policies and grants;
3. inspect complete definitions and execute grants for every affected RPC;
4. inspect current Storage bucket policies and vehicle/document upload paths;
5. inspect deployed Edge Function source/contracts that read or write affected booking data;
6. verify current feature-branch head and all remote changes affecting these callers.

## 6. Required compatibility decisions

Resolve these before migration SQL:
- Is vehicle selection part of driver offer creation, offer acceptance, or a separate dispatch action?
- Which role may assign or reassign a vehicle, and how is that role verified server-side?
- Can a driver change the vehicle after acceptance, or must dispatch approve the substitution?
- What exact states make a vehicle eligible, and who records inspection approval/expiry?
- Is passenger approval required before arrival, before trip start, or both? The hard backend gate is before `in_progress`; the user-facing flow should show identity before pickup.
- What happens after passenger rejection: reassignment, cancellation, support case, or a defined combination?
- How do cancellation, payment authorization/refund, ratings and safety cases behave while approval is pending?
- Which safe fields should be broadcast through Realtime, and which must remain private?

## 7. Stop conditions

Do not implement or run migration SQL while any of the following remain true:
- no full restorable backup covering database, Auth and Storage object bytes;
- no successful restore test;
- no isolated Supabase test environment;
- missing ordered migration source or unresolved schema drift;
- no test users/driver/vehicle fixtures in the isolated environment;
- no complete RPC caller/grant inventory;
- no agreed dispatch/vehicle-selection workflow.

Do not solve these gaps by changing production directly, weakening `auth.uid()` checks, allowing anonymous booking writes, or exposing a service-role key.

## 8. Next safe step

Retrieve the full migration source/history and current RPC/table definitions from the Supabase project, then reconcile them against this frontend caller inventory. Only after that should an isolated test migration be written and exercised. Keep the feature branch separate from `main`; no production deployment is authorized by this inventory.
