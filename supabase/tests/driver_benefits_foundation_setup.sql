create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
 if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
 if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
 if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
end
$roles$;
create or replace function auth.uid() returns uuid language sql stable
as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create or replace function private.timovo_session_is_active() returns boolean language sql stable
as $$ select coalesce(nullif(current_setting('app.session_active',true),''),'true')::boolean $$;
grant usage on schema public,auth,private to authenticated,service_role;
grant execute on function auth.uid() to authenticated,service_role;
grant execute on function private.timovo_session_is_active() to authenticated,service_role;
create table public.drivers(id uuid primary key);
create table public.admin_users(user_id uuid primary key);
create table public.bookings(id uuid primary key);
insert into public.drivers(id) values
 ('10000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002'),
 ('10000000-0000-4000-8000-000000000003');
insert into public.admin_users(user_id) values('10000000-0000-4000-8000-000000000003');
insert into public.bookings(id) values('20000000-0000-4000-8000-000000000001');
