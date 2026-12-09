# TIMOVO Public-Facing Privacy and User-Data Exposure Review — 2026-12-09

## Scope and method
Read-only inspection of current Supabase public-schema RLS policies, relevant table columns, selected SECURITY DEFINER RPC definitions, and the feature-branch `index.html` data queries. No user rows, booking records, messages, phone numbers, exact locations, reports, or account data were queried. No synthetic access tests were run.

## Executive summary
The current design has several useful privacy boundaries:
- Profiles are not directly readable by other ordinary users through the profiles table; users can read/update only their own profile row.
- Driver records are readable by the driver themselves and administrators, not all authenticated users.
- Vehicle records are readable by their owner driver, not all authenticated users.
- Notifications are restricted to their recipient.
- Safety reports are restricted to the reporter and administrators.
- Live driver location is visible to the driver and the assigned passenger only while the booking is accepted, arrived, or in progress.
- Trip counterpart profile RPC returns limited identity/reputation fields and does not return phone numbers.
- Passenger-facing driver contact details are returned only by an ownership-checked RPC for the passenger's assigned active trip.

Important privacy issues and decisions:
1. **Pending booking column exposure:** eligible local drivers can read pending booking rows through table-level SELECT. RLS restricts which rows they see, but does not restrict which columns they can request. Therefore a driver can request fields beyond the small projection used by the current UI, including the passenger's `customer_id` UUID and all other columns on that row. A narrow server-side dispatch projection/RPC or column-level privileges should replace broad pending-row reads after testing.
2. **Precise pickup/destination exposure:** eligible drivers can see pending booking pickup and destination details before they submit an offer. This may be operationally necessary, but TIMOVO should decide whether to reveal an exact street address immediately or first show a coarse pickup area and reveal precise details only after passenger acceptance.
3. **Completed-trip message retention:** participants can continue reading message history after a trip completes. This may support disputes, but there is no documented retention period or user-facing explanation in the reviewed policies.
4. **Driver's own location history:** drivers can read their own stored location rows, including old trip rows if retained. Passengers are restricted to active assigned trips. Define a retention/deletion schedule for location data.
5. **Public profile images:** profile photos are intentionally public. The counterpart-profile RPC returns avatar_url, and the public Storage bucket permits anyone with the URL to retrieve the image. Users must understand this is public, not private.
6. **Passenger phone visibility:** the assigned-driver details RPC returns the approved driver's name and phone to the passenger for an active assigned trip. The counterpart-profile RPC does not return the passenger's phone to the driver. This asymmetry may be intentional; decide whether in-app messaging/voice relay should be preferred to exposing personal phone numbers.

## 1. Profiles and identity
RLS on `profiles`:
- SELECT: `id = auth.uid()`.
- UPDATE: `id = auth.uid()`.
- No general authenticated or anonymous SELECT policy found.

The frontend profile query selects full_name, phone and avatar_url only for the signed-in user's own ID. The counterpart-profile SECURITY DEFINER RPC, after confirming the caller is one of the two participants in an accepted/arrived/in-progress/completed booking, returns only:
- full name (or a generic fallback),
- avatar URL,
- role,
- verified-driver boolean,
- average rating and rating count.

It does not return the counterpart's phone number. This is a useful minimization boundary. However, because avatar URLs are public, they are not private identity evidence.

## 2. Driver and vehicle records
- Drivers SELECT: own driver row or admin allow-list.
- Vehicles SELECT: own vehicle rows only.
- The frontend reads a driver's own application/operating details and own vehicle details.
- Customer-facing driver identity is obtained through the assigned-driver RPC rather than broad direct reads of the drivers or vehicles tables.

The assigned-driver RPC verifies that the booking belongs to the caller and is currently accepted, arrived or in progress. It returns the driver's name and phone, vehicle make/model/type and plate number, and an approved flag. It does not return driver's verification documents.

Known related integrity issue: the RPC selects the driver's most recently created vehicle rather than a vehicle explicitly bound to the booking. That is covered in the earlier vehicle assignment design review and remains unresolved.

## 3. Booking privacy and dispatch exposure
RLS on `bookings`:
- Passenger may insert only their own pending, unassigned booking.
- Passenger may read their own bookings.
- Assigned driver may read bookings assigned to them.
- An approved, available driver in the active matching service city may read pending bookings in their operating area.

This is useful row-level dispatch scoping. However, the authenticated role has table-level SELECT access. PostgreSQL RLS filters rows, not columns. The driver UI requests only a short list of pending-booking fields, but a driver using the API directly can request other columns from the same eligible pending rows, including `customer_id` and the rest of the booking row.

Recommended correction:
- Provide a narrow server-side dispatch RPC/view that returns only the minimum fields required for a driver to evaluate and offer on a request.
- Avoid granting broad direct SELECT to pending booking rows unless column-level access has been deliberately designed and tested.
- Consider a two-stage location reveal: coarse pickup zone before acceptance; exact pickup/drop-off details only to the assigned driver after passenger acceptance, where operationally practical.
- Test the current offer, cancellation and acceptance flows before changing grants or RLS; the app depends on current booking visibility.

## 4. Live location
RLS:
- Driver can INSERT/UPDATE own location only.
- Driver can DELETE own location rows.
- Driver can SELECT own location rows.
- Passenger can SELECT location only when the booking's driver and customer match the row and the booking status is accepted, arrived or in_progress.

The database trigger also checks that the caller is the driver, driver is approved and the location row belongs to an active assigned trip.

This is a good active-trip boundary. Remaining policy decision: how long should TIMOVO retain location history after trip completion, and should the driver dashboard show historical coordinates indefinitely? No location rows were read.

## 5. Messages, notifications, reviews and safety reports
### Messages
- INSERT: only the sender who is a passenger or assigned driver on an active trip.
- SELECT: only the booking's passenger or assigned driver.
- The SELECT policy does not expire when the trip completes. Completed-trip participants can still read past message history.
- No direct update/delete policy was found in the inspected RLS policy set.

Set a clear retention period and explain that messages may be retained for safety, support and dispute resolution. Consider controlled deletion/anonymization after the retention window while preserving legally necessary incident evidence.

### Notifications
- Users can SELECT and UPDATE only their own notifications.
- The frontend filters by the signed-in user and limits the list to the latest 30.
- No client INSERT policy was found.

### Reviews
- SELECT is limited to administrators, reviewees and reviewers.
- The counterpart reputation/profile RPC returns aggregate average and count for the other trip participant.
- Review submission requires a completed trip and one of its two participants.

### Safety reports
- SELECT is limited to administrators and the reporter.
- The frontend admin queue reads sensitive report details; it is not available to ordinary users through the table's RLS policies.
- No report rows were read.

## 6. Phone number and communication exposure
The passenger-facing assigned-driver RPC returns the approved driver's phone number only after verifying booking ownership and active assignment. The general counterpart-profile RPC does not return phone numbers. The inspected driver UI does not directly query other users' profiles.

This protects passenger phone numbers from broad profile reads. Product decision required: if TIMOVO wants both sides to contact each other, prefer an in-app voice/call relay that avoids exposing personal phone numbers. Do not add unrestricted profile-phone access.

## 7. Prioritized actions
1. Design and test a narrow pending-booking dispatch projection/RPC to prevent direct column overexposure. Keep the driver's offer workflow intact.
2. Decide when exact pickup/destination addresses become visible; minimize pre-acceptance exposure where possible.
3. Decide retention periods for trip messages, driver location history, notifications and completed-trip data; document them in the privacy notice.
4. Make public profile-photo status clear to users and provide a simple replace/remove flow consistent with the profile-photo bucket policies.
5. Decide whether to use in-app voice relay rather than exposing passenger phone numbers.
6. Resolve booking-specific vehicle identity before launch so passenger-facing vehicle details cannot drift to another vehicle.
7. Run synthetic two-passenger/two-driver/admin/anonymous tests in an isolated restored project, including attempts to query extra columns, other users' profile/phone, another trip's messages, stale location, safety reports and documents.
8. Complete database/Auth/Storage backup and isolated restore before any production grant, policy, RPC or schema changes.

## 8. Limits and no-change statement
- Static policy and code review only. No live user data or exact locations were queried.
- No authenticated test identities were used to attempt cross-account reads.
- No exploit, API probing or production behavior test was performed.
- No policies, grants, functions, table rows, accounts, messages, location records, Storage objects, secrets, Edge Functions, app code or deployments were changed.
- Full backup and isolated restore remain incomplete.
