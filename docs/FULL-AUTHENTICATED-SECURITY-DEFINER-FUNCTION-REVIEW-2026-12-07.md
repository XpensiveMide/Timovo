# TIMOVO — Full review of authenticated-callable SECURITY DEFINER functions

**Date:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Branch:** `feature/timovo-live-trip-map`  
**Method:** Read-only retrieval of complete live function definitions from PostgreSQL catalogs. No customer/driver records were queried. No grants, functions, settings, data, or deployments were changed.

## Executive result

All 17 public SECURITY DEFINER functions callable by `authenticated` were retrieved and reviewed. All 17 use an empty function-level `search_path` setting. The function definitions generally derive the acting user from `auth.uid()`, and the inspected admin functions check membership in `public.admin_users` internally.

This is a meaningful positive baseline, but it is not a penetration test or proof of complete safety. The following functional gaps remain material.

## Function inventory and review

| Function | Caller/authorization check observed | Review result |
|---|---|---|
| `admin_review_trip_safety_report` | Signed-in user must exist in admin_users | Admin gate present; status transition graph is too permissive (see P1) |
| `admin_set_driver_verification` | Signed-in admin membership | Admin gate present; checks four approved document types and existence of a vehicle, but not vehicle approval state |
| `admin_set_service_city_active` | Signed-in admin membership | Admin gate present; disabling city forces matching drivers offline |
| `customer_accept_driver_offer` | Booking must belong to caller; locks booking and driver; pending offer; approved/available driver; active matching city | Strong ownership/locking baseline; no vehicle approval or exact vehicle binding |
| `customer_cancel_assigned_booking` | Booking must belong to caller; locks booking; accepted/arrived only; reason bounded | Ownership/state checks present; driver availability restoration and financial consistency require separate lifecycle handling |
| `customer_cancel_pending_booking` | Booking must belong to caller; locks booking; pending/unassigned only; reason bounded | Ownership/state checks present; cancellation side-effects need integration tests |
| `customer_get_assigned_driver_details` | Booking must belong to caller and be accepted/arrived/in_progress | Ownership check present; vehicle selection is unsafe for exact-trip identity (P1) |
| `driver_cancel_assigned_booking` | Booking must be assigned to caller; locks booking; accepted/arrived only; reason bounded | Ownership/state checks present; driver availability restoration and financial consistency require separate lifecycle handling |
| `driver_set_availability` | Caller is the driver row; approved driver, vehicle row, valid arrangement, active service city required to go online | Caller scoping present; vehicle is not separately approved (P1) |
| `driver_set_service_area` | Caller must have a driver row; requested city/state must exist | Caller scoping present; updates only caller's row and forces offline |
| `driver_set_vehicle_arrangement` | Caller must have a driver row; enum allowlist | Caller scoping present; setting no_vehicle forces offline |
| `driver_update_trip_status` | Booking must be assigned to caller; locks booking; enforces accepted → arrived → in_progress → completed | Strong ownership/state baseline; test duplicate/concurrent requests |
| `get_my_trip_rating_summary` | Requires signed-in caller; returns aggregate for caller as reviewee | User-scoped aggregate; verify only intended review rows are included |
| `get_trip_counterpart_profile` | Requires caller to be customer or assigned driver on accepted/arrived/in_progress/completed booking | Participant check present; completed-trip access has no time boundary (P2) |
| `get_trip_counterpart_reputation` | Requires caller to be participant on accepted/arrived/in_progress/completed booking | Participant check present; completed-trip access has no time boundary (P2) |
| `submit_trip_review` | Requires completed booking and caller to be one of its two participants; rating/comment bounded; unique violation handled | Strong participant check; verify database unique constraint and abuse/report moderation |
| `submit_trip_safety_report` | Caller must be customer or assigned driver; category and description bounded | Participant check present; emergency escalation and duplicate/report-abuse handling remain separate gaps |

## Prioritized findings

### P1 — Safety-report moderation permits direct status jumps

`admin_review_trip_safety_report` accepts any of `under_review`, `resolved`, or `dismissed` from the caller. It does not enforce a transition graph such as open → under_review → resolved/dismissed, nor require a reason for resolution/dismissal. It records reviewer and timestamp, but no append-only history of every transition was established by this function.

**Required remediation:** define allowed transitions; require an explanatory resolution/dismissal note; record each decision in an append-only admin audit event; preserve original report evidence; test invalid jumps and concurrent reviewer actions. Emergency/urgent reports need a separate escalation workflow and staffed response.

### P1 — Exact vehicle identity is not bound to a booking

`customer_get_assigned_driver_details` selects the driver's most recently created vehicle row. The booking does not provide an immutable vehicle identifier in this function's lookup. If a driver adds or changes vehicles after a booking is accepted, the passenger could be shown details for a different vehicle than the one intended for pickup.

The offer acceptance and availability functions also check for the existence of a vehicle row, not a separately approved vehicle.

**Required remediation:** add a vehicle approval lifecycle and bind the exact approved vehicle ID plus a passenger-visible identity snapshot to the booking at acceptance. Material changes must require reapproval and explicit passenger consent before substitution. Never silently replace the displayed vehicle with the driver's latest vehicle.

### P1 — Going online requires a vehicle record, not an approved vehicle

`driver_set_availability(true)` checks driver approval, an existing vehicle row, vehicle arrangement, and active service city. It does not check vehicle-specific verification status, document expiry, or approval/revocation state because the live vehicle model does not expose that complete lifecycle.

**Required remediation:** implement server-enforced vehicle pending/approved/rejected/suspended states, reviewer metadata, required current documents, and reapproval on material changes. Make availability and offer acceptance require an approved active vehicle. Coordinate this with booking vehicle binding rather than applying an isolated SQL patch.

### P2 — Trip counterpart profile and reputation access has no post-trip expiry

`get_trip_counterpart_profile` and `get_trip_counterpart_reputation` permit either participant to retrieve counterpart information for completed trips indefinitely, subject to the booking row remaining. The functions return profile details/reputation aggregates and do not apply a time-based cutoff.

**Required remediation:** define a privacy period for post-trip access, limit profile detail to what is necessary, and test expiry. Keep legally required safety/report evidence under a separately controlled retention policy; do not erase evidence simply to enforce ordinary profile expiry.

### P2 — Cancellation does not itself restore driver availability

The customer and driver cancellation functions update booking and pending offer statuses, but do not set the assigned driver's availability back to true. This may be intentional to prevent unsafe automatic re-dispatch, but it can leave a driver offline until a separate action. Availability must not be restored automatically during an unresolved safety incident.

**Required remediation:** define explicit post-cancellation states. For ordinary non-safety cancellation, offer the driver a clear return-online action after confirming the trip is closed. For safety-related cancellation, preserve the driver's offline state pending review. Test fare/payment/refund and driver availability as one lifecycle.

### P2 — Operational state and authorization tests are still required

The definitions contain useful caller and state checks, but source inspection does not prove they resist all IDOR, concurrency, race, and role-escalation attempts. Some helper calls use unqualified built-ins such as `set_config`; with an empty search path these resolve through PostgreSQL's implicit system catalog lookup, but future code should schema-qualify built-ins consistently for clarity.

**Required tests for each callable function:**
- Anonymous caller is denied.
- Wrong customer, wrong driver, and unrelated participant are denied.
- Non-admin cannot call admin operations.
- Valid intended caller succeeds.
- Null, malformed, oversized, and out-of-range arguments are rejected.
- Repeated and concurrent calls cannot bypass state transitions.
- Responses reveal only the minimum required information.
- RLS remains effective for direct table/API access outside the RPC.

## Safe remediation order

1. Recover authoritative migration history and establish a verified database + Storage backup/restore path.
2. Design vehicle approval and immutable booking-to-vehicle binding as one coordinated schema/RPC/frontend change.
3. Tighten safety-report moderation transitions and add append-only reviewer history.
4. Define post-trip profile access expiry and separate legal/safety evidence retention.
5. Define cancellation return-to-online behavior without unsafe automatic dispatch.
6. Add automated tests for all 17 functions, including concurrency and unauthorized callers.
7. Re-run Supabase advisors and repeat the complete function review after changes.

## Launch decision

**NO-GO for public ride operations and live payments.** The review confirms useful authorization checks, but vehicle approval/binding, safety moderation workflow, backup/restore, payment integrity, operational safety response, and real-device testing remain release blockers.

## Verification boundary

This was a read-only review of function definitions and catalog permissions. It did not execute the functions, run exploit tests, inspect user records, modify production, or deploy code. Findings describe the definitions observed at audit time.
