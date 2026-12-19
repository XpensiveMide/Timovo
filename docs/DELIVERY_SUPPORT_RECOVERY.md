# TIMOVO Express & Logistics Support Recovery

## Purpose

Define a safe, auditable support workflow for an Express or Logistics booking whose driver records `failed_delivery`. This document is a design specification only; it does not change booking state or grant recovery permissions.

## Non-negotiable rules

- A driver cannot reopen a failed delivery by inserting another tracking event.
- A passenger cannot change delivery milestones or authorize a retry.
- A failed delivery is not a completed delivery. Never show proof of delivery for it.
- Preserve the original delivery events and notes. Never rewrite or delete the failed event to make a retry appear continuous.
- Recovery requires a separately authenticated administrator action protected by the existing administrator MFA checks.
- Never automatically reassign a driver, create a new trip, charge the passenger, or change a fare as a side effect of opening a support case.
- All recovery operations must be transactional and leave an audit trail.

## Current read-only queue boundary

The first Control Tower queue intentionally reads the booking's `created_at` value and labels it **Booking created**. That timestamp is not the time the driver recorded `failed_delivery`. The current delivery-event SELECT policy grants event history to the booking's passenger and assigned driver, not administrators. Do not broaden that participant policy or query event notes from the browser to obtain a failure timestamp. If support later needs the exact failure time, expose only the minimum event metadata through a narrowly scoped administrator MFA-protected RPC after checking the hardened admin authorization pattern. Keep event notes, coordinates, proof paths, recipient details, and proof URLs out of the initial queue.

## Proposed support case lifecycle

1. **Needs review** — a case is created or surfaced when a booking enters `failed_delivery`.
2. **Under review** — an authorized administrator records that they have taken ownership of the case.
3. **Decision recorded** — administrator records one of: `retry_same_driver`, `reassign_driver`, `return_to_sender`, or `close_no_retry`.
4. **Action pending** — a separate authorized operation performs the selected action after checking booking eligibility, driver/vehicle readiness, passenger notification requirements, and any fare implications.
5. **Resolved** — outcome and timestamps are retained; original delivery history remains immutable.

A decision record is not itself permission to mutate the booking. Execution must be a separate operation with fresh authorization and eligibility checks.

## Data model to evaluate before implementation

Prefer a dedicated `delivery_support_cases` table rather than adding administrative fields to `bookings`. Suggested fields:

- `id` UUID primary key
- `booking_id` UUID foreign key
- `status` constrained to the case lifecycle above
- `decision` constrained to the four supported decisions
- `opened_at`, `updated_at`, `resolved_at`
- `assigned_admin_id` UUID
- `admin_note` private, length-limited
- `resolution_note` private, length-limited
- `version` integer for optimistic concurrency

Do not copy recipient phone numbers, addresses, or proof images into the support table. Join only the minimum booking fields needed for an authorized support view.

## Authorization and privacy

- Enable RLS; deny direct client INSERT/UPDATE/DELETE on the support table.
- Expose reads only to administrators who pass the existing MFA gate.
- Follow the hardened administrator RPC pattern already used in `20261214160000_harden_admin_safety_report_review_concurrency.sql` and `20261218070000_add_admin_auth_security_event_feed.sql`: call `public.assert_admin_mfa()`, then explicitly verify `auth.uid()` is non-null and exists in `public.admin_users`. Do not rely on the older `is_admin_aal2()` helper alone.
- Use narrowly scoped SECURITY DEFINER RPCs with an empty `search_path`, explicit role checks, and fixed table references.
- Validate that the referenced booking is Express/Logistics and currently `failed_delivery`.
- Use row locks and a version check to prevent two administrators resolving the same case concurrently.
- Keep internal notes invisible to passengers and drivers.
- Do not make the private proof bucket public. Failed-delivery cases must not reveal delivered-proof URLs.

## Retry and reassignment safeguards

Before a retry or reassignment can execute:

- Verify the booking has not been cancelled or otherwise closed.
- Verify passenger consent/notification requirements and destination/recipient details.
- Verify the selected driver is active, eligible, and has an approved vehicle for the service area.
- Re-check the fare and payment state; do not silently alter either.
- Record the new attempt as a distinct, linked delivery attempt or booking. Do not erase the failed attempt.
- Require a fresh pickup confirmation and fresh proof of delivery for any later successful attempt.

If the existing schema cannot represent a distinct retry without weakening the immutable event history, create a new linked attempt record rather than resetting `delivery_status` on the original booking.

## Required automated tests

1. Non-admin cannot list, read, create, update, or resolve support cases.
2. Admin without a current MFA verification cannot access support operations.
3. Driver and passenger cannot create or edit administrative decisions.
4. A case cannot be opened for a normal ride or a non-failed delivery.
5. Two admins cannot resolve the same case using a stale version.
6. A retry decision alone does not alter the booking, driver, fare, or payment state.
7. Cancelled bookings cannot be retried.
8. Reassignment rejects unapproved drivers or vehicles.
9. The original `failed_delivery` event remains present and unchanged after resolution.
10. Failed delivery never exposes a delivered proof image.
11. A later successful attempt requires its own pickup and delivered proof events.
12. All tests run against disposable local Supabase, never production.

## Rollout boundary

Implement in a separate feature branch after the current delivery migration and replay checks are green. Do not apply migrations to production, merge the pull request, or enable recovery actions in a live environment without explicit approval and isolated staging verification.
