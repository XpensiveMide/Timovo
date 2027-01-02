-- Focused PostgreSQL 17 fixture for the branch-only vehicle document review guard and RPC.
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
create schema if not exists auth;
create or replace function auth.uid() returns uuid language sql stable as $$
 select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
create or replace function auth.jwt() returns jsonb language sql stable as $$
 select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid(),auth.jwt() to authenticated;

create table public.admin_users(user_id uuid primary key);
create table public.drivers(id uuid primary key, verification_status text not null, is_available boolean not null);
create table public.vehicles(
 id uuid primary key, driver_id uuid not null references public.drivers(id),
 verification_status text not null, review_note text, reviewed_at timestamptz,
 reviewed_by uuid, verified_at timestamptz
);
create table public.bookings(
 id uuid primary key, driver_id uuid, vehicle_id uuid, status text not null
);
create table public.vehicle_verification_documents(
 id uuid primary key, vehicle_id uuid not null references public.vehicles(id),
 driver_id uuid not null references public.drivers(id), document_type text not null,
 object_path text not null, valid_until date, review_status text not null,
 review_note text, reviewed_at timestamptz, reviewed_by uuid
);

create or replace function public.is_admin_aal2()
returns boolean language sql stable security definer set search_path=''
as $$
 select (select auth.uid()) is not null
   and coalesce((select auth.jwt()->>'aal'),'')='aal2'
   and exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()));
$$;
revoke all on function public.is_admin_aal2() from public,anon;
grant execute on function public.is_admin_aal2() to authenticated;

insert into public.admin_users values ('33333333-3333-4333-8333-333333333333');
insert into public.drivers values
 ('11111111-1111-4111-8111-111111111111','approved',true);
insert into public.vehicles values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','approved',null,now(),'33333333-3333-4333-8333-333333333333',now());
insert into public.vehicle_verification_documents values
 ('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111','insurance','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/insurance.pdf',
  (now() at time zone 'Africa/Lagos')::date+30,'pending',null,null,null),
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111','roadworthiness','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/road.pdf',
  (now() at time zone 'Africa/Lagos')::date-1,'pending',null,null,null),
 ('ffffffff-ffff-4fff-8fff-ffffffffffff','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111','vehicle_registration','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/registration.pdf',
  null,'pending',null,null,null),
 ('abababab-abab-4bab-8bab-abababababab','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111','insurance','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/insurance-missing-expiry.pdf',
  null,'pending',null,null,null),
 ('bcbcbcbc-bcbc-4bcb-8bcb-bcbcbcbcbcbc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111','vehicle_registration','11111111-1111-4111-8111-111111111111/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/registration-expired.pdf',
  (now() at time zone 'Africa/Lagos')::date-1,'pending',null,null,null);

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

create trigger guard_vehicle_document_review_fields_trigger
before insert or update on public.vehicle_verification_documents
for each row execute function public.guard_vehicle_document_review_fields();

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

revoke all on function public.admin_review_vehicle_document(uuid,text,text) from public,anon;
grant execute on function public.admin_review_vehicle_document(uuid,text,text) to authenticated;
grant select,insert,update on public.vehicle_verification_documents to authenticated;
grant select,update on public.vehicles,public.drivers,public.bookings to authenticated;


-- Driver identity/licence review trigger fixture: keep this body aligned with
-- public.guard_driver_document_expiry() in migration 202612100013.
create table public.driver_verification_documents(
 id uuid primary key, driver_id uuid not null references public.drivers(id),
 document_type text not null, object_path text not null, valid_until date,
 review_status text, review_note text, reviewed_at timestamptz, reviewed_by uuid
);
grant select,insert,update on public.driver_verification_documents to authenticated;
insert into public.driver_verification_documents values
 ('12121212-1212-4212-8212-121212121212','11111111-1111-4111-8111-111111111111',
  'drivers_license','11111111-1111-4111-8111-111111111111/license.pdf',
  (now() at time zone 'Africa/Lagos')::date+90,'pending',null,null,null),
 ('13131313-1313-4313-8313-131313131313','11111111-1111-4111-8111-111111111111',
  'identity','11111111-1111-4111-8111-111111111111/identity.pdf',
  null,'pending',null,null,null);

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

create trigger guard_driver_document_expiry_trigger
before insert or update on public.driver_verification_documents
for each row execute function public.guard_driver_document_expiry();


-- Apply the exact forward migration under test after both document tables exist.
create schema if not exists private;
\ir ../migrations/20270102000200_require_reasons_for_verification_document_rejection.sql
