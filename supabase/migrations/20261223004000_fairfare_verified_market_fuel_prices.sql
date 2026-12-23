-- FairFare market fuel inputs are manually verified by TIMOVO admins.
-- No placeholder or guessed fuel prices are seeded.
create table if not exists public.fairfare_fuel_prices (
  id uuid primary key default gen_random_uuid(),
  country text not null default 'Nigeria' check (country = 'Nigeria'),
  state text not null check (length(btrim(state)) between 2 and 80),
  city text not null check (length(btrim(city)) between 2 and 100),
  fuel_type text not null default 'petrol' check (fuel_type in ('petrol','diesel')),
  price_per_litre numeric(12,2) not null check (price_per_litre > 0 and price_per_litre <= 100000),
  currency text not null default 'NGN' check (currency = 'NGN'),
  source_name text not null check (length(btrim(source_name)) between 2 and 160),
  source_url text check (source_url is null or source_url ~ '^https://'),
  observed_at timestamptz not null,
  verified_at timestamptz not null default now(),
  verified_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (country, state, city, fuel_type),
  check (observed_at <= verified_at + interval '5 minutes')
);

create index if not exists idx_fairfare_fuel_prices_market_freshness
  on public.fairfare_fuel_prices (state, city, fuel_type, observed_at desc);

alter table public.fairfare_fuel_prices enable row level security;

drop policy if exists "Authenticated users can read FairFare fuel prices" on public.fairfare_fuel_prices;
create policy "Authenticated users can read FairFare fuel prices"
  on public.fairfare_fuel_prices for select to authenticated
  using (true);

drop policy if exists "TIMOVO admins can insert FairFare fuel prices" on public.fairfare_fuel_prices;
create policy "TIMOVO admins can insert FairFare fuel prices"
  on public.fairfare_fuel_prices for insert to authenticated
  with check (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())) and verified_by = (select auth.uid()));

drop policy if exists "TIMOVO admins can update FairFare fuel prices" on public.fairfare_fuel_prices;
create policy "TIMOVO admins can update FairFare fuel prices"
  on public.fairfare_fuel_prices for update to authenticated
  using (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())))
  with check (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())) and verified_by = (select auth.uid()));

drop policy if exists "TIMOVO admins can delete FairFare fuel prices" on public.fairfare_fuel_prices;
create policy "TIMOVO admins can delete FairFare fuel prices"
  on public.fairfare_fuel_prices for delete to authenticated
  using (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())));

grant select on public.fairfare_fuel_prices to authenticated;
grant insert, update, delete on public.fairfare_fuel_prices to authenticated;
revoke all on public.fairfare_fuel_prices from anon;
