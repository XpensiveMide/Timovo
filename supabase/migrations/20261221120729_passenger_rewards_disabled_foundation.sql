-- Passenger rewards: disabled-by-default storage foundation only.
-- No earning, redemption, expiry, referral awards, or cash value is enabled here.
-- All writes remain unavailable to browser roles until transactional RPCs and
-- product-approved earning/redemption rules are implemented in a later change.

create table if not exists public.passenger_rewards_program (
  id smallint primary key default 1 check (id = 1),
  enabled boolean not null default false check (enabled = false),
  currency text not null default 'POINTS' check (currency = 'POINTS'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into public.passenger_rewards_program (id, enabled, currency)
values (1, false, 'POINTS')
on conflict (id) do update
set enabled = false,
    currency = 'POINTS',
    updated_at = now();

create table if not exists public.passenger_rewards_accounts (
  passenger_id uuid primary key references auth.users(id) on delete restrict,
  points_balance bigint not null default 0 check (points_balance >= 0),
  lifetime_earned bigint not null default 0 check (lifetime_earned >= 0),
  lifetime_redeemed bigint not null default 0 check (lifetime_redeemed >= 0),
  account_status text not null default 'active'
    check (account_status in ('active','suspended','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (lifetime_redeemed <= lifetime_earned)
);

create table if not exists public.passenger_rewards_ledger (
  id uuid primary key default gen_random_uuid(),
  passenger_id uuid not null references auth.users(id) on delete restrict,
  entry_type text not null
    check (entry_type in ('welcome','trip_earned','referral','promotion','redemption','expiry','reversal','admin_adjustment')),
  points_delta bigint not null check (points_delta <> 0),
  booking_id uuid references public.bookings(id) on delete restrict,
  related_entry_id uuid references public.passenger_rewards_ledger(id) on delete restrict,
  idempotency_key text not null unique
    check (char_length(btrim(idempotency_key)) between 8 and 200),
  description text not null check (char_length(btrim(description)) between 3 and 240),
  metadata jsonb not null default '{}'::jsonb
    check (jsonb_typeof(metadata) = 'object'),
  created_at timestamptz not null default now(),
  constraint passenger_rewards_ledger_reversal_reference_check
    check (entry_type <> 'reversal' or related_entry_id is not null),
  constraint passenger_rewards_ledger_booking_entry_check
    check (entry_type not in ('trip_earned') or booking_id is not null)
);

create index if not exists passenger_rewards_ledger_passenger_created_idx
  on public.passenger_rewards_ledger(passenger_id, created_at desc, id desc);
create index if not exists passenger_rewards_ledger_booking_idx
  on public.passenger_rewards_ledger(booking_id)
  where booking_id is not null;

alter table public.passenger_rewards_program enable row level security;
alter table public.passenger_rewards_accounts enable row level security;
alter table public.passenger_rewards_ledger enable row level security;

revoke all on public.passenger_rewards_program from public, anon, authenticated;
revoke all on public.passenger_rewards_accounts from public, anon, authenticated;
revoke all on public.passenger_rewards_ledger from public, anon, authenticated;

grant select on public.passenger_rewards_accounts to authenticated;
grant select on public.passenger_rewards_ledger to authenticated;
grant all on public.passenger_rewards_program to service_role;
grant all on public.passenger_rewards_accounts to service_role;
grant all on public.passenger_rewards_ledger to service_role;

drop policy if exists passenger_rewards_account_read_own on public.passenger_rewards_accounts;
create policy passenger_rewards_account_read_own
  on public.passenger_rewards_accounts
  for select to authenticated
  using (
    passenger_id = (select auth.uid())
    and (select private.timovo_session_is_active())
  );

drop policy if exists passenger_rewards_ledger_read_own on public.passenger_rewards_ledger;
create policy passenger_rewards_ledger_read_own
  on public.passenger_rewards_ledger
  for select to authenticated
  using (
    passenger_id = (select auth.uid())
    and (select private.timovo_session_is_active())
  );

create or replace function private.reject_passenger_rewards_ledger_mutation()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  raise exception 'Passenger rewards ledger entries are immutable';
end;
$function$;

revoke all on function private.reject_passenger_rewards_ledger_mutation() from public, anon, authenticated;

drop trigger if exists passenger_rewards_ledger_immutable on public.passenger_rewards_ledger;
create trigger passenger_rewards_ledger_immutable
  before update or delete on public.passenger_rewards_ledger
  for each row execute function private.reject_passenger_rewards_ledger_mutation();

comment on table public.passenger_rewards_program is
  'Passenger rewards program switch. Intentionally locked off until approved earning, redemption and refund rules are implemented.';
comment on table public.passenger_rewards_accounts is
  'Passenger-only points account. Points are not cash, wallet funds, or driver earnings.';
comment on table public.passenger_rewards_ledger is
  'Append-only passenger rewards audit ledger. Writes are reserved for future trusted transactional services.';
