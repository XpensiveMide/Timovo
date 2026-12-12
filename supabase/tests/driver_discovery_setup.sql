-- Isolated fixture for the live nearby-driver discovery migration.
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;

create schema if not exists auth;
create or replace function auth.uid()
returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;

create table public.profiles (
  id uuid primary key,
  full_name text,
  avatar_url text,
  role text not null
);
create table public.drivers (
  id uuid primary key references public.profiles(id),
  verification_status text not null,
  is_available boolean not null default false,
  operating_state text,
  operating_city text
);
create table public.vehicles (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  vehicle_type text not null,
  make text,
  model text,
  color text,
  verification_status text not null,
  verified_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.driver_verification_documents (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  document_type text not null,
  review_status text not null,
  valid_until date
);
create table public.vehicle_verification_documents (
  id uuid primary key,
  vehicle_id uuid not null references public.vehicles(id),
  document_type text not null,
  review_status text not null,
  valid_until date
);
create or replace function public.driver_has_current_license(p_driver_id uuid)
returns boolean language sql stable as $fn$
  select exists (
    select 1 from public.driver_verification_documents d
    where d.driver_id=p_driver_id and d.document_type='drivers_license'
      and d.review_status='approved' and d.valid_until >= (now() at time zone 'Africa/Lagos')::date
  );
$fn$;
create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean language sql stable as $fn$
  select exists (
    select 1 from public.vehicle_verification_documents d
    where d.vehicle_id=p_vehicle_id and d.document_type='vehicle_registration'
      and d.review_status='approved' and (d.valid_until is null or d.valid_until >= (now() at time zone 'Africa/Lagos')::date)
  ) and exists (
    select 1 from public.vehicle_verification_documents d
    where d.vehicle_id=p_vehicle_id and d.document_type='insurance'
      and d.review_status='approved' and d.valid_until >= (now() at time zone 'Africa/Lagos')::date
  ) and (
    not exists (select 1 from public.vehicle_verification_documents d where d.vehicle_id=p_vehicle_id and d.document_type='roadworthiness')
    or exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id=p_vehicle_id and d.document_type='roadworthiness'
        and d.review_status='approved' and d.valid_until >= (now() at time zone 'Africa/Lagos')::date
    )
  );
$fn$;

create table public.service_cities (
  id uuid primary key,
  city text not null,
  state text not null,
  country text not null,
  is_active boolean not null default false
);
create table public.bookings (
  id uuid primary key,
  status text not null,
  agreed_fare numeric,
  trip_completed_at timestamptz,
  pickup text,
  destination text,
  city text,
  state text,
  service_type text,
  vehicle_type text
);

insert into public.profiles(id,full_name,role) values
 ('10000000-0000-4000-8000-000000000001','Passenger One','customer'),
 ('10000000-0000-4000-8000-000000000002','Driver Approved','driver'),
 ('10000000-0000-4000-8000-000000000003','Driver Unavailable','driver'),
 ('10000000-0000-4000-8000-000000000004','Driver Unverified','driver'),
 ('10000000-0000-4000-8000-000000000005','Driver Inactive Town','driver'),
 ('10000000-0000-4000-8000-000000000006','Driver Stale GPS','driver'),
 ('10000000-0000-4000-8000-000000000007','Driver No Approved Vehicle','driver'),
 ('10000000-0000-4000-8000-000000000008','Non Passenger','admin'),
 ('10000000-0000-4000-8000-000000000009','Driver Missing Licence','driver');

insert into public.drivers(id,verification_status,is_available,operating_state,operating_city) values
 ('10000000-0000-4000-8000-000000000002','approved',true,'Ekiti','Igbara-Odo'),
 ('10000000-0000-4000-8000-000000000003','approved',false,'Ekiti','Igbara-Odo'),
 ('10000000-0000-4000-8000-000000000004','pending',true,'Ekiti','Igbara-Odo'),
 ('10000000-0000-4000-8000-000000000005','approved',true,'Ekiti','Inactive Town'),
 ('10000000-0000-4000-8000-000000000006','approved',true,'Ekiti','Igbara-Odo'),
 ('10000000-0000-4000-8000-000000000007','approved',true,'Ekiti','Igbara-Odo'),
 ('10000000-0000-4000-8000-000000000009','approved',true,'Ekiti','Igbara-Odo');

insert into public.vehicles(id,driver_id,vehicle_type,make,model,color,verification_status,verified_at) values
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','car','Toyota','Corolla','Black','approved',now()),
 ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000003','car','Honda','Civic','Blue','approved',now()),
 ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000004','car','Toyota','Camry','Silver','approved',now()),
 ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000005','car','Lexus','ES','White','approved',now()),
 ('20000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000006','car','Kia','Rio','Red','approved',now()),
 ('20000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000007','car','Hyundai','Accent','Grey','pending',null),
 ('20000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000009','car','Honda','Accord','White','approved',now());

insert into public.driver_verification_documents(id,driver_id,document_type,review_status,valid_until) values
 ('40000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','drivers_license','approved',(now() at time zone 'Africa/Lagos')::date + 365);
insert into public.vehicle_verification_documents(id,vehicle_id,document_type,review_status,valid_until) values
 ('50000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','vehicle_registration','approved',null),
 ('50000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000002','insurance','approved',(now() at time zone 'Africa/Lagos')::date + 365);

insert into public.service_cities(id,city,state,country,is_active) values
 ('30000000-0000-4000-8000-000000000001','Igbara-Odo','Ekiti','Nigeria',true),
 ('30000000-0000-4000-8000-000000000002','Inactive Town','Ekiti','Nigeria',false);
