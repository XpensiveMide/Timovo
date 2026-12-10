# Vehicle Registration Form and Photo Storage Gap Audit — 2026-12-07

## Scope and safety

Read-only comparison of the current driver vehicle registration form, live `public.vehicles` schema, Storage buckets and object policies against the passenger vehicle identity-card requirement.

No production changes were made.

## Current driver form (feature branch)

The current form asks for:
- vehicle type;
- make;
- model;
- plate number.

The form inserts those four values directly into `public.vehicles` with the signed-in driver's ID. It does not collect vehicle colour, year, passenger capacity, vehicle photos, or a nominated vehicle evidence record. The success message says vehicle details were saved; this is not the same as vehicle approval.

Driver identity and safety documents are uploaded separately to the private `driver-documents` bucket and metadata is inserted into `driver_verification_documents`. Those records are not bound to a specific vehicle ID in the reviewed form flow.

## Live schema confirmed

`public.vehicles` currently contains only:
- `id` uuid;
- `driver_id` uuid;
- `vehicle_type` text;
- `make` text;
- `model` text;
- `plate_number` text;
- `created_at` timestamptz.

There is no colour, photo reference, year, passenger capacity, vehicle approval status or vehicle-specific document linkage.

## Storage configuration confirmed

- `driver-documents`: private; no bucket-level maximum file size and no allowed MIME-type list configured.
- `profile-photos`: public; 5 MiB maximum; JPEG, PNG and WebP allowed.
- Existing `profile-photos` object policies permit public reads and owner-scoped uploads/updates/deletes.
- Existing `driver-documents` policies permit drivers to upload/read their own folder and admins to read documents.

The profile photo bucket is not automatically an appropriate place for vehicle photos: vehicle evidence has a different privacy and approval lifecycle, and a driver's public profile image is not proof of vehicle identity. Do not put private registration evidence into a public bucket.

## Required implementation design

### Driver form
Add required colour and a controlled photo upload section:
- colour (required; normalized selection or bounded text);
- primary exterior photo (required for vehicle approval);
- additional front/side/rear photos as appropriate;
- optional year and passenger capacity only where needed for the service class;
- clear upload guidance and file-size/type restrictions.

Use a dedicated vehicle-photo storage namespace/bucket and object paths scoped to driver and vehicle IDs. Keep registration, insurance, lease and identity evidence private and separate from passenger-display images.

### Vehicle and evidence linkage
- Create/extend a vehicle record with colour and approved display-photo references.
- Link each vehicle-specific document/evidence record to the exact `vehicle_id`; retain driver-level identity/licence records separately.
- Track photo review status and who approved the displayed image.
- Re-review material changes (colour, plate, type, make/model and photos).
- Never allow the driver to set approval flags, approved photo references or reviewer metadata.

### Safe passenger display
- The passenger RPC must return only the exact vehicle bound to the accepted booking.
- Return colour, type, make/model, plate and approved display-photo references.
- Do not return private evidence object paths or internal review notes.
- For private display photos, provide short-lived authorized image access through a server-controlled mechanism; do not make the entire evidence bucket public.
- If approved photos or required identity fields are absent, display a clear incomplete-verification warning rather than inventing values.
- Render the vehicle identity card before the map and keep it available if GPS or map loading fails.

### Upload security
- Enforce bucket-level maximum size and allowed MIME types, but do not rely on those alone.
- Validate actual file signatures/content server-side; reject spoofed MIME/extensions and unsupported formats.
- Use generated object names, no upsert, bounded image dimensions, and safe image processing.
- Keep original evidence private; only publish or serve reviewed display images.
- Add cleanup/retry handling if object upload succeeds but database metadata insertion fails.
- Test owner isolation, passenger access to assigned vehicle photos only, non-assigned passenger denial, and admin review permissions.

## Important separation

There are three different things:
1. **Driver identity approval** — whether the person is approved to drive.
2. **Vehicle approval** — whether this exact vehicle and its documents are approved.
3. **Passenger display photo approval** — whether the photo accurately and safely represents the exact approved vehicle.

One must not automatically imply the others.

## Status

**AUDIT AND DESIGN ONLY — NOT IMPLEMENTED.** Production vehicle registration still lacks colour and photo fields. The production Storage configuration has no dedicated vehicle-photo bucket. Do not claim passengers can yet see a verified full vehicle identity card.
