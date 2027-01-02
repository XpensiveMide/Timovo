\set ON_ERROR_STOP on
create schema if not exists auth;
create schema if not exists private;
create schema if not exists storage;
create table storage.objects(bucket_id text not null,name text not null,primary key(bucket_id,name));
create or replace function auth.uid() returns uuid language sql stable as $$
 select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;

create table public.drivers(
 id uuid primary key, verification_status text not null, is_available boolean not null,
 operating_state text, operating_city text, vehicle_arrangement text,
 partner_vehicle_permission boolean, partner_vehicle_owner_name text,
 partner_vehicle_owner_phone text, rental_provider text
);
create table public.admin_users(user_id uuid primary key);
create table public.driver_presence(
 driver_id uuid primary key references public.drivers(id),
 latitude double precision, longitude double precision, updated_at timestamptz default now()
);
create or replace function private.timovo_session_is_active()
returns boolean language sql stable set search_path='pg_catalog'
as 'select current_setting(''request.jwt.claim.timovo_session_active'',true) is distinct from ''false''';
create table public.vehicles(
 id uuid primary key, driver_id uuid not null references public.drivers(id),
 verification_status text not null, vehicle_type text not null default 'car',
 review_note text, reviewed_at timestamptz, reviewed_by uuid, verified_at timestamptz
);
create table public.service_cities(
 state text not null, city text not null, country text not null, is_active boolean not null
);
create table public.bookings(
 id uuid primary key, driver_id uuid, vehicle_id uuid, status text not null
);
create table public.driver_verification_documents(
 id uuid primary key, driver_id uuid not null, document_type text not null,
 review_status text not null, valid_until date, submitted_at timestamptz not null default now(),
 object_path text, review_note text, reviewed_at timestamptz, reviewed_by uuid
);
create or replace function public.assert_admin_mfa()
returns void language plpgsql as $$ begin return; end $$;
create table public.vehicle_verification_documents(
 id uuid primary key, vehicle_id uuid not null, driver_id uuid, document_type text not null,
 review_status text not null, valid_until date, submitted_at timestamptz not null default now(),
 object_path text, review_note text, reviewed_at timestamptz, reviewed_by uuid
);

-- The isolated fixture models the authenticated document-upload path; production
-- permissions and row-level policies are tested separately against migrations.
grant insert on public.vehicle_verification_documents to authenticated;

create or replace function public.driver_has_current_driver_documents(p_driver_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select coalesce((
  select d.review_status='approved'
   and d.valid_until >= ((now() at time zone 'Africa/Lagos')::date)
  from public.driver_verification_documents d
  where d.driver_id=p_driver_id and d.document_type='drivers_license'
  order by d.submitted_at desc,d.id desc limit 1
 ),false)
$$;
create or replace function public.driver_has_current_license(p_driver_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select public.driver_has_current_driver_documents(p_driver_id ) $$;

create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean language sql stable security definer set search_path='pg_catalog'
as $$
 with latest as (
  select distinct on(document_type) document_type,review_status,valid_until
  from public.vehicle_verification_documents
  where vehicle_id=p_vehicle_id and document_type in ('vehicle_registration','insurance','roadworthiness')
  order by document_type,submitted_at desc,id desc
 )
 select
 coalesce((select review_status='approved' and (valid_until is null or valid_until >= ((now() at time zone 'Africa/Lagos')::date)) from latest where document_type='vehicle_registration'),false)
 and coalesce((select review_status='approved' and valid_until is not null and valid_until >= ((now() at time zone 'Africa/Lagos')::date) from latest where document_type='insurance'),false)
 and coalesce((select review_status='approved' and valid_until is not null and valid_until >= ((now() at time zone 'Africa/Lagos')::date) from latest where document_type='roadworthiness'),not exists(select 1 from public.vehicle_verification_documents where vehicle_id=p_vehicle_id and document_type='roadworthiness'))
$$;
