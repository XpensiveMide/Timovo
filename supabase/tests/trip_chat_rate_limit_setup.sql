create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
  if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
end
$roles$;
create or replace function auth.uid()
returns uuid language sql stable
as $function$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $function$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $function$ select coalesce(nullif(current_setting('app.session_active',true),''),'true')::boolean $function$;

create table public.bookings(
  id uuid primary key,customer_id uuid not null,driver_id uuid,status text not null
);
create table public.trip_messages(
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null,sender_id uuid not null,body text not null,
  created_at timestamptz not null default now()
);
grant insert on public.trip_messages to authenticated;

insert into public.bookings(id,customer_id,driver_id,status) values
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','accepted'),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','arrived'),
 ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','in_progress'),
 ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','accepted'),
 ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','completed');
