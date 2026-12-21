-- TIMOVO rewards and referral foundation.
-- This migration is intentionally additive: it does not modify existing accounts,
-- bookings, payment records, driver records, or verification decisions.

create table if not exists public.timovo_referral_codes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  code text not null unique,
  created_at timestamptz not null default now(),
  constraint timovo_referral_codes_code_format check (code ~ '^[A-Z0-9]{8,12}$')
);

create table if not exists public.timovo_referral_attributions (
  id uuid primary key default gen_random_uuid(),
  referred_user_id uuid not null unique references auth.users(id) on delete cascade,
  referrer_user_id uuid not null references auth.users(id) on delete restrict,
  referral_code text not null references public.timovo_referral_codes(code) on update cascade on delete restrict,
  status text not null default 'registered'
    check (status in ('registered','qualified','rewarded','reversed')),
  qualified_booking_id uuid references public.bookings(id) on delete set null,
  created_at timestamptz not null default now(),
  qualified_at timestamptz,
  rewarded_at timestamptz,
  constraint timovo_referral_not_self check (referred_user_id <> referrer_user_id)
);

create table if not exists public.timovo_rewards_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  points_delta integer not null check (points_delta <> 0),
  event_type text not null check (event_type in (
    'welcome','completed_trip','referral','service_recovery','adjustment','reversal'
  )),
  reference_booking_id uuid references public.bookings(id) on delete set null,
  idempotency_key text not null unique,
  description text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists timovo_referral_attributions_referrer_created_idx
  on public.timovo_referral_attributions(referrer_user_id, created_at desc);
create index if not exists timovo_rewards_ledger_user_created_idx
  on public.timovo_rewards_ledger(user_id, created_at desc);

alter table public.timovo_referral_codes enable row level security;
alter table public.timovo_referral_attributions enable row level security;
alter table public.timovo_rewards_ledger enable row level security;

drop policy if exists "Users can read their own referral code" on public.timovo_referral_codes;
create policy "Users can read their own referral code"
  on public.timovo_referral_codes for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users can read referrals they sent or received" on public.timovo_referral_attributions;
create policy "Users can read referrals they sent or received"
  on public.timovo_referral_attributions for select to authenticated
  using (referrer_user_id = (select auth.uid()) or referred_user_id = (select auth.uid()));

drop policy if exists "Users can read their own rewards ledger" on public.timovo_rewards_ledger;
create policy "Users can read their own rewards ledger"
  on public.timovo_rewards_ledger for select to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.timovo_referral_codes from anon, authenticated;
revoke all on public.timovo_referral_attributions from anon, authenticated;
revoke all on public.timovo_rewards_ledger from anon, authenticated;
grant select on public.timovo_referral_codes to authenticated;
grant select on public.timovo_referral_attributions to authenticated;
grant select on public.timovo_rewards_ledger to authenticated;

create or replace function public.timovo_get_my_rewards_overview()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_code text;
  v_points bigint;
  v_referrals bigint;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select c.code into v_code
  from public.timovo_referral_codes c
  where c.user_id = v_user_id;

  if v_code is null then
    v_code := upper(substr(encode(gen_random_bytes(8), 'hex'), 1, 10));
    insert into public.timovo_referral_codes(user_id, code)
    values (v_user_id, v_code)
    on conflict (user_id) do update set user_id = excluded.user_id
    returning code into v_code;
  end if;

  select coalesce(sum(l.points_delta), 0)
    into v_points
  from public.timovo_rewards_ledger l
  where l.user_id = v_user_id;

  select count(*) into v_referrals
  from public.timovo_referral_attributions a
  where a.referrer_user_id = v_user_id
    and a.status in ('qualified','rewarded');

  return jsonb_build_object(
    'referral_code', v_code,
    'points_balance', v_points,
    'qualified_referrals', v_referrals
  );
end;
$$;

revoke all on function public.timovo_get_my_rewards_overview() from public, anon;
grant execute on function public.timovo_get_my_rewards_overview() to authenticated;

comment on table public.timovo_referral_codes is
  'One private referral code per account; codes are exposed only to their owner.';
comment on table public.timovo_referral_attributions is
  'Server-managed referral attribution; qualification and rewards require verified business events.';
comment on table public.timovo_rewards_ledger is
  'Append-only reward point history; direct client writes are revoked.';
