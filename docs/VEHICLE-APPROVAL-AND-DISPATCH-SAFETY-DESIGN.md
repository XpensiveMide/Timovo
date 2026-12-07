# TIMOVO Vehicle Approval and Dispatch Safety Design

Date: 2026-12-07
Status: Design only; not deployed.
Production impact: None. No SQL, data, RLS, Storage, Edge Function, or deployment changes were made.

## Verified live schema and behavior

Read-only inspection of the active Supabase project confirmed:

### public.vehicles
Current columns: id, driver_id, vehicle_type (car, motorcycle, van, truck), make, model, plate_number, created_at. There is no vehicle approval status, reviewer, review timestamp, or rejection reason.

### public.driver_verification_documents
Current columns include driver_id, document_type (identity, drivers_license, vehicle_registration, insurance), object_path, review_status (pending/approved/rejected), review_note, submitted_at, reviewed_at, reviewed_by.

Document review exists, but vehicle approval is not a separate state machine. Documents can be reviewed without a durable per-vehicle approval record.

### Current online/offer checks
The live driver_set_availability(p_available) function requires an approved driver account, at least one vehicle row, a registered vehicle arrangement (own, partner, rented/leased), and a matching active service city. It does not require an approved vehicle.

The live validate_driver_offer() trigger checks the authenticated driver, fare >= NGN 100, approved/online driver, matching operating state/city, pending booking and active service city. It does not independently require an approved vehicle.

The live customer_get_assigned_driver_details(p_booking_id) RPC returns the latest vehicle row by creation date, not an approved vehicle. Driver verification is not vehicle verification.

## Required target design

### Vehicle lifecycle
Add a separate vehicle lifecycle:
- pending: submitted and not yet approved;
- approved: reviewed and eligible for dispatch;
- rejected: not eligible; reviewer reason required.

Recommended audit fields:
- verification_status (NOT NULL, default pending, constrained to the three values);
- review_note (nullable, bounded length);
- reviewed_at (nullable);
- reviewed_by (nullable FK to auth.users);
- updated_at if consistent with the established table convention.

Do not automatically approve existing vehicle rows. After a verified backup, existing vehicles should be backfilled to pending and re-reviewed. Reconcile active trips before enforcing a new dispatch gate.

### Evidence requirements
For every vehicle, require registration evidence; insurance evidence where applicable; ownership/partner authorization/rental agreement evidence matching vehicle_arrangement; plate/vehicle identity consistency checks; manual admin review and audit trail.

Driver identity/license approval remains separate from vehicle approval. Approval of one must never imply approval of the other.

### Enforce at the database boundary
After backup and staging tests, update all trusted server-side functions and triggers in one reviewed migration:
1. driver_set_availability(true) must require at least one approved vehicle belonging to the driver.
2. validate_driver_offer() must independently require an approved, eligible vehicle. Do not rely on frontend or online toggle alone.
3. Offer acceptance must re-check the approved vehicle under a consistent lock order, so approval cannot be revoked or changed in a race between offer and acceptance.
4. customer_get_assigned_driver_details() must return only an approved vehicle for an active assigned trip; if none can be confirmed, fail closed and alert operations.
5. Vehicle approval/rejection must be admin-only and auditable. Drivers may submit/update their own vehicle details but cannot set approval fields.
6. Material edits to plate, vehicle type, ownership arrangement or identity-critical details should return the vehicle to pending and force re-review.
7. A rejected vehicle must not be used for dispatch. Re-submission should preserve review history.

### RLS and privilege rules
- Keep vehicle table RLS enabled.
- Drivers can read/manage only their own permitted vehicle details.
- Drivers cannot write or elevate verification_status, reviewer fields or review timestamps.
- Only a narrowly authorized admin workflow can review vehicles.
- Do not add broad authenticated UPDATE policies.
- Use explicit function grants and ownership checks.
- Any SECURITY DEFINER function must have a fixed/empty search_path, explicit auth.uid() checks and least-privilege EXECUTE grants. Review Supabase security advisors after implementation.
- Keep private evidence in the private driver document bucket; never expose document bytes to other drivers/customers.

## Migration and rollout order

Do not apply this to production before database and Storage backups and a tested restore.

1. Export database and Storage objects; verify checksums and restore into a disposable environment.
2. Inspect active trips and current vehicle/document rows.
3. Add vehicle status/audit columns and constraints in staging.
4. Build admin-only review RPC/policy and test unauthorized review attempts.
5. Update availability, offer validation, acceptance and assigned-driver details as a coordinated change.
6. Backfill existing vehicles to pending; never assume approved status.
7. Test drivers with no vehicle, pending vehicle, rejected vehicle, approved vehicle, multiple vehicles and edited approved vehicle.
8. Test concurrent offer/approval changes; ensure no unapproved vehicle can reach dispatch.
9. Run RLS tests as anon, passenger, driver owner, another driver and admin.
10. Deploy during a controlled maintenance window with rollback plan; monitor dispatch errors.
11. Activate service cities only where verified drivers, approved vehicles, customer support and incident response are operational.

## Required test cases
- Approved driver + no vehicle: cannot go online or submit an offer.
- Approved driver + pending vehicle: cannot go online or submit an offer.
- Approved driver + rejected vehicle: cannot go online or submit an offer.
- Approved driver + approved vehicle + active city: can go online if all other checks pass.
- Approved driver + approved vehicle + inactive city: cannot go online or submit an offer.
- Driver attempts to set own vehicle status to approved: denied.
- Passenger or another driver attempts to read private vehicle evidence: denied.
- Non-admin attempts review: denied.
- Material edit to approved vehicle: status becomes pending.
- Two vehicles, one approved and one pending: only approved vehicle is selected for trip display/dispatch.
- Approved vehicle revoked while driver is online: new offers blocked and driver forced offline safely.
- Existing assigned trip during review/revocation: no silent substitution; operations workflow handles it safely.
- Concurrent offer creation and vehicle status change: no offer accepted using a non-approved vehicle.

## Explicit non-goals
This design does not implement vehicle approvals, alter production records, change dispatch, or launch TIMOVO. It is an implementation plan only.