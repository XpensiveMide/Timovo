# TIMOVO Vehicle Data, Evidence and Access-Control Gap Audit — 2026-12-10

## Scope
Read-only inspection of the live Supabase schema, constraints, RLS policies and private Storage bucket configuration. This audit supports the vehicle-approval roadmap. No data, SQL, policies, Storage objects or deployments were changed.

## Verified live schema

### `public.vehicles`
Current columns:
- `id` UUID primary key.
- `driver_id` UUID not null, references `drivers(id)` with cascade delete.
- `vehicle_type` text not null; allowed values currently `car`, `motorcycle`, `van`, `truck`.
- `make`, `model`, `plate_number` are nullable text.
- `created_at` timestamptz not null, default now().
- `plate_number` has a unique constraint.

Missing from the current table: colour, passenger-facing photo, year, capacity, per-vehicle approval state, evidence expiry/revocation, inspection state and vehicle revision/version.

### `public.driver_verification_documents`
Current columns:
- `id`, `driver_id`, `document_type`, `object_path`, `review_status`, `review_note`, `submitted_at`, `reviewed_at`, `reviewed_by`.
- Document types are limited to `identity`, `drivers_license`, `vehicle_registration`, `insurance`.
- Review states are `pending`, `approved`, `rejected`.
- The object path must begin with the driver's UUID.
- The row is linked to a driver, not a vehicle. There is no vehicle foreign key, evidence expiry date or explicit revocation timestamp.

Consequently, an approved vehicle-registration or insurance document currently proves only that a document was reviewed for a driver record; it does not establish which of that driver's vehicles the document belongs to.

### `public.bookings`
Vehicle-related fields currently returned by metadata inspection:
- `vehicle_type` text nullable.
- `driver_id` UUID nullable.
- `driver_arrived_at` timestamptz nullable.

There is no booking-bound `vehicle_id`, passenger approval status, assignment revision or vehicle identity snapshot.

## Verified access controls

### Table RLS
RLS is enabled on `vehicles`, `driver_verification_documents` and `bookings`.

- Drivers can insert and view their own vehicle rows.
- Drivers can update their own vehicle rows.
- No passenger-facing direct SELECT policy for `vehicles` was present in the returned policy list; passenger vehicle details are currently provided through the assigned-driver RPC.
- Drivers can insert and view their own verification document rows.
- Admin allow-listed users can view all driver verification document rows and update review decisions. The update policy requires admin membership and a reviewed status, reviewer identity and review timestamp.
- Booking SELECT permits customer/assigned driver access and eligible local drivers to see pending bookings. Booking INSERT is limited to an authenticated user's own pending booking with no assigned driver.

### Private Storage
- The `driver-documents` bucket exists and is configured as private.
- Relevant object policies returned:
  - Drivers can upload objects under a first-level folder matching their authenticated user UUID.
  - Drivers can view their own objects under that folder.
  - Admin allow-listed users can view objects in the bucket.
- The current folder convention is driver-scoped, not vehicle-scoped.

These are useful existing protections and should be preserved. A future vehicle-evidence design must retain private bucket access and enforce the vehicle/driver relationship on metadata rows; it must not expose private document URLs or paths to passengers.

## Engineering implications
1. Vehicle evidence must be attributable to a specific vehicle. Add a vehicle relationship to new evidence records or introduce a dedicated vehicle-evidence table. Preserve existing driver-level identity/licence documents separately.
2. Existing vehicle-registration/insurance rows cannot safely be assigned to a particular vehicle by guesswork. Treat them as legacy driver-level evidence until an authorized reviewer re-verifies and links them.
3. Add passenger-facing vehicle colour and an optional approved vehicle photo as distinct safe identity fields. Do not make photo presence a hard blocker until the product decides it is mandatory and a secure upload/review workflow exists.
4. Add an immutable booking assignment revision and exact vehicle foreign key/snapshot. Do not use `created_at DESC LIMIT 1` to infer the passenger-approved vehicle.
5. Do not add a passenger direct SELECT policy to all vehicle or evidence records as a shortcut. Continue using a narrowly scoped RPC that checks booking ownership and returns only approved safe identity facts.
6. Consider whether the current unique constraint on nullable plate numbers is appropriate for the intended fleet onboarding rules. PostgreSQL permits multiple NULL values under a normal unique constraint; the final policy should define when a plate is required by vehicle category.
7. The current vehicle type enum-like check may need extension for future service classes, but do not broaden it until the product defines which vehicle classes are accepted for rides, express delivery, logistics and executive service.
8. Preserve the existing driver-scoped upload path for legacy driver documents. A new vehicle-scoped path must be designed with its own ownership checks; changing the existing path abruptly could break uploads.

## Recommended safe product defaults — proposals, not approvals
- **Exact vehicle required:** every driver offer must identify one specific vehicle before passenger acceptance.
- **Passenger identity display:** show vehicle type, make, model, colour, plate number and (when approved) a vehicle photo.
- **Evidence privacy:** passenger sees verification state and safe vehicle facts only, never raw document images, storage paths or reviewer notes.
- **Approval gate:** approval applies to one booking assignment revision; replacement requires fresh passenger approval.
- **Missing facts:** if a required identity fact is missing, block that vehicle from new assignments rather than display guessed or blank information as verified.
- **Legacy bookings:** do not silently bind a vehicle to already accepted/arrived trips. Use a documented support-assisted path.
- **Evidence expiry:** require re-review when a required document expires; do not assume an expiry date when none is recorded.
- **Photo:** recommended for trust and recognition, but keep optional for the first secure data migration unless product confirms it as mandatory.
- **Plate rules:** require a plate for road-registered vehicles; define a lawful, vehicle-category-specific exception for motorcycles or special classes only after local operational/legal review.

## Decisions still needed
1. Which vehicle classes and subtypes should TIMOVO accept in each service category?
2. Which documents are mandatory for each class, and what expiry periods apply?
3. Who can approve vehicle evidence, and what is the re-review/revocation process?
4. Is a passenger-facing vehicle photo mandatory at launch or an improvement after the first pilot?
5. What exact policy applies when a passenger declines the assigned vehicle?
6. How should existing assigned trips be handled during rollout?

## Explicit non-actions
No SQL was applied, no migration file was created, no table or policy changed, no Storage object was read or copied, no secret was accessed, no booking/driver data was modified, and no deployment occurred.
