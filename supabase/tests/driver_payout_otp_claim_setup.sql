create schema if not exists auth;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
end
$roles$;
create or replace function auth.role()
returns text language sql stable
as $function$
  select current_setting('request.jwt.claim.role',true)
$function$;
drop table if exists public.driver_payout_transfers;
create table public.driver_payout_transfers(
  reference text primary key,
  status text not null,
  updated_at timestamptz not null default now()
);
insert into public.driver_payout_transfers(reference,status)
values ('otp-claim-test-001','otp'),('otp-claim-test-002','pending');
