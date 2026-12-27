-- TIMOVO driver benefits foundation: disabled by default.
-- No points, cash bonuses, gifts, welfare credits or payouts are issued by this migration.
-- Programme activation and award rules require a separately reviewed release.

create table if not exists public.driver_benefits_program (
  id smallint primary key default 1 check (id=1),
  enabled boolean not null default false check (enabled=false),
  currency text not null default 'POINTS' check (currency='POINTS'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
insert into public.driver_benefits_program(id,enabled,currency)
values(1,false,'POINTS')
on conflict(id) do update set enabled=false,currency='POINTS',updated_at=now();

create table if not exists public.driver_benefits_accounts (
  driver_id uuid primary key references public.drivers(id) on delete restrict,
  points_balance bigint not null default 0 check(points_balance>=0),
  lifetime_earned bigint not null default 0 check(lifetime_earned>=0),
  lifetime_redeemed bigint not null default 0 check(lifetime_redeemed>=0),
  account_status text not null default 'active' check(account_status in ('active','suspended','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check(lifetime_redeemed<=lifetime_earned)
);

create table if not exists public.driver_benefits_ledger (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references public.drivers(id) on delete restrict,
  entry_type text not null check(entry_type in ('welcome','completed_trip','safe_driving','referral','promotion','redemption','expiry','reversal','admin_adjustment')),
  points_delta bigint not null check(points_delta<>0),
  booking_id uuid references public.bookings(id) on delete restrict,
  related_entry_id uuid references public.driver_benefits_ledger(id) on delete restrict,
  idempotency_key text not null unique check(char_length(btrim(idempotency_key)) between 8 and 200),
  description text not null check(char_length(btrim(description)) between 3 and 240),
  metadata jsonb not null default '{}'::jsonb check(jsonb_typeof(metadata)='object'),
  created_at timestamptz not null default now(),
  constraint driver_benefits_reversal_reference_check
    check(entry_type<>'reversal' or related_entry_id is not null),
  constraint driver_benefits_trip_entry_check
    check(entry_type<>'completed_trip' or booking_id is not null)
);
create index if not exists driver_benefits_ledger_driver_created_idx
  on public.driver_benefits_ledger(driver_id,created_at desc,id desc);
create index if not exists driver_benefits_ledger_booking_idx
  on public.driver_benefits_ledger(booking_id) where booking_id is not null;

alter table public.driver_benefits_program enable row level security;
alter table public.driver_benefits_accounts enable row level security;
alter table public.driver_benefits_ledger enable row level security;
revoke all on public.driver_benefits_program from public,anon,authenticated;
revoke all on public.driver_benefits_accounts from public,anon,authenticated;
revoke all on public.driver_benefits_ledger from public,anon,authenticated;
grant select on public.driver_benefits_accounts to authenticated;
grant select on public.driver_benefits_ledger to authenticated;
grant all on public.driver_benefits_program to service_role;
grant all on public.driver_benefits_accounts to service_role;
grant select,insert on public.driver_benefits_ledger to service_role;
revoke update,delete,truncate,references,trigger on public.driver_benefits_ledger from service_role;

drop policy if exists driver_benefits_account_read_own on public.driver_benefits_accounts;
create policy driver_benefits_account_read_own on public.driver_benefits_accounts
for select to authenticated using(
 driver_id=(select auth.uid())
 and (select private.timovo_session_is_active())
 and exists(select 1 from public.drivers d where d.id=(select auth.uid()))
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
);
drop policy if exists driver_benefits_ledger_read_own on public.driver_benefits_ledger;
create policy driver_benefits_ledger_read_own on public.driver_benefits_ledger
for select to authenticated using(
 driver_id=(select auth.uid())
 and (select private.timovo_session_is_active())
 and exists(select 1 from public.drivers d where d.id=(select auth.uid()))
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
);

create or replace function private.reject_driver_benefits_ledger_mutation()
returns trigger language plpgsql set search_path=''
as $function$
begin
 raise exception 'Driver benefits ledger entries are immutable';
end;
$function$;
revoke all on function private.reject_driver_benefits_ledger_mutation() from public,anon,authenticated,service_role;
drop trigger if exists driver_benefits_ledger_immutable on public.driver_benefits_ledger;
create trigger driver_benefits_ledger_immutable before update or delete on public.driver_benefits_ledger
for each row execute function private.reject_driver_benefits_ledger_mutation();

create or replace function public.driver_get_benefits_summary()
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_enabled boolean:=false;
 v_balance bigint:=0;
 v_earned bigint:=0;
 v_redeemed bigint:=0;
 v_recent jsonb:='[]'::jsonb;
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active' using errcode='42501';
 end if;
 if v_user is null
  or not exists(select 1 from public.drivers d where d.id=v_user)
  or exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Sign in to a registered TIMOVO driver account to view driver benefits' using errcode='42501';
 end if;
 select coalesce(p.enabled,false) into v_enabled from public.driver_benefits_program p where p.id=1;
 if not v_enabled then
  return jsonb_build_object(
   'enabled',false,'currency','POINTS','balance',null,'lifetime_earned',null,'lifetime_redeemed',null,
   'recent_activity','[]'::jsonb,
   'message','Driver benefits are being prepared. No points, cash bonuses, gifts or welfare credits are currently active or redeemable.'
  );
 end if;
 select a.points_balance,a.lifetime_earned,a.lifetime_redeemed
 into v_balance,v_earned,v_redeemed
 from public.driver_benefits_accounts a where a.driver_id=v_user and a.account_status='active';
 select coalesce(jsonb_agg(jsonb_build_object(
  'entry_type',x.entry_type,'points_delta',x.points_delta,'description',x.description,'created_at',x.created_at
 ) order by x.created_at desc),'[]'::jsonb)
 into v_recent
 from(select entry_type,points_delta,description,created_at from public.driver_benefits_ledger
      where driver_id=v_user order by created_at desc limit 10)x;
 return jsonb_build_object(
  'enabled',true,'currency','POINTS','balance',coalesce(v_balance,0),
  'lifetime_earned',coalesce(v_earned,0),'lifetime_redeemed',coalesce(v_redeemed,0),
  'recent_activity',v_recent,
  'message','Driver benefit points are separate from trip earnings and are not cash or payout funds.'
 );
end;
$function$;
revoke all on function public.driver_get_benefits_summary() from public,anon;
grant execute on function public.driver_get_benefits_summary() to authenticated;

comment on table public.driver_benefits_program is
 'Driver benefits programme switch. Disabled until approved funded programmes and earning/redemption rules are released.';
comment on table public.driver_benefits_accounts is
 'Driver-only benefits points account, separate from driver earnings and payout ledgers.';
comment on table public.driver_benefits_ledger is
 'Append-only driver benefits audit ledger. Trusted future services may append; browser users cannot mutate entries.';
