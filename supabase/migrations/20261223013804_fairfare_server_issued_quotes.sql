create table if not exists private.fairfare_quotes (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  service_type text not null check (service_type in ('car_ride','motorcycle_delivery')),
  currency text not null default 'NGN' check (currency = 'NGN'),
  minimum_passenger_fare numeric(14,2) not null check (minimum_passenger_fare >= 100),
  estimated_operating_cost numeric(14,2) not null check (estimated_operating_cost >= 0),
  required_driver_net numeric(14,2) not null check (required_driver_net > 0),
  platform_fee_at_minimum numeric(14,2) not null check (platform_fee_at_minimum >= 0),
  driver_net_at_minimum numeric(14,2) not null check (driver_net_at_minimum >= required_driver_net),
  commission_rate numeric(6,5) not null check (commission_rate >= 0 and commission_rate <= 0.25),
  route_distance_km numeric(10,3) not null check (route_distance_km > 0),
  route_duration_minutes numeric(10,2) not null check (route_duration_minutes > 0),
  route_provider text not null,
  route_attribution text not null,
  fuel_price_id uuid not null references public.fairfare_fuel_prices(id) on delete restrict,
  fuel_price_per_litre numeric(12,2) not null check (fuel_price_per_litre > 0),
  cost_profile_snapshot jsonb not null,
  calculation_snapshot jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  consumed_at timestamptz,
  consumed_offer_id uuid,
  constraint fairfare_quote_expiry_after_creation check (expires_at > created_at),
  constraint fairfare_quote_consumption_pair check (
    (consumed_at is null and consumed_offer_id is null) or
    (consumed_at is not null and consumed_offer_id is not null)
  )
);

create index if not exists fairfare_quotes_driver_booking_expiry_idx
  on private.fairfare_quotes(driver_id, booking_id, expires_at desc);

alter table private.fairfare_quotes enable row level security;
revoke all on table private.fairfare_quotes from public, anon, authenticated;
grant all on table private.fairfare_quotes to service_role;
