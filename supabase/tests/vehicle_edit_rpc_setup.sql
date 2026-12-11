-- Minimal PostgreSQL fixture for migration 015. This is not a full Supabase schema.
do $$ begin
  create role anon nologin;
exception when duplicate_object then null;
end $$;
do $$ begin
  create role authenticated nologin;
exception when duplicate_object then null;
end $$;

create schema if not exists auth;
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to authenticated;
grant execute on function auth.uid() to authenticated;

create table public.drivers (
  id uuid primary key,
  is_available boolean not null default false
);
create table public.vehicles (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  color text,
  make text,
  model text,
  plate_number text,
  verification_status text not null default 'approved'
);
create table public.bookings (
  id uuid primary key,
  vehicle_id uuid references public.vehicles(id),
  status text not null
);

-- Simulate the existing branch vehicle-review trigger behavior from migration 013.
create or replace function public.fixture_guard_vehicle_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if new.color is distinct from old.color
    or new.make is distinct from old.make
    or new.model is distinct from old.model
    or new.plate_number is distinct from old.plate_number then
    new.verification_status := 'pending';
    update public.drivers set is_available = false where id = old.driver_id;
  end if;
  return new;
end
$$;
create trigger fixture_guard_vehicle_review_fields
before update on public.vehicles
for each row execute function public.fixture_guard_vehicle_review_fields();

grant select, insert, update, delete on public.drivers, public.vehicles, public.bookings to authenticated;

insert into public.drivers(id,is_available) values
 ('11111111-1111-4111-8111-111111111111',true),
 ('22222222-2222-4222-8222-222222222222',true);
insert into public.vehicles(id,driver_id,color,make,model,plate_number,verification_status) values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','White','Toyota','Corolla','ABC-123','approved'),
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','22222222-2222-4222-8222-222222222222','Blue','Honda','Civic','XYZ-987','approved');
