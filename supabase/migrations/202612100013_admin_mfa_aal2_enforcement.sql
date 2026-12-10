-- TIMOVO administrator MFA enforcement (branch-only; NOT applied to production).
-- Requires an authenticated Supabase session with aal2 AND membership in admin_users.
-- Roll out only after the admin TOTP enrollment/challenge UI and isolated tests are ready.

create or replace function public.is_admin_aal2()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select auth.uid()) is not null
    and coalesce((select auth.jwt() ->> 'aal'), '') = 'aal2'
    and exists (
      select 1
      from public.admin_users a
      where a.user_id = (select auth.uid())
    );
$$;

revoke all on function public.is_admin_aal2() from public, anon;
grant execute on function public.is_admin_aal2() to authenticated;

-- Admin-only table policies. Driver self-access remains unchanged.
drop policy if exists "Admins add recruitment followups" on public.driver_recruitment_followups;
create policy "Admins add recruitment followups"
  on public.driver_recruitment_followups for insert to authenticated
  with check (admin_user_id = (select auth.uid()) and (select public.is_admin_aal2()));

drop policy if exists "Admins view recruitment followups" on public.driver_recruitment_followups;
create policy "Admins view recruitment followups"
  on public.driver_recruitment_followups for select to authenticated
  using ((select public.is_admin_aal2()));

drop policy if exists "Admins review driver verification documents" on public.driver_verification_documents;
create policy "Admins review driver verification documents"
  on public.driver_verification_documents for update to authenticated
  using ((select public.is_admin_aal2()))
  with check (
    (select public.is_admin_aal2())
    and reviewed_by = (select auth.uid())
    and reviewed_at is not null
    and review_status in ('approved', 'rejected')
  );

drop policy if exists "Admins view all driver verification documents" on public.driver_verification_documents;
create policy "Admins view all driver verification documents"
  on public.driver_verification_documents for select to authenticated
  using ((select public.is_admin_aal2()));

drop policy if exists "Admins and drivers update permitted driver records" on public.drivers;
create policy "Admins and drivers update permitted driver records"
  on public.drivers for update to authenticated
  using (
    id = (select auth.uid())
    or (select public.is_admin_aal2())
  )
  with check (
    id = (select auth.uid())
    or (select public.is_admin_aal2())
  );

drop policy if exists "Admins and drivers view permitted driver records" on public.drivers;
create policy "Admins and drivers view permitted driver records"
  on public.drivers for select to authenticated
  using (
    id = (select auth.uid())
    or (select public.is_admin_aal2())
  );

drop policy if exists "Admins view trip reviews" on public.trip_reviews;
create policy "Admins view trip reviews"
  on public.trip_reviews for select to authenticated
  using ((select public.is_admin_aal2()));

drop policy if exists "Admins view safety reports" on public.trip_safety_reports;
create policy "Admins view safety reports"
  on public.trip_safety_reports for select to authenticated
  using ((select public.is_admin_aal2()));

-- SECURITY DEFINER RPCs must repeat the aal2 check because RLS is bypassed by their owner.
create or replace function public.admin_get_driver_recruitment_contact(p_driver_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contact jsonb;
begin
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;

  select jsonb_build_object('full_name', p.full_name, 'phone', p.phone)
  into v_contact
  from public.drivers d
  join public.profiles p on p.id = d.id
  where d.id = p_driver_id;

  if v_contact is null then
    raise exception 'Driver contact record not found.';
  end if;
  return v_contact;
end;
$$;

create or replace function public.admin_review_trip_safety_report(
  p_report_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_row public.trip_safety_reports%rowtype;
begin
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('under_review','resolved','dismissed') then
    raise exception 'Invalid report status.';
  end if;
  if p_admin_note is not null and char_length(p_admin_note) > 2000 then
    raise exception 'Admin note is too long.';
  end if;

  update public.trip_safety_reports
  set status = p_status,
      admin_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_user
  where id = p_report_id
  returning * into v_row;

  if not found then raise exception 'Safety report not found.'; end if;

  insert into public.notifications(user_id,notification_type,title,body)
  values(v_row.reporter_id,'safety_report_update','Safety report updated',
         'Your report status is now ' || replace(v_row.status,'_',' ') || '.');

  return jsonb_build_object('report_id',v_row.id,'status',v_row.status);
end;
$$;

create or replace function public.admin_set_driver_verification(
  p_driver_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_result jsonb;
  v_missing text[];
begin
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;
  if p_driver_id is null or p_status is null or p_status not in ('approved','rejected') then
    raise exception 'A driver and valid approval status are required.';
  end if;

  -- Serialize review with driver availability and booking acceptance.
  perform 1 from public.drivers where id = p_driver_id for update;
  if not found then raise exception 'Driver application not found.'; end if;

  if p_status = 'approved' then
    -- Person-level approval requires identity and a current licence only.
    -- Every vehicle is independently reviewed by admin_review_vehicle().
    select array_agg(required.doc_type) into v_missing
    from (values ('identity'),('drivers_license')) as required(doc_type)
    where not exists (
      select 1 from public.driver_verification_documents d
      where d.driver_id = p_driver_id
        and d.document_type = required.doc_type
        and d.review_status = 'approved'
        and (
          required.doc_type <> 'drivers_license'
          or d.valid_until >= ((now() at time zone 'Africa/Lagos')::date)
        )
    );
    if coalesce(array_length(v_missing,1),0) > 0 then
      raise exception 'Cannot approve driver. These documents still need current approval: %',
        array_to_string(v_missing,', ');
    end if;
    if not public.driver_has_current_license(p_driver_id) then
      raise exception 'A current approved driver licence is required.';
    end if;
  elsif exists (
    select 1 from public.bookings b
    where b.driver_id = p_driver_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A driver assigned to an active trip cannot be rejected until the trip is finished';
  end if;

  update public.drivers d
  set verification_status = p_status,
      is_available = false
  where d.id = p_driver_id
  returning jsonb_build_object(
    'driver_id',d.id,
    'verification_status',d.verification_status,
    'is_available',d.is_available
  ) into v_result;

  if v_result is null then raise exception 'Driver application not found.'; end if;
  return v_result;
end;
$$;

create or replace function public.admin_set_service_city_active(
  p_city_id uuid,
  p_active boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_city public.service_cities%rowtype;
begin
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;
  if p_city_id is null or p_active is null then
    raise exception 'A service area and status are required.';
  end if;

  update public.service_cities s
  set is_active = p_active
  where s.id = p_city_id and s.country = 'Nigeria'
  returning s.* into v_city;

  if not found then raise exception 'Nigerian service area not found.'; end if;

  if not p_active then
    update public.drivers d
    set is_available = false
    where lower(d.operating_state) = lower(v_city.state)
      and lower(d.operating_city) = lower(v_city.city);
  end if;

  return jsonb_build_object(
    'id',v_city.id,'city',v_city.city,'state',v_city.state,'is_active',v_city.is_active
  );
end;
$$;

-- Keep the existing authenticated-only execute grants; explicitly deny anon/public.
revoke all on function public.admin_get_driver_recruitment_contact(uuid) from public, anon;
revoke all on function public.admin_review_trip_safety_report(uuid,text,text) from public, anon;
revoke all on function public.admin_set_driver_verification(uuid,text) from public, anon;
revoke all on function public.admin_set_service_city_active(uuid,boolean) from public, anon;
grant execute on function public.admin_get_driver_recruitment_contact(uuid) to authenticated;
grant execute on function public.admin_review_trip_safety_report(uuid,text,text) to authenticated;
grant execute on function public.admin_set_driver_verification(uuid,text) to authenticated;
grant execute on function public.admin_set_service_city_active(uuid,boolean) to authenticated;

-- IMPORTANT: Add equivalent checks to any further admin RPCs/triggers discovered before release.
-- In particular, vehicle-review functions introduced by branch migrations must also require aal2.


-- aal2 enforcement for branch-only vehicle administration RPC.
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
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('approved','rejected') then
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

-- aal2 enforcement for branch-only vehicle administration RPC.

revoke all on function public.admin_review_vehicle_document(uuid,text,text) from public, anon;
revoke all on function public.admin_review_vehicle(uuid,text,text) from public, anon;
grant execute on function public.admin_review_vehicle_document(uuid,text,text) to authenticated;
grant execute on function public.admin_review_vehicle(uuid,text,text) to authenticated;


-- Enforce aal2 in the trigger that protects privileged vehicle review fields.
create or replace function public.guard_vehicle_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_is_admin boolean;
  v_identity_changed boolean;
begin
  if tg_op = 'INSERT' then
    new.verification_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    new.verified_at := null;
    return new;
  end if;

  if new.driver_id is distinct from old.driver_id then
    raise exception 'A vehicle cannot be transferred to another driver through this form';
  end if;

  select public.is_admin_aal2() into v_is_admin;

  if not v_is_admin and (
    new.verification_status is distinct from old.verification_status
    or new.review_note is distinct from old.review_note
    or new.reviewed_at is distinct from old.reviewed_at
    or new.reviewed_by is distinct from old.reviewed_by
    or new.verified_at is distinct from old.verified_at
  ) then
    raise exception 'Only TIMOVO administrators can change vehicle verification';
  end if;

  v_identity_changed :=
    new.vehicle_type is distinct from old.vehicle_type
    or new.make is distinct from old.make
    or new.model is distinct from old.model
    or new.color is distinct from old.color
    or new.plate_number is distinct from old.plate_number;

  if v_identity_changed then
    if exists (
      select 1 from public.bookings b
      where b.vehicle_id = old.id
        and b.status in ('accepted','arrived','in_progress')
    ) then
      raise exception 'Vehicle details cannot be changed during an active trip';
    end if;

    new.verification_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    new.verified_at := null;

    perform pg_catalog.set_config('timovo.driver_availability','on',true);
    update public.drivers
    set is_available = false
    where id = old.driver_id
      and verification_status = 'approved'
      and is_available is true;
  end if;

  return new;
end;
$function$;

-- Enforce aal2 in the trigger that protects privileged vehicle review fields.
create or replace function public.guard_vehicle_document_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_is_admin boolean;
  v_today date := (now() at time zone 'Africa/Lagos')::date;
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
      and (new.valid_until is null or new.valid_until <= v_today) then
      raise exception 'Enter a future expiry date for insurance and roadworthiness documents';
    end if;
    if new.valid_until is not null and new.valid_until <= v_today then
      raise exception 'An expired vehicle document cannot be submitted';
    end if;
    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  select public.is_admin_aal2() into v_is_admin;
  if not v_is_admin then
    raise exception 'Only an administrator with verified MFA can review vehicle documents';
  end if;

  -- Uploaded evidence, ownership, classification and expiry are immutable.
  -- A replacement must be uploaded as a new document record.
  if new.vehicle_id is distinct from old.vehicle_id
    or new.driver_id is distinct from old.driver_id
    or new.object_path is distinct from old.object_path
    or new.document_type is distinct from old.document_type
    or new.valid_until is distinct from old.valid_until then
    raise exception 'Document ownership, type, file and expiry cannot be edited. Upload a replacement.';
  end if;

  if new.review_status is null
    or new.review_status not in ('approved','rejected')
    or new.reviewed_by is distinct from auth.uid()
    or new.reviewed_at is null then
    raise exception 'A valid administrator review decision is required';
  end if;

  if new.review_status = 'approved'
    and (
      (new.valid_until is not null and new.valid_until < v_today)
      or (new.document_type in ('insurance','roadworthiness')
        and (new.valid_until is null or new.valid_until <= v_today))
    ) then
    raise exception 'An expired vehicle document or one missing its required expiry date cannot be approved';
  end if;

  return new;
end;
$function$;

-- Branch-only vehicle administration read policies and private document storage.
drop policy if exists "Admins view all vehicle documents" on public.vehicle_verification_documents;
create policy "Admins view all vehicle documents"
  on public.vehicle_verification_documents for select to authenticated
  using ((select public.is_admin_aal2()));

drop policy if exists "Admins view all registered vehicles" on public.vehicles;
create policy "Admins view all registered vehicles"
  on public.vehicles for select to authenticated
  using ((select public.is_admin_aal2()));

drop policy if exists "Drivers view own vehicle documents storage" on storage.objects;
create policy "Drivers view own vehicle documents storage"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'vehicle-documents'
    and (
      split_part(name, '/', 1) = (select auth.uid())::text
      or (select public.is_admin_aal2())
    )
  );


-- aal2 enforcement for the exact vehicle approval RPC.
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
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('approved','rejected') then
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

-- Driver identity/licence review trigger also requires aal2.
create or replace function public.guard_driver_document_expiry()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin boolean;
begin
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

  select public.is_admin_aal2() into v_admin;
  if not v_admin then
    raise exception 'Only TIMOVO administrators can review verification documents';
  end if;

  -- Uploaded evidence and its owner/type/date are immutable; submit a replacement instead.
  if new.driver_id is distinct from old.driver_id
    or new.document_type is distinct from old.document_type
    or new.object_path is distinct from old.object_path
    or new.valid_until is distinct from old.valid_until then
    raise exception 'Document ownership, type, file and expiry cannot be edited. Upload a replacement.';
  end if;

  if new.review_status is null
    or new.review_status not in ('approved','rejected')
    or new.reviewed_by is distinct from auth.uid()
    or new.reviewed_at is null then
    raise exception 'A valid administrator review decision is required';
  end if;

  -- Driver-first locking matches offer acceptance and driver approval.
  perform 1 from public.drivers where id = old.driver_id for update;
  if not found then
    raise exception 'The document owner is no longer a registered driver';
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

  -- Do not revoke a core identity/licence document while its driver has an active trip.
  if new.review_status = 'rejected'
    and new.document_type in ('identity','drivers_license')
    and exists (
      select 1 from public.bookings b
      where b.driver_id = old.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'This driver is assigned to an active trip. Finish the trip before rejecting identity or licence documents.';
  end if;

  if new.review_status = 'rejected'
    and new.document_type in ('identity','drivers_license') then
    update public.drivers
    set verification_status = 'pending',
        is_available = false
    where id = old.driver_id;
  end if;

  return new;
end;
$function$;

-- Admin access to the existing private driver-document bucket requires aal2.
drop policy if exists "Admins can view driver documents" on storage.objects;
create policy "Admins can view driver documents"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'driver-documents'
    and (select public.is_admin_aal2())
  );
