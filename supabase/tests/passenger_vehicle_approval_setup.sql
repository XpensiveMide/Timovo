create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
end
$roles$;
create table auth.users(id uuid primary key);
create or replace function auth.uid()
returns uuid language sql stable
as $function$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $function$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable as $$ select true $$;

create table public.profiles(id uuid primary key,role text not null,full_name text);
create table public.drivers(id uuid primary key);
create table public.admin_users(user_id uuid primary key);
create table public.vehicles(
  id uuid primary key,driver_id uuid not null,verification_status text not null,
  make text,model text,color text,plate_number text,documents_current boolean not null default true
);
create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean language sql stable security definer set search_path=''
as $function$ select coalesce((select v.documents_current from public.vehicles v where v.id=p_vehicle_id),false) $function$;
create table public.bookings(
  id uuid primary key,customer_id uuid not null,driver_id uuid,vehicle_id uuid,status text not null
);

insert into auth.users(id) values
 ('10000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002'),
 ('10000000-0000-4000-8000-000000000003'),
 ('10000000-0000-4000-8000-000000000004');
insert into public.profiles(id,role,full_name) values
 ('10000000-0000-4000-8000-000000000001','customer','Passenger One'),
 ('10000000-0000-4000-8000-000000000002','driver','Driver One'),
 ('10000000-0000-4000-8000-000000000003','customer','Admin One'),
 ('10000000-0000-4000-8000-000000000004','customer','Passenger Two');
insert into public.drivers(id) values ('10000000-0000-4000-8000-000000000002');
insert into public.admin_users(user_id) values ('10000000-0000-4000-8000-000000000003');
insert into public.vehicles(id,driver_id,verification_status,make,model,color,plate_number,documents_current) values
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','approved','Toyota','Corolla','Silver','ABC-123XY',true),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','approved','Honda','Accord','Black','DEF-456XY',true),
 ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002','pending','Nissan','Altima','White','GHI-789XY',true),
 ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000002','approved','Hyundai','Elantra','Blue','JKL-012XY',false);
insert into public.bookings(id,customer_id,driver_id,vehicle_id,status) values
 ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','arrived'),
 ('30000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','arrived'),
 ('30000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','arrived'),
 ('30000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000003','arrived'),
 ('30000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000004','arrived'),
 ('30000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','accepted'),
 ('30000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','arrived');
