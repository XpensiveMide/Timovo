# TIMOVO — SECURITY DEFINER EXECUTE-PRIVILEGE REVIEW
**Date:** 2026-12-09  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Method:** Read-only PostgreSQL catalog inspection. No grants, functions, data, or policies changed.

## Verified privilege result

The live catalog query returned **28 SECURITY DEFINER functions** in the `public` schema:

- **17** have EXECUTE privilege for `authenticated`.
- **0** have EXECUTE privilege for `anon`.
- **11** are not executable by either `anon` or `authenticated` through the checked privilege function; they are service-role/trigger-oriented functions.
- The 17 authenticated-callable functions are the same 17 identified by the Supabase security advisor.

This materially narrows the warning: the advisor is not reporting public anonymous access. The functions are callable by signed-in users, so each function's internal authorization remains essential.

## Review of inspected authorization patterns

The retrieved function definitions show several deliberate checks:

- Admin actions such as safety-report review, driver verification, and service-area activation check the caller against `public.admin_users`.
- Customer actions such as accepting/cancelling bookings check `auth.uid()` against the booking's customer ID and validate booking state.
- Driver actions check the caller against the driver ID and validate driver/trip state.
- Trip counterpart details and reputation functions restrict access to assigned trip participants.
- Review and safety-report submission functions require a completed/assigned trip participant and validate input.

These checks are positive evidence, not a complete penetration test. The definitions must still be checked for edge cases, object-level authorization, privilege escalation paths, and frontend call expectations.

## Critical caution

**Do not bulk-revoke EXECUTE or convert all SECURITY DEFINER functions to SECURITY INVOKER.** Doing so could break the intended RPC API and trigger workflows. The existing design uses SECURITY DEFINER in some places to perform guarded updates that ordinary RLS would otherwise prevent.

The safe next step is to test each callable RPC against at least:
1. An unauthenticated caller.
2. An authenticated unrelated user.
3. The correct booking participant/driver.
4. A non-admin attempting an admin operation.
5. An authorized admin attempting an admin operation.

Use isolated test identities and test data only. Do not run these tests against real customer records or live bookings.

## Current recommendation

- Keep the current grants unchanged until a complete backup and restore are proven.
- Preserve the current admin and trip lifecycle functions while building the authorization test matrix.
- Separately review function owners, table grants, RLS policies, and trigger attachment.
- Keep leaked-password protection as a separate Auth hardening item.

**Status:** Privilege inventory verified; no anonymous execution found for these 28 functions; behavioral authorization testing and full restore remain outstanding.
