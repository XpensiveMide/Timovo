-- Supabase Storage object-versioning columns are not present in every deployed
-- Storage schema. Detect them at runtime so this migration works on both older
-- non-versioned schemas and newer version-aware Storage installations.
create or replace function private.storage_object_is_current(p_bucket_id text, p_object_path text)
returns boolean
language plpgsql
stable
security definer
set search_path to 'pg_catalog', 'storage', 'private'
as $function$
declare
  v_has_archived_at boolean;
  v_has_delete_marker boolean;
  v_sql text;
  v_exists boolean;
begin
  if p_bucket_id is null or p_object_path is null then
    return false;
  end if;

  select exists (
    select 1 from pg_catalog.pg_attribute
    where attrelid = pg_catalog.to_regclass('storage.objects')
      and attname = 'archived_at'
      and attnum > 0 and not attisdropped
  ) into v_has_archived_at;
  select exists (
    select 1 from pg_catalog.pg_attribute
    where attrelid = pg_catalog.to_regclass('storage.objects')
      and attname = 'is_delete_marker'
      and attnum > 0 and not attisdropped
  ) into v_has_delete_marker;

  v_sql := 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2';
  if v_has_archived_at then
    v_sql := v_sql || ' and archived_at is null';
  end if;
  if v_has_delete_marker then
    v_sql := v_sql || ' and coalesce(is_delete_marker, false) = false';
  end if;
  v_sql := v_sql || ')';

  execute v_sql into v_exists using p_bucket_id, p_object_path;
  return coalesce(v_exists, false);
end;
$function$;

revoke all on function private.storage_object_is_current(text,text)
  from public, anon, authenticated;

-- Approval RPCs must verify that the private file exists at the correct account/vehicle path.
-- No document bytes or OCR claims are introduced by this migration.

create or replace function public.admin_review_driver_document(p_document_id uuid, p_status text, p_admin_note text DEFAULT NULL::text)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.driver_verification_documents%rowtype;
begin
  perform public.assert_admin_mfa();

  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;

  if p_status is null or p_status not in ('approved','rejected') then
    raise exception 'Review status must be approved or rejected';
  end if;

  select * into v_document
  from public.driver_verification_documents
  where id = p_document_id
  for update;

  if not found then
    raise exception 'Driver document not found';
  end if;

  if v_document.review_status <> 'pending' then
    raise exception 'This document has already been reviewed. Refresh the queue.';
  end if;

  perform 1 from public.drivers
  where id = v_document.driver_id
  for update;

  if not found then
    raise exception 'The document owner is no longer a registered driver';
  end if;

  if p_status = 'approved' and (
    v_document.object_path is null
    or v_document.object_path not like v_document.driver_id::text || '/%'
    or not private.storage_object_is_current('driver-documents', v_document.object_path)
  ) then
    raise exception 'The private driver document file is missing or does not belong to this driver. Request a fresh upload.';
  end if;

  if p_status = 'approved' and exists (
    select 1
    from public.driver_verification_documents newer
    where newer.driver_id = v_document.driver_id
      and newer.document_type = v_document.document_type
      and (newer.submitted_at, newer.id) > (v_document.submitted_at, v_document.id)
  ) then
    raise exception 'A newer replacement has been submitted. Only the latest document can be approved.';
  end if;

  if p_status = 'approved'
    and v_document.valid_until is not null
    and v_document.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired document cannot be approved';
  end if;

  if p_status = 'approved'
    and v_document.document_type = 'drivers_license'
    and (v_document.valid_until is null
      or v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current driver licence with a future expiry date is required';
  end if;

  if v_document.document_type in ('identity','drivers_license')
    and exists (
      select 1 from public.bookings b
      where b.driver_id = v_document.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'Finish the active trip before reviewing replacement identity or licence documents. The trip and live tracking must remain uninterrupted.';
  end if;

  update public.driver_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if v_document.document_type in ('identity','drivers_license') then
    update public.drivers
    set is_available = false,
        verification_status = case
          when p_status = 'rejected' then 'pending'
          else verification_status
        end
    where id = v_document.driver_id;
  end if;

  return jsonb_build_object(
    'document_id', v_document.id,
    'driver_id', v_document.driver_id,
    'review_status', v_document.review_status
  );
end;
$function$;

create or replace function public.admin_review_vehicle_document(p_document_id uuid, p_status text, p_admin_note text DEFAULT NULL::text)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.vehicle_verification_documents%rowtype;
begin
  perform public.assert_admin_mfa();
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status is null or p_status not in ('approved','rejected') then
    raise exception 'Review status must be approved or rejected';
  end if;

  select * into v_document
  from public.vehicle_verification_documents
  where id = p_document_id
  for update;
  if not found then raise exception 'Vehicle document not found'; end if;
  if v_document.review_status is distinct from 'pending' then
    raise exception 'This vehicle document has already been reviewed. Refresh the queue and request a replacement if needed.';
  end if;

  perform 1 from public.drivers where id = v_document.driver_id for update;
  if not found then raise exception 'The document owner is no longer a registered driver'; end if;
  perform 1 from public.vehicles
  where id = v_document.vehicle_id and driver_id = v_document.driver_id
  for update;
  if not found then raise exception 'The document is not attached to a vehicle owned by this driver'; end if;

  if p_status = 'approved' and (
    v_document.object_path is null
    or v_document.object_path not like v_document.driver_id::text || '/' || v_document.vehicle_id::text || '/%'
    or not private.storage_object_is_current('vehicle-documents', v_document.object_path)
  ) then
    raise exception 'The private vehicle document file is missing or does not match this driver and vehicle. Request a fresh upload.';
  end if;

  if exists (
    select 1 from public.vehicle_verification_documents newer
    where newer.vehicle_id = v_document.vehicle_id
      and newer.document_type = v_document.document_type
      and (newer.submitted_at, newer.id) > (v_document.submitted_at, v_document.id)
  ) then
    raise exception 'A newer replacement has been submitted. Only the latest document can be reviewed.';
  end if;

  if p_status = 'approved'
    and v_document.document_type in ('insurance','roadworthiness')
    and (v_document.valid_until is null or v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'This document expires today or is expired, or has no expiry date. Ask the driver to upload a replacement valid beyond today.';
  end if;
  if p_status = 'approved'
    and v_document.valid_until is not null
    and v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'A document expiring today or earlier cannot be approved';
  end if;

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
      review_note = nullif(btrim(p_admin_note),''),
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

create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog'
as $function$
  with latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until, d.object_path, d.driver_id, d.vehicle_id
    from public.vehicle_verification_documents d
    where d.vehicle_id = p_vehicle_id
      and d.document_type in ('vehicle_registration','insurance','roadworthiness')
    order by d.document_type, d.submitted_at desc, d.id desc
  )
  select
    coalesce((
      select l.review_status = 'approved'
        and (l.valid_until is null or l.valid_until > ((now() at time zone 'Africa/Lagos')::date))
        and l.object_path like l.driver_id::text || '/' || l.vehicle_id::text || '/%'
        and private.storage_object_is_current('vehicle-documents', l.object_path)
      from latest l where l.document_type = 'vehicle_registration'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
        and l.object_path like l.driver_id::text || '/' || l.vehicle_id::text || '/%'
        and private.storage_object_is_current('vehicle-documents', l.object_path)
      from latest l where l.document_type = 'insurance'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
        and l.object_path like l.driver_id::text || '/' || l.vehicle_id::text || '/%'
        and private.storage_object_is_current('vehicle-documents', l.object_path)
      from latest l where l.document_type = 'roadworthiness'
    ), not exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id and d.document_type = 'roadworthiness'
    ));
$function$;

-- Driver online eligibility must also fail closed if an approved identity/licence
-- object is later deleted, archived, or moved outside that driver's private folder.
create or replace function public.driver_has_current_driver_documents(p_driver_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog'
as $function$
  with latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until, d.object_path, d.driver_id
    from public.driver_verification_documents d
    where d.driver_id = p_driver_id
      and d.document_type in ('identity','drivers_license')
    order by d.document_type, d.submitted_at desc, d.id desc
  )
  select
    coalesce((
      select l.review_status = 'approved'
        and (l.valid_until is null or l.valid_until >= ((now() at time zone 'Africa/Lagos')::date))
        and l.object_path like l.driver_id::text || '/%'
        and private.storage_object_is_current('driver-documents', l.object_path)
      from latest l where l.document_type = 'identity'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
        and l.object_path like l.driver_id::text || '/%'
        and private.storage_object_is_current('driver-documents', l.object_path)
      from latest l where l.document_type = 'drivers_license'
    ), false);
$function$;

-- A replacement identity/licence immediately invalidates outstanding, unassigned
-- offers. Preserve accepted trips and their live tracking; never cancel a trip here.
create or replace function private.disable_driver_after_core_document_upload()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog', 'public', 'private'
as $function$
declare
  v_has_active_trip boolean;
begin
  if new.document_type not in ('identity','drivers_license') then
    return new;
  end if;

  select exists (
    select 1 from public.bookings b
    where b.driver_id = new.driver_id
      and b.status in ('accepted','arrived','in_progress')
  ) into v_has_active_trip;

  if not v_has_active_trip then
    perform pg_catalog.set_config('timovo.driver_availability','on',true);
    update public.drivers
       set is_available = false
     where id = new.driver_id;
  end if;

  with withdrawn as (
    update public.driver_offers o
       set status = 'rejected',
           negotiation_status = case
             when o.negotiation_status in ('countered','driver_countered')
               then 'rejected'
             else o.negotiation_status
           end,
           counter_response_at = pg_catalog.now()
     where o.driver_id = new.driver_id
       and o.status = 'pending'
       and exists (
         select 1 from public.bookings b
         where b.id = o.booking_id
           and b.status = 'pending'
           and b.driver_id is null
       )
    returning o.booking_id
  )
  insert into public.notifications
    (user_id,booking_id,notification_type,title,body)
  select distinct b.customer_id,b.id,'driver_document_offer_withdrawn',
    'Driver offer withdrawn',
    'This driver has submitted a replacement identity or licence document for review. You can continue reviewing other available offers.'
  from withdrawn w
  join public.bookings b on b.id = w.booking_id
  where b.customer_id is not null;

  return new;
end;
$function$;

-- The five-minute eligibility job also withdraws outstanding driver offers
-- when a core identity/licence expires or its private file disappears.
-- Accepted/arrived/in-progress trips remain untouched.
create or replace function private.disable_ineligible_online_drivers()
returns integer
language plpgsql
security definer
set search_path to 'pg_catalog', 'public', 'private'
as $function$
declare
  v_disabled_ids uuid[];
  v_disabled integer := 0;
begin
  -- Preserve every existing eligibility rule while using the strengthened
  -- identity/licence and vehicle private-object checkers.
  with ineligible as materialized (
    select d.id
    from public.drivers d
    where
      not public.driver_has_current_license(d.id)
      or not exists (
        select 1
        from public.vehicles v
        join public.service_cities sc
          on lower(sc.state) = lower(d.operating_state)
         and lower(sc.city) = lower(d.operating_city)
         and sc.country = 'Nigeria'
         and sc.is_active = true
        where v.driver_id = d.id
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
      )
  ),
  disabled as (
    update public.drivers d
       set is_available = false
     where d.is_available is true
       and d.id in (select i.id from ineligible i)
       and not exists (
         select 1 from public.bookings b
         where b.driver_id = d.id
           and b.status in ('accepted','arrived','in_progress')
       )
    returning d.id
  )
  select coalesce(array_agg(id),array[]::uuid[])
    into v_disabled_ids
    from disabled;

  v_disabled := coalesce(pg_catalog.cardinality(v_disabled_ids),0);

  -- Withdraw only unassigned pending offers for ineligible drivers.
  -- Accepted/arrived/in-progress journeys are never modified.
  with ineligible as materialized (
    select d.id
    from public.drivers d
    where
      not public.driver_has_current_license(d.id)
      or not exists (
        select 1
        from public.vehicles v
        join public.service_cities sc
          on lower(sc.state) = lower(d.operating_state)
         and lower(sc.city) = lower(d.operating_city)
         and sc.country = 'Nigeria'
         and sc.is_active = true
        where v.driver_id = d.id
          and v.verification_status = 'approved'
          and public.vehicle_has_current_documents(v.id)
      )
  ),
  withdrawn as (
    update public.driver_offers o
       set status = 'rejected',
           negotiation_status = case
             when o.negotiation_status in ('countered','driver_countered')
               then 'rejected'
             else o.negotiation_status
           end,
           counter_response_at = pg_catalog.now()
     where o.driver_id in (select i.id from ineligible i)
       and o.status = 'pending'
       and exists (
         select 1 from public.bookings b
         where b.id = o.booking_id
           and b.status = 'pending'
           and b.driver_id is null
       )
    returning o.booking_id
  )
  insert into public.notifications
    (user_id,booking_id,notification_type,title,body)
  select distinct b.customer_id,b.id,'driver_document_offer_withdrawn',
    'Driver offer withdrawn',
    'This driver or vehicle no longer meets current document or active service-area requirements. You can continue reviewing other available offers.'
  from withdrawn w
  join public.bookings b on b.id = w.booking_id
  where b.customer_id is not null;

  if v_disabled > 0 then
    delete from public.driver_presence
     where driver_id = any(v_disabled_ids);

    insert into public.notifications(user_id,notification_type,title,body)
    select id,'driver_documents_expired','You have been taken offline',
      'A required identity, driving licence or vehicle document is expired, missing or awaiting approval, or your service area is inactive. Upload current documents and wait for approval before going online again. Any active trip was left uninterrupted.'
    from unnest(v_disabled_ids) as id;
  end if;

  return v_disabled;
end;
$function$;

-- Run the availability safeguard whenever a driver submits a replacement
-- identity or licence document. The helper itself ignores all other types.
drop trigger if exists disable_driver_after_core_document_upload
  on public.driver_verification_documents;
create trigger disable_driver_after_core_document_upload
after insert on public.driver_verification_documents
for each row
execute function private.disable_driver_after_core_document_upload();

-- This helper is trigger-only; application roles must not invoke it directly.
revoke all on function private.disable_driver_after_core_document_upload()
  from public, anon, authenticated;
