create or replace function public.fairfare_set_fuel_price_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := pg_catalog.now();
  return new;
end;
$$;

revoke all on function public.fairfare_set_fuel_price_updated_at() from public, anon, authenticated;

drop trigger if exists trg_fairfare_fuel_prices_updated_at on public.fairfare_fuel_prices;
create trigger trg_fairfare_fuel_prices_updated_at
before update on public.fairfare_fuel_prices
for each row execute function public.fairfare_set_fuel_price_updated_at();
