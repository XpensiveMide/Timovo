-- TIMOVO passenger rewards foundation
-- Staged for review; this migration is NOT applied to production by this commit.
begin;

create table if not exists public.passenger_reward_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  points_balance bigint not null default 0 check (points_balance >= 0),
  lifetime_points bigint not null default 0 check (lifetime_points >= 0),
  tier text not null default 'starter' check (tier in ('starter','silver','gold','platinum')),
  referral_code text not null unique,
  referred_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint passenger_reward_no_self_referral check (referred_by is null or referred_by <> user_id)
);

create table if not exists public.passenger_reward_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  booking_id uuid references public.bookings(id) on delete set null,
  event_type text not null check (event_type in ('ride_earned','referral_bonus','admin_adjustment','redeemed','expired','reversal')),
  points_delta bigint not null check (points_delta <> 0),
  description text not null,
  idempotency_key text not null unique,
  created_at timestamptz not null default now()
);

create table if not exists public.passenger_referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_id uuid not null references auth.users(id) on delete cascade,
  referred_user_id uuid not null unique references auth.users(id) on delete cascade,
  referral_code text not null,
  status text not null default 'pending' check (status in ('pending','qualified','rejected')),
  qualified_booking_id uuid references public.bookings(id) on delete set null,
  created_at timestamptz not null default now(),
  qualified_at timestamptz,
  constraint passenger_referral_not_self check (referrer_id <> referred_user_id)
);

create index if not exists passenger_reward_ledger_user_created_idx
  on public.passenger_reward_ledger(user_id, created_at desc);
create index if not exists passenger_referrals_referrer_status_idx
  on public.passenger_referrals(referrer_id, status);

alter table public.passenger_reward_accounts enable row level security;
alter table public.passenger_reward_ledger enable row level security;
alter table public.passenger_referrals enable row level security;

drop policy if exists passenger_reward_account_read_own on public.passenger_reward_accounts;
create policy passenger_reward_account_read_own on public.passenger_reward_accounts
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists passenger_reward_ledger_read_own on public.passenger_reward_ledger;
create policy passenger_reward_ledger_read_own on public.passenger_reward_ledger
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists passenger_referrals_read_own on public.passenger_referrals;
create policy passenger_referrals_read_own on public.passenger_referrals
  for select to authenticated using (referrer_id = (select auth.uid()) or referred_user_id = (select auth.uid()));

revoke all on public.passenger_reward_accounts from anon, authenticated;
revoke all on public.passenger_reward_ledger from anon, authenticated;
revoke all on public.passenger_referrals from anon, authenticated;
grant select on public.passenger_reward_accounts to authenticated;
grant select on public.passenger_reward_ledger to authenticated;
grant select on public.passenger_referrals to authenticated;

create or replace function public.timovo_create_passenger_reward_account()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  generated_code text;
begin
  generated_code := 'TIMO' || upper(substr(replace(new.id::text, '-', ''), 1, 10));
  insert into public.passenger_reward_accounts(user_id, referral_code)
  values (new.id, generated_code)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists timovo_create_passenger_reward_account on auth.users;
create trigger timovo_create_passenger_reward_account
  after insert on auth.users
  for each row execute function public.timovo_create_passenger_reward_account();

create or replace function public.timovo_get_my_rewards()
returns table(points_balance bigint, lifetime_points bigint, tier text, referral_code text)
language plpgsql
security definer
set search_path = ''
as $\n
declare caller_id uuid := auth.uid();
begin
  if caller_id is null then raise exception 'Authentication required'; end if;
  insert into public.passenger_reward_accounts(user_id, referral_code)
  values (caller_id, 'TIMO' || upper(substr(replace(caller_id::text, '-', ''), 1, 10)))
  on conflict (user_id) do nothing;
  return query
    select a.points_balance, a.lifetime_points, a.tier, a.referral_code
    from public.passenger_reward_accounts a where a.user_id = caller_id;
end;\n$;\n\ncreate or replace function public.timovo_set_passenger_referral(p_referral_code text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  referrer uuid;
begin
  if caller_id is null then raise exception 'Authentication required'; end if;
  if p_referral_code is null or length(trim(p_referral_code)) < 4 then
    raise exception 'Invalid referral code';
  end if;
  select user_id into referrer
  from public.passenger_reward_accounts
  where referral_code = upper(trim(p_referral_code));
  if referrer is null or referrer = caller_id then return false; end if;

  update public.passenger_reward_accounts
     set referred_by = referrer, updated_at = now()
   where user_id = caller_id and referred_by is null;
  if not found then return false; end if;

  insert into public.passenger_referrals(referrer_id, referred_user_id, referral_code)
  values (referrer, caller_id, upper(trim(p_referral_code)))
  on conflict (referred_user_id) do nothing;
  return found;
end;
$$;

create or replace function public.timovo_award_completed_ride_points()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  awarded_points bigint;
  fare numeric;
  referrer uuid;
begin
  if new.status = 'completed' and old.status is distinct from 'completed' then
    fare := greatest(coalesce(new.agreed_fare, 0), 0);
    -- One point per ₦100 of completed fare; round down and cap abuse.
    awarded_points := least(floor(fare / 100)::bigint, 5000);
    if awarded_points > 0 then
      insert into public.passenger_reward_accounts(user_id, referral_code)
      values (new.customer_id, 'TIMO' || upper(substr(replace(new.customer_id::text, '-', ''), 1, 10)))
      on conflict (user_id) do nothing;

      insert into public.passenger_reward_ledger(user_id, booking_id, event_type, points_delta, description, idempotency_key)
      values (new.customer_id, new.id, 'ride_earned', awarded_points,
              'Points earned for a completed TIMOVO ride', 'ride:' || new.id::text)
      on conflict (idempotency_key) do nothing;

      if found then
        update public.passenger_reward_accounts
           set points_balance = points_balance + awarded_points,
               lifetime_points = lifetime_points + awarded_points,
               tier = case
                 when lifetime_points + awarded_points >= 10000 then 'platinum'
                 when lifetime_points + awarded_points >= 5000 then 'gold'
                 when lifetime_points + awarded_points >= 1000 then 'silver'
                 else 'starter' end,
               updated_at = now()
         where user_id = new.customer_id;
      end if;
    end if;

    select referred_by into referrer
      from public.passenger_reward_accounts where user_id = new.customer_id;
    if referrer is not null then
      insert into public.passenger_referrals(referrer_id, referred_user_id, referral_code, status, qualified_booking_id, qualified_at)
      select referrer, new.customer_id, a.referral_code, 'qualified', new.id, now()
        from public.passenger_reward_accounts a where a.user_id = referrer
      on conflict (referred_user_id) do update
        set status = 'qualified', qualified_booking_id = excluded.qualified_booking_id,
            qualified_at = excluded.qualified_at
        where public.passenger_referrals.status = 'pending';

      insert into public.passenger_reward_ledger(user_id, booking_id, event_type, points_delta, description, idempotency_key)
      values (referrer, new.id, 'referral_bonus', 250,
              'Referral bonus for a referred passenger completing a first ride',
              'referral:' || new.customer_id::text)
      on conflict (idempotency_key) do nothing;
      if found then
        update public.passenger_reward_accounts
           set points_balance = points_balance + 250,
               lifetime_points = lifetime_points + 250,
               tier = case
                 when lifetime_points + 250 >= 10000 then 'platinum'
                 when lifetime_points + 250 >= 5000 then 'gold'
                 when lifetime_points + 250 >= 1000 then 'silver'
                 else 'starter' end,
               updated_at = now()
         where user_id = referrer;
      end if;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists timovo_award_completed_ride_points on public.bookings;
create trigger timovo_award_completed_ride_points
  after update of status on public.bookings
  for each row execute function public.timovo_award_completed_ride_points();

revoke all on function public.timovo_get_my_rewards() from public, anon;\ngrant execute on function public.timovo_get_my_rewards() to authenticated;\nrevoke all on function public.timovo_create_passenger_reward_account() from public, anon, authenticated;
revoke all on function public.timovo_award_completed_ride_points() from public, anon, authenticated;
revoke all on function public.timovo_set_passenger_referral(text) from public, anon;
grant execute on function public.timovo_set_passenger_referral(text) to authenticated;

commit;
