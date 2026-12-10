# TIMOVO Listing Moderation and Account Suspension Live Audit

**Date:** 2026-12-07  
**Environment:** Production Supabase, read-only catalog inspection  
**Branch:** `feature/timovo-live-trip-map`  
**Change status:** Documentation only; no production mutation.

## Executive result

The live TIMOVO public schema currently contains no marketplace `listings` table, no listing-report table, and no account-suspension/ban table or matching admin RPC. This project is currently the ride-hailing platform, so marketplace listing moderation is not an active database feature in this Supabase project.

The live schema includes `profiles`, `drivers`, `trip_reviews`, `trip_safety_reports`, and `admin_users`. Of these, the admin allow-list and trip-safety report review have explicit admin authorization. There is no first-class account suspension state or audited admin suspension workflow in the inspected schema.

## Verified live findings

### 1. No listing moderation schema

The complete list of public base tables returned by the live catalog includes:

- `admin_users`
- `bookings`
- `driver_locations`
- `driver_offers`
- `driver_verification_documents`
- `drivers`
- `notifications`
- `profiles`
- `service_cities`
- `trip_messages`
- `trip_payment_attempts`
- `trip_reviews`
- `trip_safety_reports`
- `trip_updates`
- `vehicles`

There is no `listings`, `listing_reports`, or generic `reports` table in the live public schema. No listing moderation function was found in the live public function catalog.

**Decision:** Do not add marketplace listing moderation tables to TIMOVO simply because EquipMarket has listing workflows. Keep the two products and databases distinct.

### 2. No account suspension lifecycle

The live `profiles` table has only identity/display fields and role metadata: `id`, `full_name`, `phone`, `role`, `created_at`, `avatar_url`, and `updated_at`. It has no account status, suspension reason, suspension expiry, suspension actor, or suspension timestamp.

The live `drivers` table has driver verification and availability fields, but no account suspension state or general user enforcement state.

No public admin function matching suspend, ban, block, or account moderation was found. Current admin functions cover driver verification, service-city activation, and trip-safety report review.

**Decision:** There is currently no auditable, application-level account suspension workflow in the inspected database. Do not simulate suspension by deleting a profile, changing a role, or only setting a driver offline: those actions are not equivalent to disabling an account and could damage account history or leave passenger access unaffected.

### 3. Trip safety reports

The existing `trip_safety_reports` table has reporter, reported participant, booking, category, description, status, admin note, reviewer and review timestamp fields. Its RLS is enabled. Reporter self-read and admin read policies are present. The submission RPC verifies the caller is a participant on the referenced booking. The admin review RPC checks `auth.uid()` against `admin_users`, validates allowed status values, records reviewer/time and notifies the reporter.

The current review function can set `under_review`, `resolved`, or `dismissed`; it does not impose a strict transition graph (for example, a resolved report can be set back to under_review). It updates the report and inserts the notification in the same database transaction, so a notification insert failure rolls back the review update as well. This is consistent and atomic, but notification delivery failure handling should be tested.

### 4. Admin and privileged function model

The live admin functions are SECURITY DEFINER with an empty search_path and internal checks against `admin_users`. Their effective ACLs grant EXECUTE to authenticated/service_role/postgres; no PUBLIC or anon grant appeared in the inspected ACL results. Therefore, signed-in non-admin callers can reach the RPC endpoint but should fail its internal authorization check. Keep this database check even if admin buttons are hidden in the UI.

### 5. Important privilege minimization finding

The live `trip_safety_reports` table grants authenticated users table-level DELETE, UPDATE and TRUNCATE privileges, while the inspected RLS policies do not provide authenticated direct UPDATE or DELETE access. RLS does not govern TRUNCATE. A normal PostgREST client does not provide arbitrary SQL execution, but the unused TRUNCATE privilege is still excessive and should be revoked after verifying application requirements and testing a restored copy.

The live `trip_reviews` table also grants authenticated DELETE, UPDATE and TRUNCATE. Its exact policies and client usage need a separate focused audit before changing privileges. Do not assume these grants are harmless merely because the UI does not expose controls.

### 6. Profile and driver access

RLS is enabled on `profiles`; authenticated users can SELECT and UPDATE their own profile rows, with the update policy requiring `id = auth.uid()` before and after the change. The table grants returned for authenticated include SELECT only, so the RLS UPDATE policy is not currently reachable through the normal Data API unless another grant or RPC path is introduced.

The `drivers` table grants authenticated SELECT and INSERT; no authenticated UPDATE grant appeared in the inspected privileges. Driver availability and verification changes are handled through controlled database functions. The exact set of driver SELECT policies and all driver onboarding client calls should be rechecked before altering grants.

## Account suspension design requirements (not implemented)

If TIMOVO later needs account enforcement, introduce an explicit, server-authoritative lifecycle rather than repurposing roles or availability:

- Separate account enforcement state from driver verification and online availability.
- Store status, reason code, internal note, actor, created time, optional expiry, and resolution metadata.
- Use a dedicated append-only admin action history; never silently overwrite enforcement history.
- Require an authenticated admin allow-list check for every enforcement RPC.
- Make suspension immediately prevent new bookings, offers, trip messages, call signaling, and new payment initiation where appropriate.
- Define what happens to an already-active trip before suspending a participant; safety-critical active trips must not be abandoned by a simple flag flip.
- Do not automatically cancel or refund a booking without an explicit, tested payment/refund workflow.
- Support temporary suspension, permanent disablement, appeal/review, and reinstatement with actor/time audit.
- Preserve profile, booking, payment, safety report and message history.
- Keep public-facing error messages privacy-conscious; do not expose internal report details or reporter identity to the reported user.
- Ensure emergency access and appeal processes do not depend on the suspended account being able to sign in normally.

## Required tests before implementation

1. Non-admin cannot suspend, reinstate, or alter enforcement history.
2. User cannot edit their own enforcement state, reason, reviewer, or audit events.
3. Suspension blocks new dispatch and communication actions without corrupting an active trip.
4. Reinstatement restores only eligibility that is independently valid; it must not auto-online a driver or bypass vehicle approval.
5. Expiry processing is idempotent and cannot reinstate an account that has a newer active restriction.
6. Admin removal immediately blocks new privileged enforcement actions.
7. Notifications are transactional or durably retried.
8. Every action is traceable to a specific admin and server timestamp.
9. Existing sign-in, profile, booking, message, payment and review flows remain intact.
10. Privileges and RLS are tested against a disposable restored database before production rollout.

## Safety decision

**No production changes made.** Full trusted database and Storage backup plus a successful restore rehearsal remain prerequisites for schema or privilege changes. This audit does not authorize a migration or launch.

## Documentation

Supabase's API security guidance distinguishes SQL grants (whether a role can reach a table/function) from RLS (which rows it can access), and recommends explicit least-privilege grants and RLS for exposed tables:

- https://supabase.com/docs/guides/api/securing-your-api
- https://supabase.com/docs/guides/database/postgres/row-level-security
