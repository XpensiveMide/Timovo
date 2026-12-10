# TIMOVO SECURITY DEFINER EXECUTE ACL — VERIFIED LIVE SNAPSHOT

Date: 2026-12-07  
Status: read-only production verification; no grants or functions changed.

## Result

The live database contains 17 public SECURITY DEFINER functions executable by the authenticated role. The Supabase advisor reports these as warnings. A direct privilege check of each function confirms:

- `authenticated`: EXECUTE = true
- `anon`: EXECUTE = false
- `PUBLIC`: EXECUTE = false
- `service_role`: EXECUTE = true
- Function configuration: `search_path=""` for all 17

This is materially different from an exposed anonymous endpoint. The advisor warning is valid as a prompt to review SECURITY DEFINER RPCs, but it does not establish that anonymous users can call these functions. Do not blanket-revoke authenticated execution: the customer and driver RPCs are application entry points.

## Exact live function list

| Function | Authenticated | Anon | PUBLIC | Server-side control observed |
|---|---:|---:|---:|---|
| `admin_review_trip_safety_report` | Yes | No | No | Requires `auth.uid()` in `admin_users`; validates state and note length |
| `admin_set_driver_verification` | Yes | No | No | Requires signed-in allow-listed admin; validates required approved documents and registered vehicle |
| `admin_set_service_city_active` | Yes | No | No | Requires signed-in allow-listed admin |
| `customer_accept_driver_offer` | Yes | No | No | Requires caller-owned pending booking; locks booking/driver; validates offer, driver status, availability, service city |
| `customer_cancel_assigned_booking` | Yes | No | No | Requires caller-owned assigned booking, reason length, allowed pre-start status |
| `customer_cancel_pending_booking` | Yes | No | No | Requires caller-owned unassigned pending booking and reason |
| `customer_get_assigned_driver_details` | Yes | No | No | Requires caller-owned active assigned booking |
| `driver_cancel_assigned_booking` | Yes | No | No | Requires booking assigned to caller, reason, allowed pre-start status |
| `driver_set_availability` | Yes | No | No | Uses `auth.uid()`; checks driver approval and service prerequisites before going online |
| `driver_set_service_area` | Yes | No | No | Uses `auth.uid()`; validates the requested service location |
| `driver_set_vehicle_arrangement` | Yes | No | No | Uses `auth.uid()`; validates allowed arrangement |
| `driver_update_trip_status` | Yes | No | No | Requires exact assigned driver and valid status transition |
| `get_my_trip_rating_summary` | Yes | No | No | Reads only rating summary for `auth.uid()` |
| `get_trip_counterpart_profile` | Yes | No | No | Requires caller to be one of the exact trip participants |
| `get_trip_counterpart_reputation` | Yes | No | No | Requires caller to be one of the exact trip participants |
| `submit_trip_review` | Yes | No | No | Requires completed trip and caller participation; rating/comment validation |
| `submit_trip_safety_report` | Yes | No | No | Requires exact booking participation; category and description validation |

The table is a triage summary of live definitions, not a substitute for regression tests. Full function bodies were retrieved from the live database during this audit.

## Security conclusions

1. No anonymous or PUBLIC EXECUTE path was found for these 17 functions in the current live ACL snapshot.
2. All 17 use an empty fixed search_path, reducing search-path object-shadowing risk.
3. The three admin mutation functions contain server-side `admin_users` allow-list checks. Keep these checks even though authenticated users can reach the RPC endpoint.
4. The remaining functions are intentionally user-facing operations. Their safety depends on their internal ownership, participant, state-transition, and input checks.
5. `service_role` has EXECUTE, which is expected for trusted backend operations. The service-role key must never be placed in browser/mobile client code.
6. Do not remove SECURITY DEFINER mechanically. These functions may need elevated table access to perform their narrow operations while preserving RLS for direct client access.

## Follow-up hardening

- Add negative tests proving a normal signed-in user cannot perform admin review, driver approval, or service-city administration.
- Add cross-account IDOR tests for every function accepting a booking, offer, driver, or report identifier.
- Verify the frontend contains no service-role secret and that Edge Functions authenticate the end-user before invoking privileged RPCs.
- Review default privileges for future functions so new public SECURITY DEFINER functions do not accidentally inherit PUBLIC EXECUTE.
- Keep a release-time ACL check that asserts `anon_exec=false` and `public_exec=false` for every public SECURITY DEFINER function.
- Recheck the advisor after future schema/function changes. Intentional authenticated RPC warnings may remain until the functions are moved behind a non-exposed wrapper architecture; do not break live app functionality just to produce a clean warning count.

## Release status

This audit found no anonymous/PUBLIC EXECUTE grant among these 17 functions. It does not clear the wider launch blockers. Payment correctness, vehicle approval enforcement, full backup and restore, storage document validation, safety operations, and real-device testing remain separate release requirements.

No production database changes, permission changes, Auth setting changes, deployments, or paid services were used for this audit.
