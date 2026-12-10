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
  if p_status is null or p_status not in ('approved','rejected') then
    raise exception 'Status must be approved or rejected.';
  end if;

  if p_status = 'approved' then
    select array_agg(required.doc_type) into v_missing
    from (values ('identity'),('drivers_license'),('vehicle_registration'),('insurance')) as required(doc_type)
    where not exists (
      select 1 from public.driver_verification_documents d
      where d.driver_id = p_driver_id
        and d.document_type = required.doc_type
        and d.review_status = 'approved'
    );
    if coalesce(array_length(v_missing,1),0) > 0 then
      raise exception 'Cannot approve driver. These documents still need approval: %',
        array_to_string(v_missing,', ');
    end if;
    if not exists (select 1 from public.vehicles v where v.driver_id = p_driver_id) then
      raise exception 'Cannot approve driver until at least one vehicle is registered.';
    end if;
  end if;

  update public.drivers d
  set verification_status = p_status, is_available = false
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
revoke all on function public.admin_review_vehicle_document(uuid,text,text) from public, anon;
revoke all on function public.admin_review_vehicle(uuid,text,text) from public, anon;
grant execute on function public.admin_review_vehicle_document(uuid,text,text) to authenticated;
grant execute on function public.admin_review_vehicle(uuid,text,text) to authenticated;
