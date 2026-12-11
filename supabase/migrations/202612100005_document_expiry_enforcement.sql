-- TIMOVO document-expiry enforcement
-- Branch-only migration. Apply to an isolated staging database and test before production.
-- Expired licences/insurance/roadworthiness certificates must not qualify a driver or vehicle.

begin;

alter table public.driver_verification_documents
  add column if not exists valid_until date;

alter table public.vehicle_verification_documents
  add column if not exists valid_until date;

create index if not exists driver_verification_documents_current_license_idx
  on public.driver_verification_documents(driver_id, valid_until desc)
  where document_type = 'drivers_license' and review_status = 'approved';

create index if not exists vehicle_verification_documents_current_idx
  on public.vehicle_verification_documents(vehicle_id, document_type, valid_until desc)
  where review_status = 'approved';

-- A current approved licence is required for driver onboarding and every new trip offer.
create or replace function public.driver_has_current_license(p_driver_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $function$
  select exists (
    select 1
    from public.driver_verification_documents d
    where d.driver_id = p_driver_id
      and d.document_type = 'drivers_license'
      and d.review_status = 'approved'
      and d.valid_until >= ((now() at time zone 'Africa/Lagos')::date)
  );
$function$;

-- Registration and insurance are mandatory. Insurance must have a future expiry date.
-- If a roadworthiness document has been submitted, it must also be approved and current.
create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog
as $function$
  select
    exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id
        and d.document_type = 'vehicle_registration'
        and d.review_status = 'approved'
        and (d.valid_until is null or d.valid_until >= ((now() at time zone 'Africa/Lagos')::date))
    )
    and exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id
        and d.document_type = 'insurance'
        and d.review_status = 'approved'
        and d.valid_until >= ((now() at time zone 'Africa/Lagos')::date)
    )
    and (
      not exists (
        select 1 from public.vehicle_verification_documents d
        where d.vehicle_id = p_vehicle_id
          and d.document_type = 'roadworthiness'
      )
      or exists (
        select 1 from public.vehicle_verification_documents d
        where d.vehicle_id = p_vehicle_id
          and d.document_type = 'roadworthiness'
          and d.review_status = 'approved'
          and d.valid_until >= ((now() at time zone 'Africa/Lagos')::date)
      )
    );
$function$;

revoke all on function public.driver_has_current_license(uuid) from public, anon, authenticated;
revoke all on function public.vehicle_has_current_documents(uuid) from public, anon, authenticated;

-- Require expiry dates on licences, insurance and roadworthiness certificates.
-- Drivers cannot change review fields or alter a submitted expiry date; upload a replacement instead.
create or replace function public.guard_driver_document_expiry()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin boolean;
begin
  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  ) into v_admin;

  if tg_op = 'INSERT' then
    if new.driver_id is distinct from auth.uid() then
      raise exception 'You can only upload your own verification documents';
    end if;
    if new.document_type = 'drivers_license'
      and (new.valid_until is null or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
      raise exception 'Enter a future expiry date for your driver licence';
    end if;
    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  if not v_admin then
    raise exception 'Only TIMOVO administrators can review verification documents';
  end if;

  if new.valid_until is distinct from old.valid_until then
    raise exception 'Document expiry cannot be edited after upload. Upload a replacement document.';
  end if;

  if new.review_status = 'approved'
    and new.valid_until is not null
    and new.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired document cannot be approved';
  end if;

  if new.review_status = 'approved'
    and new.document_type = 'drivers_license'
    and (new.valid_until is null or new.valid_until < ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current driver licence with a valid expiry date is required';
  end if;

  return new;
end;
$function$;

drop trigger if exists guard_driver_document_expiry_trigger on public.driver_verification_documents;
create trigger guard_driver_document_expiry_trigger
before insert or update on public.driver_verification_documents
for each row execute function public.guard_driver_document_expiry();

-- Vehicle document review guard: enforce dates and preserve uploaded expiry metadata.
create or replace function public.guard_vehicle_document_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_is_admin boolean;
begin
  if tg_op = 'INSERT' then
    if new.driver_id is distinct from auth.uid()
      or not exists (
        select 1 from public.vehicles v
        where v.id = new.vehicle_id and v.driver_id = new.driver_id
      ) then
      raise exception 'You can only submit documents for your own registered vehicle';
    end if;
    if new.document_type in ('insurance','roadworthiness')
      and (new.valid_until is null or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
      raise exception 'Enter a future expiry date for insurance and roadworthiness documents';
    end if;
    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  ) into v_is_admin;

  if not v_is_admin then
    raise exception 'Only TIMOVO administrators can review vehicle documents';
  end if;

  if new.valid_until is distinct from old.valid_until then
    raise exception 'Document expiry cannot be edited after upload. Upload a replacement document.';
  end if;

  if new.review_status = 'approved'
    and new.valid_until is not null
    and new.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired vehicle document cannot be approved';
  end if;

  if new.review_status = 'approved'
    and new.document_type in ('insurance','roadworthiness')
    and (new.valid_until is null or new.valid_until < ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current expiry date is required before approval';
  end if;

  return new;
end;
$function$;

-- An admin may approve insurance/roadworthiness only when the document is current.
-- Rejection of any safety-critical vehicle document takes the vehicle offline once no trip is active.
create or replace function public.admin_review_vehicle_document(
  p_document_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.vehicle_verification_documents%rowtype;
begin
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Review status must be approved or rejected';
  end if;

  select * into v_document
  from public.vehicle_verification_documents
  where id = p_document_id
  for update;

  if not found then raise exception 'Vehicle document not found'; end if;

  if p_status = 'approved'
    and v_document.document_type in ('insurance','roadworthiness')
    and (v_document.valid_until is null or v_document.valid_until < ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'This document is expired or has no expiry date. Ask the driver to upload a current replacement.';
  end if;

  if p_status = 'approved'
    and v_document.valid_until is not null
    and v_document.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired document cannot be approved';
  end if;

  -- Serialize document review with offer acceptance and vehicle review:
  -- lock driver, then the exact vehicle, and only then check active-trip state.
  perform 1 from public.drivers
  where id = v_document.driver_id
  for update;
  if not found then raise exception 'The document owner is no longer a registered driver'; end if;

  perform 1 from public.vehicles
  where id = v_document.vehicle_id
    and driver_id = v_document.driver_id
  for update;
  if not found then raise exception 'The document is not attached to a vehicle owned by this driver'; end if;

  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance','roadworthiness')
    and exists (
      select 1 from public.bookings b
      where b.vehicle_id = v_document.vehicle_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'This vehicle is assigned to an active trip. Finish the trip before rejecting its safety documents.';
  end if;

  update public.vehicle_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance','roadworthiness') then
    update public.vehicles
    set verification_status = 'pending',
        review_note = 'A required vehicle document was rejected. Upload a valid replacement for review.',
        reviewed_at = now(),
        reviewed_by = v_admin,
        verified_at = null
    where id = v_document.vehicle_id
      and verification_status = 'approved';
    update public.drivers
    set is_available = false
    where id = v_document.driver_id
      and verification_status = 'approved';
  end if;

  return jsonb_build_object(
    'document_id',v_document.id,
    'vehicle_id',v_document.vehicle_id,
    'review_status',v_document.review_status
  );
end;
$function$;

-- Approval requires the required documents to be current.
create or replace function public.admin_review_vehicle(
  p_vehicle_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_vehicle public.vehicles%rowtype;
  v_driver_id uuid;
begin
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Vehicle status must be approved or rejected';
  end if;

  select driver_id into v_driver_id from public.vehicles where id = p_vehicle_id;
  if not found then raise exception 'Vehicle not found'; end if;
  perform 1 from public.drivers where id = v_driver_id for update;

  select * into v_vehicle from public.vehicles where id = p_vehicle_id for update;
  if not found or v_vehicle.driver_id is distinct from v_driver_id then
    raise exception 'Vehicle ownership changed; retry the review';
  end if;

  if p_status <> 'approved' and exists (
    select 1 from public.bookings b
    where b.vehicle_id = p_vehicle_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A vehicle assigned to an active trip cannot be rejected until the trip is finished';
  end if;

  if p_status = 'approved' and (
    nullif(btrim(v_vehicle.color),'') is null
    or nullif(btrim(v_vehicle.make),'') is null
    or nullif(btrim(v_vehicle.model),'') is null
    or nullif(btrim(v_vehicle.plate_number),'') is null
    or not public.vehicle_has_current_documents(p_vehicle_id)
  ) then
    raise exception 'Complete vehicle details and obtain approval for current registration and insurance documents first';
  end if;

  update public.vehicles
  set verification_status = p_status,
      review_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_admin,
      verified_at = case when p_status = 'approved' then now() else null end
  where id = p_vehicle_id
  returning * into v_vehicle;

  if p_status <> 'approved' then
    update public.drivers set is_available = false where id = v_vehicle.driver_id;
  end if;

  return jsonb_build_object(
    'vehicle_id',v_vehicle.id,
    'driver_id',v_vehicle.driver_id,
    'verification_status',v_vehicle.verification_status
  );
end;
$function$;

-- Driver approval now requires an unexpired driver's licence.
create or replace function public.admin_set_driver_verification(p_driver_id uuid,p_status text)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin_id uuid := auth.uid();
  v_result jsonb;
  v_missing text[];
begin
  if v_admin_id is null then raise exception 'You must be signed in.'; end if;
  if p_status not in ('approved','rejected') then raise exception 'Status must be approved or rejected.'; end if;
  if not exists(select 1 from public.admin_users au where au.user_id=v_admin_id) then
    raise exception 'Administrator access required.';
  end if;

  if p_status='approved' then
    select array_agg(required.doc_type) into v_missing
    from (values ('identity'),('drivers_license')) as required(doc_type)
    where not exists(
      select 1 from public.driver_verification_documents d
      where d.driver_id=p_driver_id
        and d.document_type=required.doc_type
        and d.review_status='approved'
        and (d.valid_until is null or d.valid_until >= ((now() at time zone 'Africa/Lagos')::date))
        and (required.doc_type <> 'drivers_license' or d.valid_until >= ((now() at time zone 'Africa/Lagos')::date))
    );
    if coalesce(array_length(v_missing,1),0)>0 then
      raise exception 'Cannot approve driver. These documents still need current approval: %',array_to_string(v_missing,', ');
    end if;
    if not public.driver_has_current_license(p_driver_id) then
      raise exception 'A current approved driver licence is required.';
    end if;
    if not exists(select 1 from public.vehicles v where v.driver_id=p_driver_id) then
      raise exception 'Cannot approve driver until at least one vehicle is registered.';
    end if;
  end if;

  update public.drivers d
  set verification_status=p_status,is_available=false
  where d.id=p_driver_id
  returning jsonb_build_object('driver_id',d.id,'verification_status',d.verification_status,'is_available',d.is_available)
  into v_result;
  if v_result is null then raise exception 'Driver application not found.'; end if;
  return v_result;
end;
$function$;

-- Going online requires a current licence and at least one approved vehicle with current documents.
create or replace function public.driver_set_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user_id uuid := auth.uid();
  v_available boolean;
  v_driver public.drivers%rowtype;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;
  select * into v_driver from public.drivers where id=v_user_id for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only approved drivers can change availability.';
  end if;

  if p_available and not public.driver_has_current_license(v_user_id) then
    raise exception 'Your driver licence has expired or needs review. Upload a current licence and wait for approval.';
  end if;

  if p_available and exists (
    select 1 from public.bookings b
    where b.driver_id=v_user_id and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Complete or cancel your active trip before going online for new requests.';
  end if;

  if p_available and not exists (
    select 1
    from public.vehicles v
    join public.service_cities s
      on lower(s.state)=lower(v_driver.operating_state)
     and lower(s.city)=lower(v_driver.operating_city)
     and s.country='Nigeria' and s.is_active=true
    where v.driver_id=v_user_id
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and v_driver.vehicle_arrangement in ('own_vehicle','partner_vehicle','rented_leased')
  ) then
    raise exception 'Your service area and at least one approved vehicle with current documents must be verified before going online.';
  end if;

  perform pg_catalog.set_config('timovo.driver_availability','on',true);
  update public.drivers set is_available=p_available where id=v_user_id
  returning is_available into v_available;
  return jsonb_build_object('is_available',v_available);
end;
$function$;

-- New offers are blocked when the driver's licence or the selected vehicle documents expire.
create or replace function public.validate_driver_offer_vehicle()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_booking public.bookings%rowtype;
begin
  select * into v_booking from public.bookings where id=new.booking_id;
  if not found or v_booking.status <> 'pending' then
    raise exception 'This booking is no longer available for a fare offer';
  end if;

  if not public.driver_has_current_license(new.driver_id) then
    raise exception 'Your driver licence is expired or awaiting review. Upload a current licence before sending offers.';
  end if;

  if new.vehicle_id is null or not exists (
    select 1 from public.vehicles v
    where v.id=new.vehicle_id
      and v.driver_id=new.driver_id
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and v.vehicle_type=case lower(btrim(v_booking.vehicle_type))
        when 'motorcycle' then 'motorcycle'
        when 'van' then 'van'
        when 'truck' then 'truck'
        when 'car' then 'car'
        when 'economy car' then 'car'
        when 'comfort car' then 'car'
        when 'executive car' then 'car'
        else null
      end
  ) then
    raise exception 'Choose your own approved vehicle with current documents matching the passenger requested vehicle type';
  end if;
  return new;
end;
$function$;

-- Protect the final passenger acceptance transaction as well as the offer-insert path.
create or replace function public.guard_booking_verified_documents()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
begin
  if new.status = 'accepted'
    and new.driver_id is not null
    and new.vehicle_id is not null
    and (
      not public.driver_has_current_license(new.driver_id)
      or not public.vehicle_has_current_documents(new.vehicle_id)
    ) then
    raise exception 'This driver or vehicle has an expired or unapproved safety document. Choose another offer.';
  end if;
  return new;
end;
$function$;

drop trigger if exists guard_booking_verified_documents_trigger on public.bookings;
create trigger guard_booking_verified_documents_trigger
before insert or update of status,driver_id,vehicle_id on public.bookings
for each row execute function public.guard_booking_verified_documents();

-- Keep driver approval separate from per-vehicle document approval.
-- Identity and a current approved licence qualify the person; each vehicle is
-- independently reviewed by admin_review_vehicle().
create or replace function public.admin_set_driver_verification(
  p_driver_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin_id uuid := auth.uid();
  v_result jsonb;
begin
  if v_admin_id is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin_id
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Status must be approved or rejected';
  end if;

  perform 1 from public.drivers where id = p_driver_id for update;
  if not found then raise exception 'Driver application not found'; end if;

  if p_status = 'approved' then
    if not exists (
      select 1 from public.driver_verification_documents d
      where d.driver_id = p_driver_id
        and d.document_type = 'identity'
        and d.review_status = 'approved'
    ) then
      raise exception 'Cannot approve driver until the identity document is approved';
    end if;
    if not public.driver_has_current_license(p_driver_id) then
      raise exception 'Cannot approve driver until a current driver licence is approved';
    end if;
  elsif exists (
    select 1 from public.bookings b
    where b.driver_id = p_driver_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A driver assigned to an active trip cannot be rejected until the trip is finished';
  end if;

  update public.drivers
  set verification_status = p_status,
      is_available = false
  where id = p_driver_id
  returning jsonb_build_object(
    'driver_id',id,
    'verification_status',verification_status,
    'is_available',is_available
  ) into v_result;
  return v_result;
end;
$function$;

-- Do not mark a vehicle approved unless every currently required document
-- (including roadworthiness when submitted) is approved and in date.
create or replace function public.admin_review_vehicle(
  p_vehicle_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_vehicle public.vehicles%rowtype;
  v_driver_id uuid;
begin
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Vehicle status must be approved or rejected';
  end if;

  select driver_id into v_driver_id
  from public.vehicles
  where id = p_vehicle_id;
  if not found then raise exception 'Vehicle not found'; end if;

  perform 1 from public.drivers where id = v_driver_id for update;

  select * into v_vehicle
  from public.vehicles
  where id = p_vehicle_id
  for update;

  if not found or v_vehicle.driver_id is distinct from v_driver_id then
    raise exception 'Vehicle ownership changed; retry the review';
  end if;

  if p_status <> 'approved' and exists (
    select 1 from public.bookings b
    where b.vehicle_id = p_vehicle_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A vehicle assigned to an active trip cannot be rejected until the trip is finished';
  end if;

  if p_status = 'approved' and (
    nullif(btrim(v_vehicle.color),'') is null
    or nullif(btrim(v_vehicle.make),'') is null
    or nullif(btrim(v_vehicle.model),'') is null
    or nullif(btrim(v_vehicle.plate_number),'') is null
    or not public.vehicle_has_current_documents(p_vehicle_id)
  ) then
    raise exception 'Complete the vehicle details and approve all required current vehicle documents first';
  end if;

  update public.vehicles
  set verification_status = p_status,
      review_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_admin,
      verified_at = case when p_status = 'approved' then now() else null end
  where id = p_vehicle_id
  returning * into v_vehicle;

  if p_status <> 'approved' then
    update public.drivers
    set is_available = false
    where id = v_vehicle.driver_id;
  end if;

  return jsonb_build_object(
    'vehicle_id',v_vehicle.id,
    'driver_id',v_vehicle.driver_id,
    'verification_status',v_vehicle.verification_status
  );
end;
$function$;

-- Previously approved drivers without a current dated licence must be re-reviewed.
-- These are controlled release-time backfills. Existing row-protection triggers
-- correctly reject client-side status changes, so pause only those guards while
-- the migration transaction holds the table locks, then restore them immediately.
alter table public.drivers disable trigger protect_driver_status_trigger;
alter table public.vehicles disable trigger guard_vehicle_review_fields_trigger;

update public.drivers d
set verification_status='pending',is_available=false
where d.verification_status='approved'
  and not public.driver_has_current_license(d.id);

-- Approved vehicles without current mandatory documents must be re-reviewed and taken offline.
update public.vehicles v
set verification_status='pending',
    review_note='Current insurance and registration documents must be reviewed before this vehicle can be used.',
    verified_at=null
where v.verification_status='approved'
  and not public.vehicle_has_current_documents(v.id);

update public.drivers d
set is_available=false
where d.is_available=true
  and (
    not public.driver_has_current_license(d.id)
    or not exists (
      select 1 from public.vehicles v
      where v.driver_id=d.id
        and v.verification_status='approved'
        and public.vehicle_has_current_documents(v.id)
    )
  );

alter table public.vehicles enable trigger guard_vehicle_review_fields_trigger;
alter table public.drivers enable trigger protect_driver_status_trigger;

commit;
