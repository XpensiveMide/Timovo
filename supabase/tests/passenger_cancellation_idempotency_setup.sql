create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end
$roles$;
create or replace function auth.uid()
returns uuid language sql stable
as $function$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $function$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable as $$ select true $$;
create table public.profiles(id uuid primary key,role text not null);
create table public.drivers(id uuid primary key);
create table public.admin_users(user_id uuid primary key);
create table public.bookings(
  id uuid primary key,customer_id uuid not null,driver_id uuid,status text not null,
  cancelled_at timestamptz,cancelled_by uuid,cancellation_reason text
);
create table public.driver_offers(
  id uuid primary key default gen_random_uuid(),booking_id uuid not null,driver_id uuid not null,status text not null
);
create table public.notifications(
  id uuid primary key default gen_random_uuid(),user_id uuid not null,booking_id uuid not null,
  notification_type text not null,title text not null,body text not null
);
insert into public.profiles(id,role) values
 ('10000000-0000-4000-8000-000000000001','customer'),
 ('10000000-0000-4000-8000-000000000002','driver'),
 ('10000000-0000-4000-8000-000000000003','customer'),
 ('10000000-0000-4000-8000-000000000004','customer');
insert into public.drivers(id) values ('10000000-0000-4000-8000-000000000002');
insert into public.admin_users(user_id) values ('10000000-0000-4000-8000-000000000003');
insert into public.bookings(id,customer_id,driver_id,status,cancelled_by) values
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001',null,'pending',null),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','accepted',null),
 ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','arrived',null),
 ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','completed',null),
 ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','cancelled','10000000-0000-4000-8000-000000000002');
insert into public.driver_offers(booking_id,driver_id,status) values
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','pending'),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','pending');
