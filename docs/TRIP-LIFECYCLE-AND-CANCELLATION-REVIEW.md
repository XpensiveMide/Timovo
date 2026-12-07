# TIMOVO Trip Lifecycle and Cancellation Review

Review date: 2026-12-07

Scope: read-only review of deployed Supabase lifecycle RPCs/triggers and feature-branch frontend calls. No trips were changed, no driver availability was toggled, and no production code or schema was modified.

## Confirmed trip-state controls

- Driver status updates go through `driver_update_trip_status`, not direct client updates.
- The function locks the booking row and verifies that the caller is the assigned driver.
- It enforces the sequence:
  - `accepted` -> `arrived`
  - `arrived` -> `in_progress`
  - `in_progress` -> `completed`
- It writes server-side timestamps for arrival, trip start, and completion.
- Passenger cancellation is limited to the passenger's own assigned trip before it starts (`accepted` or `arrived`).
- Passenger cancellation of unassigned requests is limited to pending bookings.
- Driver cancellation is limited to the assigned driver's own trip before it starts.
- All cancellation RPCs require a 5–300 character reason, lock the booking row, mark it cancelled, and reject remaining pending offers.
- Status-change notifications are generated for the passenger and assigned driver.
- Completed/cancelled trips are removed from live-location sharing by the existing location cleanup trigger.

## Important reliability issue found

**Driver availability is not restored automatically after trip completion or pre-start cancellation.**

- Offer acceptance sets `drivers.is_available=false`.
- `driver_update_trip_status` marks a trip completed but does not set the assigned driver's availability back to true.
- `customer_cancel_assigned_booking` and `driver_cancel_assigned_booking` mark a trip cancelled but do not restore the assigned driver's availability.
- The driver must manually go online again through `driver_set_availability`. This is possible for an approved driver with an eligible vehicle and active operating area, but the app does not automatically return them to the available state.

This is a user-experience and dispatch reliability issue, not evidence that the driver can take multiple concurrent trips. A safe fix should only restore availability after verifying there are no other active trips for that driver and should respect the driver's explicit offline preference. A simple unconditional `is_available=true` update is not recommended.

## Payment/refund gap

The cancellation RPCs do not inspect payment attempts and do not initiate refunds. The payment system is not approved for live payments yet, and the booking schema reviewed has no explicit payment-state field. Before accepting real money, TIMOVO needs a defined cancellation/refund policy and a server-side process for:
- determining whether a payment succeeded,
- deciding refund eligibility and amount,
- requesting a provider refund securely,
- verifying refund completion by provider response/webhook,
- recording refund status idempotently,
- preventing a cancelled paid trip from appearing as unpaid or silently retaining funds.

Do not issue a refund based only on a client request or browser state.

## Required tests before release

1. Complete a trip and verify the driver is not left unexpectedly offline; test the driver's explicit offline preference.
2. Cancel an assigned trip as passenger before start; verify driver state and availability.
3. Cancel an assigned trip as driver before start; verify driver state and availability.
4. Attempt passenger cancellation after `in_progress`; it must fail.
5. Attempt driver cancellation after `in_progress`; it must fail.
6. Race cancellation against trip start; only one valid transition should win.
7. Confirm both parties receive correct notifications.
8. Confirm location rows and browser location watches stop after cancellation/completion.
9. When payment support is enabled, test paid cancellation, unpaid cancellation, partial/full refunds, duplicate refund requests, delayed webhooks, and provider failure.

## Release decision

Trip state transitions and pre-start cancellation authorization are server-enforced. However, automatic driver availability recovery and a complete payment/refund lifecycle remain unfinished. **Do not enable live payments or public launch until these issues are addressed and tested.**

## Change record

Read-only review only. No production database, deployed functions, customer bookings, driver availability, or payment records were changed.
