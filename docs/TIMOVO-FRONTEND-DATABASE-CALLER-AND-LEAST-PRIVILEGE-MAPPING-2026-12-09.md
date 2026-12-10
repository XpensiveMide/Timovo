# TIMOVO Frontend Database Caller and Least-Privilege Mapping — 2026-12-09

## Scope

Read-only review of `index.html` on `feature/timovo-live-trip-map` (commit/blob SHA `436fff15d2cafb3752eaa1acc322595e224e3614`) against the hosted Supabase RLS policies and table ACL findings recorded in `TIMOVO-SUPABASE-TABLE-PRIVILEGE-AND-DEFAULT-GRANT-REVIEW-2026-12-09.md`.

The frontend contains approximately 1,991 lines. This review focused on the six tables with broad authenticated table grants and their actual direct PostgREST operations, plus the RPC pathways used instead of direct writes.

No source code, database grants, RLS policies, functions, Auth settings, secrets, Storage objects, or deployments were changed.

## Confirmed frontend operation map for the six broad tables

| Table | Direct frontend operations observed | Existing policy paths observed | Least-privilege direction to test |
|---|---|---|---|
| `driver_locations` | SELECT (own driver rows and passenger active-trip rows); UPSERT by booking_id; DELETE own rows during stop/cleanup | SELECT, INSERT, UPDATE, DELETE scoped to own driver rows or active assigned passenger trip | Keep SELECT/INSERT/UPDATE/DELETE only if verified required by upsert and cleanup. Remove TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |
| `driver_verification_documents` | Driver INSERT and SELECT own status; admin SELECT; admin UPDATE review status/note/reviewer/timestamp | INSERT pending own driver row; SELECT own or admin; UPDATE admin-only with reviewed_by/current user and final status checks | Keep SELECT/INSERT/UPDATE subject to RLS; no direct DELETE found. Remove DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |
| `notifications` | SELECT own notifications; UPDATE own `read_at` | SELECT and UPDATE own user rows | Keep SELECT/UPDATE; no direct INSERT/DELETE found. Remove INSERT, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |
| `trip_messages` | SELECT messages for booking; INSERT message with current user as sender | SELECT booking participants; INSERT participant sender for assigned booking in eligible active states | Keep SELECT/INSERT; no direct UPDATE/DELETE found. Remove UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |
| `trip_reviews` | SELECT own review status by booking/reviewer; submission via `submit_trip_review` RPC | SELECT admin, reviewee, reviewer; submission handled by SECURITY DEFINER RPC | Keep SELECT; no direct INSERT/UPDATE/DELETE found. Remove INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |
| `trip_safety_reports` | Admin SELECT report queue; submission via `submit_trip_safety_report` RPC; admin review via `admin_review_trip_safety_report` RPC | SELECT admin or reporter-own; guarded RPCs for submit/review | Keep SELECT; no direct INSERT/UPDATE/DELETE found. Remove INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN from client role. |

## Code evidence by workflow

### Driver location sharing

- Lines 1298–1309 build location rows and call `driver_locations.upsert(..., {onConflict:"booking_id"})`.
- Lines 1315–1316, 1336–1337, and 1353–1354 delete the current driver's own location rows during failure/stop handling.
- Lines 1381–1382 and 1407–1408 read the driver's own location rows.
- Passenger booking history reads locations for its active assigned bookings at lines 811–814.
- Therefore INSERT, UPDATE, DELETE and SELECT are all plausibly required by current direct client operations. The exact upsert behavior must be regression-tested with the existing unique conflict target before narrowing anything.

### Driver verification documents

- Driver upload inserts metadata at lines 1228–1230; driver status list reads at lines 1587–1589.
- Admin queue reads document records at lines 1796–1798 and directly updates review fields at lines 1827–1830.
- RLS constrains INSERT to a pending own-driver record and UPDATE to an admin membership path with reviewed_by/review timestamp/final status checks.
- Direct table DELETE was not found in the frontend. The Storage cleanup call at line 1232 removes the uploaded object, not the database metadata row.

### Notifications

- Own notifications are read at lines 518–522.
- Read state is updated at line 540 with both notification ID and current user ID filters.
- No direct client insert or delete was found. Notifications are created by server/database workflows.

### Trip messages

- Message history is read at lines 734–735.
- New messages are inserted at lines 757–758 with booking ID, sender ID and body.
- No direct client update or delete was found. The RLS insert policy checks sender identity, booking participation, assigned driver, and active trip state.

### Trip reviews

- Existing review status is checked by booking ID and reviewer ID at line 556.
- Submission uses `submit_trip_review` at line 568.
- Driver's completed bookings are read from `bookings`; rating summary uses `get_my_trip_rating_summary` at lines 581–585.
- No direct client write to `trip_reviews` was found. Preserve the guarded RPC and test its ownership, completed-trip, one-review, and concurrency protections.

### Trip safety reports

- Admin queue SELECT occurs at lines 1845–1847.
- Passenger report submission uses `submit_trip_safety_report` at line 659.
- Admin status changes use `admin_review_trip_safety_report` at line 1869.
- No direct client INSERT/UPDATE/DELETE was found. Preserve guarded RPC authorization and audit behavior.

## Other relevant direct caller observations

The same frontend also directly:
- Reads/updates the signed-in user's `profiles` row.
- Reads `service_cities`.
- Inserts customer `bookings`, and reads bookings as passenger/driver.
- Reads/inserts `driver_offers`.
- Reads `trip_payment_attempts`.
- Reads/inserts `drivers`, reads/inserts `vehicles`.
- Calls guarded RPCs for offer acceptance, cancellation, trip status, driver availability/service area/vehicle arrangement, counterpart profile, assigned driver details, rating, report submission/review, and admin decisions.
- Uses Storage for public profile photo upload/read, private driver document upload, signed admin document viewing, and cleanup.

This list is not a full security audit of every table or every runtime path. It is a caller map intended to guide the next permissions review.

## Proposed client privilege target (not applied)

For the six broad tables, the initial least-privilege candidate based on the inspected frontend is:

- `driver_locations`: SELECT, INSERT, UPDATE, DELETE.
- `driver_verification_documents`: SELECT, INSERT, UPDATE.
- `notifications`: SELECT, UPDATE.
- `trip_messages`: SELECT, INSERT.
- `trip_reviews`: SELECT.
- `trip_safety_reports`: SELECT.

For every one of these, client roles should not have TRUNCATE, TRIGGER, REFERENCES, or MAINTAIN. Do not grant client roles direct write operations that are currently handled by guarded RPCs.

This is a candidate for an isolated test migration, not a production instruction. Re-check SQL privileges and all callers after each code change. Column-level grants may further reduce exposure, but need careful compatibility testing with PostgREST and any future columns.

## Default ACL correction plan (not applied)

The earlier hosted metadata query showed broad default table, sequence and function ACLs for `anon` and `authenticated` under both `postgres` and `supabase_admin` owners in `public`.

A future controlled migration should:
1. Inspect the effective owner and existing defaults before changing either owner.
2. Narrow future table defaults for `anon` and `authenticated` to no privilege by default, then explicitly grant only needed operations per table.
3. Narrow future sequence defaults; do not expose sequence UPDATE/USAGE/SELECT to browser roles unless a specific verified client workflow requires it.
4. Narrow future function EXECUTE defaults; explicitly grant intended RPC roles after reviewing function body, search_path, ownership checks, and SECURITY DEFINER behavior.
5. Avoid changing Supabase-managed objects or system schema defaults.
6. Include explicit grants for the app's existing RPCs so a default-ACL change does not accidentally break current callers.
7. Test object creation under both relevant owner roles in an isolated restored project; do not assume a migration executed by one owner changes the other owner's defaults.

## Required regression tests before any grant change

- Passenger signup/login, profile read/update, booking insert, booking history, driver-offer read, payment-attempt read.
- Driver application insert, vehicle insert/read, document upload/metadata insert/status read.
- Driver location upsert on an existing booking conflict, location select, stop-share delete, stale-location cleanup, geolocation failure cleanup.
- Passenger notification read and read_at update.
- Trip chat history SELECT and participant INSERT; wrong-user and completed-trip INSERT must fail.
- Review lookup SELECT; RPC accepts one valid completed-trip review and rejects wrong owner, duplicate, incomplete trip, invalid rating, and concurrent duplicate.
- Safety report queue SELECT for admin only; report submit/review RPCs reject unauthorized callers and invalid transitions.
- Admin document review succeeds for authorized admin and fails for ordinary driver/passenger.
- Anonymous clients cannot invoke protected table operations or RPCs.
- Verify browser roles cannot TRUNCATE, create triggers, or perform maintenance operations.
- Verify corrected defaults by creating disposable test tables/sequences/functions under each owner in the isolated environment.
- Re-run security scans and inspect effective privileges after the migration.

## Environment and sequencing constraints

TIMOVO's hosted Supabase project is on the Free plan. A separate Supabase development branch was previously quoted at approximately US$0.01344/hour; no branch was created. The user has an iPhone only and no local CLI environment. The backup/recovery assessment also found that a full logical backup and verified restore path are not yet established.

Therefore:
- Do not run any GRANT/REVOKE or schema migration on the live project now.
- Do not create a paid development branch without explicit approval.
- Do not deploy or merge this branch to production.
- First establish a complete backup and independently verified restore environment, then apply and test the least-privilege migration there.

## Conclusion

The frontend caller map supports narrowing four of the six broad authenticated ACLs substantially, while retaining only the operations currently used for driver location, driver-document review, notification read state, and trip messaging. The other two tables appear to require client SELECT only because writes already use guarded RPCs.

This is a proposal grounded in the currently inspected frontend and policy definitions. It is not proof that no external client, admin script, or uninspected workflow uses the broader privileges. No live changes were made.
