# TIMOVO Passenger and Driver Account Privacy Review — 2026-12-09

## Scope and method

Read-only review of the `feature/timovo-live-trip-map` front end and the connected Supabase project's current public-schema RLS policies, selected RPC definitions, profile-photo bucket settings, and table grants. No user records were opened or changed. No schema, policies, storage settings, application code, or production deployments were modified.

This is a static configuration/code review, not a penetration test or a test using two real accounts.

## Findings

### 1. Profile table access is owner-only; role changes are guarded

- The `profiles` SELECT and UPDATE policies restrict access to the row whose `id = auth.uid()`.
- The profile editor loads and updates only the signed-in user's full name, phone, and avatar URL.
- Two profile update triggers prevent a user from changing their account role through the profile editor; one also protects account creation metadata.
- No public or other-user SELECT policy was found on `profiles`.

**Assessment:** Good baseline for private profile fields. The profile phone number is not directly exposed through the profile table's RLS policy.

### 2. Profile photos are intentionally public

- The `profile-photos` Storage bucket is public.
- It has a 5 MiB file-size limit and allows JPEG, PNG, and WebP.
- The front end validates the same MIME types and 5 MiB limit before upload.
- The trip-counterpart profile RPC returns an `avatar_url` to the other participant, and the front end renders that URL.

**Risk / product decision:** Anyone who obtains a public photo URL can retrieve that image; public-bucket URLs are not private trip-only links. This may be acceptable for profile pictures, but the app must tell users clearly that profile photos are public. Do not store identity documents, home addresses, or other private images in this bucket. If profile photos should be visible only to trip participants, migrate to a private bucket and issue short-lived signed URLs after authorization.

### 3. Trip-counterpart profile RPC is participant-gated

The `get_trip_counterpart_profile(p_booking_id)` function:
- Requires an authenticated user.
- Allows only the booking's customer or assigned driver.
- Allows profile access for accepted, arrived, in-progress, and completed trips.
- Returns only full name, avatar URL, role, verified-driver flag, and aggregate rating/count.
- Does not return the counterpart's phone number, email, or other profile fields.

**Assessment:** The function applies a useful participant boundary and minimizes the returned profile data. Confirm whether post-trip profile access should remain available indefinitely; if not, introduce a documented retention window.

### 4. Driver phone number is disclosed to the passenger only during an active assigned trip

The `customer_get_assigned_driver_details(p_booking_id)` RPC:
- Requires authentication and checks that the caller owns the booking.
- Requires an assigned driver and a booking in accepted, arrived, or in-progress status.
- Returns the driver's phone number and basic driver/vehicle details.

The current front end renders a `tel:` call link for the passenger. The counterpart-profile RPC does not expose the passenger's phone number to the driver.

**Assessment:** The access gate is appropriately narrow in intent. Consider masked/in-app calling before launch so neither party needs to expose a personal number. Also test that the phone number becomes unavailable immediately after cancellation or completion.

### 5. Critical vehicle identity mismatch remains unresolved

The driver-details RPC selects the driver's most recently created vehicle, not a vehicle selected and locked to the booking. The vehicles table has no colour or photo fields, and bookings has no vehicle_id.

**Risk:** If a driver has multiple vehicles or changes vehicle records, the passenger may be shown details for a different vehicle from the one arriving.

**Required before launch:** Implement an additive booking-bound vehicle assignment with immutable snapshots (type, make, model, colour, plate, photo), participant-only read access, driver proposal, passenger confirmation/rejection, and a server-enforced gate preventing arrival/start until the passenger confirms. Require reconfirmation after any vehicle change. Preserve historical bookings; do not guess/backfill old assignments.

### 6. Trip chat is participant-restricted, but retained after the trip

The `trip_messages` policies:
- Permit SELECT only when the signed-in user is the booking's customer or assigned driver.
- Permit INSERT only when the sender is the authenticated user, is a booking participant, the booking has an assigned driver, and status is accepted, arrived, or in-progress.
- Provide no direct UPDATE or DELETE RLS policy.
- The front end shows a read-only chat for non-active trips and enables composing only for active trips.
- The front end displays up to 50 messages and uses `textContent` to render message bodies, reducing HTML injection risk.

**Assessment:** Participant access and active-trip sending are sensible. Messages remain readable to participants after completion/cancellation, and no retention/deletion policy is visible in this review. Define a retention period, user-facing explanation, lawful safety-evidence hold rules, and an audited admin access process before launch. Add server-side message length limits and abuse/rate controls; the current 1,000-character limit is only a browser-side input limit.

### 7. Excessive table privileges on trip_messages

The `authenticated` role has table-level INSERT, SELECT, UPDATE, DELETE, TRUNCATE, REFERENCES, and TRIGGER grants on `trip_messages`, while RLS policies are defined only for SELECT and INSERT.

RLS does not govern TRUNCATE, and the unused table privileges are broader than the product's intended chat actions. PostgREST does not ordinarily expose arbitrary SQL/TRUNCATE as a normal table request, but these grants are still unnecessary privilege and should be removed as part of a reviewed least-privilege migration. Keep only the required operations and verify the resulting grants and RLS behaviour.

### 8. Pending-booking dispatch visibility exposes more columns than the UI displays

The bookings SELECT policy lets an approved, available driver in the matching active service area read pending bookings. The front end selects only the fields needed for the driver job card, but the authenticated role has table-level SELECT, and RLS is row-level rather than column-level.

**Risk:** A driver using the Data API directly can request other columns from every pending booking row they are eligible to see, including internal customer identifiers and lifecycle fields not shown in the UI. No customer phone or email column exists on bookings, and the profiles table itself remains owner-only.

**Required before launch:** Replace broad pending-booking table reads with a narrowly scoped dispatch view or RPC returning only the exact fields drivers need. Preserve customer/assigned-driver history access separately. Verify view security-invoker behaviour and grants; do not assume hiding fields in JavaScript is access control.

### 9. No direct profile contact details or private messages are exposed to unrelated accounts by the reviewed policies

- Profile SELECT is owner-only.
- Trip messages are participant-only.
- Safety reports are visible to the reporter and admins under the reviewed policies.
- Notifications are visible/updateable only by their owner.
- Trip reviews are visible to reviewer, reviewee, and admins.
- Vehicles are visible to their owner through the reviewed policy; the customer-facing driver details are provided by the guarded RPC.

These are positive controls, but they do not replace cross-account tests.

## Prioritized pre-launch work

1. **P0 — Vehicle identity:** booking-bound vehicle snapshot and explicit passenger approval; block arrival/start until confirmed.
2. **P0 — Dispatch data minimization:** narrow pending-booking driver access to a dedicated view/RPC with only necessary fields.
3. **P1 — Least privilege:** remove unused table grants from `trip_messages` (especially TRUNCATE, TRIGGER, REFERENCES, UPDATE, DELETE) and verify all grants.
4. **P1 — Public photo disclosure:** tell users profile photos are public or migrate to private storage with authorized signed URLs.
5. **P1 — Chat privacy:** publish retention rules, add server-side body limits and abuse/rate controls, and document admin access/audit.
6. **P1 — Contact privacy:** test driver phone disclosure boundaries and consider masked/in-app calling.
7. **P1 — Cross-account verification:** test customer A, customer B, assigned driver, unrelated driver, completed trip participant, cancelled trip participant, and admin. Confirm each can read only intended data.

## Test cases required

- Unrelated account cannot read another user's profile, phone, trip chat, notifications, reviews, or safety reports.
- A driver cannot read customer profile contact information or messages for a different booking.
- A driver can see only the minimum pending-booking dispatch fields.
- Customer can retrieve driver phone only for their own accepted/arrived/in-progress booking.
- Driver phone is denied after cancellation/completion.
- Trip chat insert is rejected for unrelated users, unassigned bookings, and non-active statuses; participants can read only their booking's history.
- Public profile-photo behaviour is clearly disclosed and no private document is stored in the public bucket.
- A vehicle change invalidates previous passenger approval and blocks trip start until the replacement vehicle is confirmed.

## Change log

- Review report only. No database, storage, user data, application source, branch deployment, or production settings changed.
