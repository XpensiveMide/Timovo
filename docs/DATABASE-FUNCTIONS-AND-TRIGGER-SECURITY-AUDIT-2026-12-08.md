# TIMOVO database functions and trigger security audit — 2026-12-08

## Scope and method

Read-only inspection of the live Supabase PostgreSQL catalog for the TIMOVO project. Reviewed public-schema functions, SECURITY DEFINER settings, execute ACLs, function definitions, trigger attachment/enabled state, and database role attributes. No SQL changes, migrations, data writes, or production settings changes were made.

This is a catalog/code review, not a penetration test. No authenticated-user exploit attempts or destructive tests were run.

## Executive result

**No unauthenticated or ordinary-user administrator bypass was demonstrated in the reviewed callable RPCs.** The reviewed application RPCs that run as SECURITY DEFINER use a fixed empty search_path and derive the acting user from auth.uid(); administrator RPCs also check public.admin_users.

There are, however, hardening and correctness findings:

1. **P1/P2 — booking city activation validation is not state-scoped in one trigger.** One BEFORE INSERT trigger verifies that the selected state/city pair exists, but does not require that exact pair to be active. The second trigger checks active status by city name only, without state. This can accept an inactive state/city pair if a same-named city in another state is active. The live service_cities data currently contains no duplicate city names split between active and inactive rows, so this is a latent correctness defect, not a presently observed bypass. Make one authoritative validation check requiring country, normalized state, normalized city, and is_active=true on the same row.

2. **P2 — three trigger-only functions retain EXECUTE for PUBLIC, anon, and authenticated.** The functions are protect_driver_status(), protect_profile_role(), and validate_new_booking(). These are attached as trigger functions; PostgreSQL does not allow them to be called as ordinary RPC functions. No direct-call exploit was demonstrated. Nevertheless, these grants are unnecessary and should be revoked from PUBLIC/anon/authenticated, retaining only the required owner/service execution privileges. This also removes avoidable exposure if a function is later changed or reused.

3. **P2 — booking-location validation is split across two triggers with overlapping responsibilities.** Both BEFORE INSERT triggers are enabled. The first validates the state/city pair and nulls customer_offer; the second validates caller ownership, forces pending/unassigned state, and checks city activation. Consolidate location eligibility into one exact state+city+country+active check to avoid future drift.

4. **P2 — service-city and driver availability routines do not enforce an active-trip invariant.** This was already identified in the trip lifecycle review. The function review confirms the acceptance and availability functions should be paired with the database-enforced one-active-trip constraint and explicit active-trip checks before public dispatch.

## Positive controls verified

- Reviewed callable customer, driver, and administrator SECURITY DEFINER RPCs are owned by postgres and use SET search_path TO '' (fixed empty search path). Trigger helpers using SECURITY DEFINER use either the empty path or pg_catalog and schema-qualify public objects.
- Administrator RPCs admin_review_trip_safety_report(), admin_set_driver_verification(), and admin_set_service_city_active() derive the caller from auth.uid() and check public.admin_users before performing administrator actions.
- Customer booking acceptance/cancellation/details routines check booking ownership or participant identity.
- Driver trip status/cancellation/availability/service-area/vehicle-arrangement routines derive the driver identity from auth.uid() and validate ownership/state transitions.
- submit_trip_review() and submit_trip_safety_report() require a completed/assigned booking and verify the caller is one of its participants.
- get_trip_counterpart_profile() and get_trip_counterpart_reputation() restrict results to trip participants.
- All 17 user-defined public-table triggers returned by the catalog query were enabled (tgenabled='O'). The bookings protection trigger is enabled.
- authenticated and anon roles do not have BYPASSRLS or superuser attributes. service_role and postgres are BYPASSRLS roles, as expected for privileged server operations; service_role credentials must remain server-side.

## Detailed observations

### Function permissions

The normal callable application RPCs inspected grant EXECUTE to authenticated, not anon. Administrator RPCs are callable by authenticated users but enforce administrator membership internally; this is a valid pattern when the checks remain authoritative and cannot be bypassed.

The following trigger functions have EXECUTE granted to PUBLIC, anon, and authenticated:
- protect_driver_status()
- protect_profile_role()
- validate_new_booking()

Trigger functions are not ordinary RPC entry points; the grants do not mean a user can invoke the trigger routine directly with PostgREST. Revoke these unnecessary grants as defense in depth and keep trigger functions attached to their database triggers.

### Booking insert validation

Current enabled BEFORE INSERT triggers on public.bookings:
- validate_booking_location_before_insert → validate_booking_location()
- validate_new_booking_trigger → validate_new_booking()

The first routine checks that a state/city/country row exists and forces customer_offer to NULL. It does not require is_active=true.

The second routine verifies auth.uid() equals new.customer_id, checks that some service_cities row with new.city is active, and forces status='pending' and driver_id=NULL. Its active-city query is city-only and does not match the selected state.

Current data query found no city-name duplicates where one row is active and another is inactive. The flaw is therefore latent in the validation logic and could become reachable after future service-area data changes. The authoritative fix is a single same-row predicate over country, state, city, and active status.

### Booking mutation guard

protect_booking_records() is a BEFORE UPDATE OR DELETE trigger on bookings and is enabled. For authenticated requests it requires the transaction-local timovo.accept_offer flag before permitting a booking mutation. The reviewed trusted RPCs set this flag before their permitted status updates. Keep this guard and ensure every legitimate mutation path is reviewed when new RPCs are added. Service-role operations bypass the auth.uid() condition and therefore require tightly controlled server credentials.

### Account creation and helper triggers

handle_new_user() is SECURITY DEFINER with an empty search path, inserts a customer profile for the new auth user, and does not accept a client-selected elevated role. The role is hard-coded to customer.

protect_profile_role() and protect_driver_status() are non-SECURITY DEFINER trigger functions with a fixed empty search path. Their attached triggers are enabled. The broad EXECUTE ACLs noted above are unnecessary for both.

rls_auto_enable() is an event-trigger helper owned for database DDL administration, uses pg_catalog as its search path, and is not an ordinary application RPC.

### Role attributes

Catalog inspection:
- anon: not superuser; no BYPASSRLS.
- authenticated: not superuser; no BYPASSRLS.
- service_role: BYPASSRLS.
- postgres: BYPASSRLS.
- supabase_admin: superuser and BYPASSRLS.

Never place service_role or database-owner credentials in browser code, public repositories, or client-side configuration.

## Recommended repair order

1. Correct booking location validation to require one active service_cities row matching country + state + city on the same row. Add regression tests for an inactive state/city pair when an identically named city elsewhere is active.
2. Revoke EXECUTE on protect_driver_status(), protect_profile_role(), and validate_new_booking() from PUBLIC, anon, and authenticated; confirm the attached triggers still execute normally after the privilege change.
3. Keep all SECURITY DEFINER functions on a fixed safe search_path and schema-qualify object references. Recheck grants whenever a new function is created; do not rely on broad default function privileges.
4. Continue the already documented one-active-trip, exact-vehicle binding, and booking idempotency repairs before enabling public dispatch.
5. Add automated regression tests for unauthenticated calls, cross-user booking access, non-admin admin-RPC calls, direct table mutation attempts, booking state transitions, and trigger side effects.

## Release decision

**NO-GO for public ride dispatch remains unchanged.** This audit did not make production changes and does not clear earlier blockers: broad table privileges/TRUNCATE exposure, booking idempotency and expiry, one-active-trip enforcement, exact approved vehicle binding, payment/webhook reconciliation, support and safety escalation, and backup/restore evidence.

## Verification note

Findings are based on live catalog definitions and ACLs queried on 2026-12-08. A fresh recheck is required after any migration or function/trigger change.
