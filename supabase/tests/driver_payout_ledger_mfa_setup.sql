-- Disposable PostgreSQL fixture for payout-ledger row-level security.
create schema if not exists auth;
create schema if not exists private;

do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end
$roles$;

create or replace function auth.uid()
returns uuid
language sql stable
as $function$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$function$;

create or replace function auth.jwt()
returns jsonb
language sql stable
as $function$
  select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$function$;

create or replace function private.timovo_session_is_active()
returns boolean
language sql stable
as $function$
  select coalesce(current_setting('request.timovo.session_active',true),'false')='true'
$function$;

grant usage on schema auth,private to authenticated;
grant execute on function auth.uid() to authenticated;
grant execute on function auth.jwt() to authenticated;
grant execute on function private.timovo_session_is_active() to authenticated;

drop table if exists public.driver_payout_ledger cascade;
drop table if exists public.admin_users cascade;

create table public.admin_users(user_id uuid primary key);
create table public.driver_payout_ledger(
  id integer generated always as identity primary key,
  driver_id uuid not null,
  amount_kobo bigint not null
);

insert into public.admin_users(user_id)
values ('00000000-0000-0000-0000-0000000000a1');

insert into public.driver_payout_ledger(driver_id,amount_kobo)
values
 ('00000000-0000-0000-0000-0000000000d1',10000),
 ('00000000-0000-0000-0000-0000000000d2',20000);

alter table public.driver_payout_ledger enable row level security;
grant select on public.driver_payout_ledger,public.admin_users to authenticated;

create policy admin_reads_payout_ledger
on public.driver_payout_ledger
for select to authenticated
using (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));

create policy driver_reads_own_payout_ledger
on public.driver_payout_ledger
for select to authenticated
using (driver_id=auth.uid());
