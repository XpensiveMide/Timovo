# Passenger RPC Replacement Review — Dual Workspace

Read-only definitions fetched from the live database on 2026-12-16. This is review material, not an executable migration. No database changes were made.

## Exact current definitions fetched

Complete current `pg_get_functiondef` output was retrieved for:
- `customer_accept_driver_offer(uuid)`
- `customer_cancel_assigned_booking(uuid,text)`
- `customer_cancel_pending_booking(uuid,text)`
- `customer_counter_driver_offer(uuid,numeric)`
- `customer_decline_driver_offer(uuid)`
- `customer_find_nearby_drivers(double precision,double precision,integer,text,text,text)`
- `customer_get_assigned_driver_details(uuid)`
- `customer_get_driver_offer_summary(uuid,uuid)`
- `customer_request_trip_refund(uuid,text)`

These complete bodies, including current locking, payment, booking ownership, offer state, fare and dispatch checks, must be used as the exact starting point for any `CREATE OR REPLACE FUNCTION` migration. Never reconstruct them from snippets or replace them with shorter simplified versions.

## Guard-specific review

### Guards that reject driver-row membership
- `customer_accept_driver_offer`
- `customer_decline_driver_offer`
- `customer_get_assigned_driver_details`
- `customer_get_driver_offer_summary`
- `customer_cancel_assigned_booking`
- `customer_cancel_pending_booking`
- `customer_request_trip_refund`

For non-admin accounts, driver-row existence must not remove passenger capability. Keep an explicit admin-membership rejection in each applicable passenger-only RPC.

### Guards that require a customer profile role
- `customer_cancel_assigned_booking`
- `customer_cancel_pending_booking`
- `customer_counter_driver_offer`
- `customer_find_nearby_drivers`
- `customer_request_trip_refund`

The role check is not a robust capability check for a dual-workspace account. Replace only after deciding the profile-role transition model. For a non-admin authenticated caller, use an explicit admin exclusion plus the function's existing booking ownership checks. Do not accept a client-supplied workspace/role as authorization.

### Additional security detail
- `customer_counter_driver_offer` currently checks that a profile has role `customer`, but the fetched body does not explicitly reject `admin_users` membership. Add an explicit admin exclusion in the replacement even if the current profile role would usually prevent the admin account from passing.
- `customer_find_nearby_drivers` checks `profiles.role='customer'` but does not independently reject admin membership. Add an explicit admin exclusion in the replacement.
- `customer_accept_driver_offer` has extensive booking row locks, driver readiness, current GPS, active-trip exclusion, service-area validation, offer-state and exact approved-vehicle checks. Preserve all of them.
- `customer_get_assigned_driver_details` restricts the lookup to the caller's own booking and active assigned trip, and validates the bound vehicle for newer trips. Preserve all of it.
- `customer_get_driver_offer_summary` verifies the caller owns a pending booking and the requested driver's pending offer; preserve the driver verification, licence, vehicle-document, presence, operating-area and active-trip checks.
- `customer_request_trip_refund` requires the caller's own cancelled booking and selects a successful refundable Paystack payment. Preserve payment ownership, refundable balance, locking, uniqueness and exception handling.
- `customer_cancel_*booking` functions require the caller's own booking, exact permitted pre-trip state and reason constraints. Preserve all state transitions and cancellation metadata.
- `customer_counter_driver_offer` requires the caller's own pending booking, pending offer, counteroffer support and lower counter amount. Preserve these conditions.

## Required test cases before any live migration

1. Non-admin passenger-only profile can use all passenger RPCs.
2. Non-admin account with a pending driver row can still create bookings, accept/decline/counter offers, cancel eligible bookings, view assigned driver details and request an eligible refund.
3. Approved dual-role driver can perform passenger actions only on bookings they own, while driver actions remain subject to all current driver eligibility controls.
4. Admin-only account is rejected by every passenger-only RPC, even if its profile role is `customer`.
5. Admin account with a legacy driver row remains blocked from ordinary passenger and driver operations; MFA-gated admin functions continue to work.
6. A caller cannot use a booking ID or offer ID belonging to another user.
7. No function leaks another passenger's booking or assigned-driver details.
8. Payment/refund state and amount are unchanged by any authorization-only update.

## Next review targets

Before composing a migration, fetch complete current definitions for:
- the booking INSERT policy and all related booking update policies;
- profile role/system-field protection triggers;
- driver application INSERT policy and trigger;
- all UI-called passenger booking list/history and support/notification functions where role gating may exist.

No migration file was created here because the Supabase skill requires creating migrations through the Supabase CLI workflow; no local CLI migration-generation workflow is available in this session. The live MCP migration operation would apply changes directly and is not used as a draft mechanism.
