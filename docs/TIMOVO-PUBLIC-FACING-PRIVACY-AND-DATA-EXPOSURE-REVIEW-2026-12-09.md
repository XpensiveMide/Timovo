# TIMOVO Public-Facing Privacy and Data Exposure Review — 2026-12-09

## Scope and method
Read-only review of the current Supabase catalog/RLS policy definitions and the `index.html` application source on `feature/timovo-live-trip-map`. No user rows, profile values, phone numbers, booking contents, messages, precise coordinates, documents, or object bytes were queried. No test accounts, simulated requests, policy changes, SQL writes, code edits, deployments, or account changes were performed.

This is a static configuration/source review, not a penetration test. RLS behaviour was not exercised with separate passenger, driver, anonymous, and administrator sessions.

## Executive summary
The current policy model provides several useful privacy boundaries:
- Profiles are readable and editable only by their owner through the direct table policies inspected.
- Driver records are readable by the driver themselves and administrators through the inspected direct table policy; the application does not directly list other drivers' profile rows.
- Vehicle records are directly readable by their owning driver through the inspected SELECT policy.
- Notifications are scoped to the authenticated user's own rows.
- Trip chat reads are limited to the passenger and assigned driver for that booking; inserts require an active assigned trip and sender identity to match the caller.
- Trip reviews are scoped to reviewer, reviewee, and administrators.
- Driver live-location reads are limited to the driver and the customer assigned to the active trip.

However, the pending-booking policy grants eligible drivers SELECT access to entire booking rows for pending requests in their active operating area. The app UI selects only a small subset of columns, but a user with direct authenticated API access is not limited to those selected columns. This is the highest-priority data-minimisation concern found in this review.

## Findings

### PRIV-01 — Pending-booking RLS exposes all columns to locally eligible drivers
**Priority: High — design correction before public launch; not confirmed exploited.**

The SELECT policy on `public.bookings` allows:
- the booking's customer;
- the booking's assigned driver; or
- any driver whose driver row is approved and available, whose operating state/city matches the pending booking, and whose city is active in `service_cities`.

The browser's available-jobs query selects only `id, service_type, pickup, destination, city, state, status, created_at`. That is a UI choice, not a column-level security boundary. The policy itself grants row access to the whole booking record for qualifying drivers, and authenticated table privileges include SELECT. A qualifying driver using the API directly may therefore request other booking columns, including customer UUID and any additional/future fields on the row.

**Recommendation:** Replace broad direct pending-booking row access with a minimal, purpose-built dispatch RPC or a narrowly scoped security-invoker view / dedicated dispatch table. Return only the fields a nearby eligible driver needs to decide whether to offer: booking identifier, service category, approximate pickup/destination information appropriate to dispatch, vehicle requirement, and creation time. Keep customer identity, contact details, internal notes, payment metadata, cancellation details, and other non-dispatch fields unavailable until assignment and only where operationally necessary. Confirm the design against Postgres/Supabase view and function security semantics, then test with two unrelated drivers in an isolated restored project. Do not change production policy until backup/restore and test gates are complete.

### PRIV-02 — Public profile-photo bucket makes any known object URL public
**Priority: Medium — product/privacy decision required.**

The `profile-photos` bucket is public. The app uploads photos under a user-ID folder and stores a public URL in the user's own profile. The profile RLS policy inspected does not allow other users to read profile rows directly, and the current app code only loads the signed-in user's profile for editing. This limits ordinary app discovery of another user's photo URL, but it does not make the object private: anyone who obtains a public object URL can retrieve that photo.

**Recommendation:** Decide whether profile photos are intentionally public and obtain clear user consent. If photos should be visible only to trip participants, switch to a private-bucket design with narrowly scoped signed URLs only after designing the required profile/participant access path and testing it. Do not simply make the bucket private now; that could break existing profile-photo rendering. Define deletion/replacement and stale-photo cleanup too.

### PRIV-03 — Driver phone number is returned to the assigned passenger during an active trip
**Priority: Medium / expected operational disclosure; document and constrain.**

The SECURITY DEFINER function `customer_get_assigned_driver_details(p_booking_id)` verifies the caller is the customer who owns the booking and requires an assigned active trip. It returns driver name, phone, verification flag, and vehicle details. The front end displays a direct `tel:` link. The authorization check is a meaningful boundary, and this is a plausible safety/coordination need. However, a direct phone number is personal data and can be retained or shared outside TIMOVO.

**Recommendation:** Make the disclosure purpose and timing clear to drivers during onboarding. Consider an in-app relay/masked-call option only if it can be implemented at zero cost and reliably; do not promise it until available. Keep this function restricted to the owning passenger and active trip, and test wrong-customer, unrelated booking, unassigned, completed, and cancelled booking cases in isolation.

### PRIV-04 — Chat history remains readable to trip participants after completion
**Priority: Low / retention policy decision.**

The `trip_messages` SELECT policy allows the booking's passenger or assigned driver to read messages without limiting booking status. INSERT is restricted to active assigned trips. This means old participants can still read their chat history after the trip ends.

**Recommendation:** Decide and publish a retention period and access policy for completed-trip chat. Consider a defined retention window and a controlled support/legal hold process. Do not remove access until retention, dispute, and safety evidence requirements are decided.

### PRIV-05 — Driver location history remains readable to the driver; passenger visibility is active-trip scoped
**Priority: Low / expected owner access; retention decision required.**

The location SELECT policy allows a driver to read their own location rows. A passenger can read only the assigned driver's rows for their own booking while status is accepted, arrived, or in progress. This is a sound live-trip boundary in the inspected policy. The driver can still retrieve their own historical location records unless separately cleaned up.

**Recommendation:** Set a retention/deletion schedule for location history and test that passenger access stops immediately when a trip becomes completed/cancelled. Do not assume cleanup succeeds merely because the UI stops displaying the map.

### PRIV-06 — No general public profile directory was found in the inspected source/catalog
**Priority: Informational.**

No public profile view was returned by the inspected public-schema view inventory. The current front-end profile loader selects only the signed-in user's `full_name`, `phone`, and `avatar_url` using their own user ID. Direct `profiles` SELECT policy is owner-only. Driver and vehicle direct SELECT policies inspected are likewise owner/admin or owner-only. This does not rule out every possible exposure path (for example, other RPCs or future endpoints), but no general public directory was identified in this review.

## Positive controls observed
- `profiles`: SELECT and UPDATE policies require `id = auth.uid()`.
- `drivers`: SELECT policy requires own driver ID or admin membership.
- `vehicles`: SELECT policy requires `driver_id = auth.uid()`.
- `notifications`: SELECT and UPDATE are limited to `user_id = auth.uid()`.
- `trip_messages`: SELECT requires passenger or assigned-driver participation; INSERT additionally requires sender ID to match the caller and an active assigned booking.
- `trip_reviews`: SELECT policies separately scope admin, reviewee, and reviewer.
- `driver_locations`: passenger SELECT requires their own booking, assigned driver match, and active trip status.
- `customer_get_assigned_driver_details`: checks `auth.uid()`, booking ownership, and active assigned-trip status before returning driver contact/vehicle information.
- The client uses a publishable Supabase key, not a service-role key, in the inspected HTML. No secret key was observed in that file.

## Required isolated tests before any implementation
1. Anonymous request cannot read profiles, driver records, vehicles, bookings, messages, reviews, or locations.
2. Passenger A cannot read Passenger B's profile, bookings, notifications, messages, reviews, or location history.
3. Driver A cannot read Driver B's profile, vehicles, private documents, assigned trips, or locations.
4. Approved/available Driver A can see only the minimum dispatch fields for pending requests in their active city; cannot fetch customer UUID, phone, payment metadata, or unrelated columns.
5. Driver A cannot see pending requests in another city, inactive city, or after going offline/revoked.
6. Passenger can receive assigned driver phone only for their own active trip; wrong customer and inactive trip states are denied.
7. Passenger cannot read live location after completion/cancellation; driver location history follows the approved retention schedule.
8. Trip chat reads and writes follow the final retention/status policy.
9. Profile photo visibility matches the user's explicit consent and intended audience; old URLs and replacement/deletion are handled correctly.
10. Test all cases with independent synthetic users on a restored isolated project, with logs/evidence and rollback.

## Status and restrictions
- Static review only; no adversarial API calls or cross-account access tests.
- No personal user rows or content were retrieved.
- No production schema, RLS policy, table grant, function, storage bucket, object, account, payment, secret, deployment, or infrastructure was changed.
- TIMOVO's full database/Auth/Storage backup and isolated restore remain incomplete. Therefore, no production privacy fix should be applied yet.
- Work remains on the feature branch; production branch `main` was not changed.
