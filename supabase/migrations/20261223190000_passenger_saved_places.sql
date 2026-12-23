-- Passenger saved places: private favourites for faster repeat bookings.
-- Additive migration. No existing booking, profile or customer records are changed.
begin;

create table if not exists public.passenger_saved_places (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 40),
  address text not null check (char_length(btrim(address)) between 2 and 180),
  city text not null check (char_length(btrim(city)) between 1 and 100),
  state text not null check (char_length(btrim(state)) between 1 and 100),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists passenger_saved_places_owner_created_idx
  on public.passenger_saved_places(user_id, created_at desc);

alter table public.passenger_saved_places enable row level security;

drop policy if exists passenger_saved_places_select_own on public.passenger_saved_places;
create policy passenger_saved_places_select_own on public.passenger_saved_places
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists passenger_saved_places_insert_own on public.passenger_saved_places;
create policy passenger_saved_places_insert_own on public.passenger_saved_places
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists passenger_saved_places_update_own on public.passenger_saved_places;
create policy passenger_saved_places_update_own on public.passenger_saved_places
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists passenger_saved_places_delete_own on public.passenger_saved_places;
create policy passenger_saved_places_delete_own on public.passenger_saved_places
  for delete to authenticated using (user_id = (select auth.uid()));

grant select, insert, update, delete on public.passenger_saved_places to authenticated;
revoke all on public.passenger_saved_places from anon;

create or replace function public.timovo_limit_saved_places()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  place_count integer;
begin
  if new.user_id is distinct from auth.uid() then
    raise exception 'You can only manage your own saved places';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = new.user_id and p.role = 'customer'
  ) then
    raise exception 'Saved places are available to passenger accounts only';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));

  select count(*) into place_count
  from public.passenger_saved_places
  where user_id = new.user_id
    and (tg_op <> 'UPDATE' or id <> new.id);

  if place_count >= 10 then
    raise exception 'You can save up to 10 places';
  end if;

  new.label := btrim(new.label);
  new.address := btrim(new.address);
  new.city := btrim(new.city);
  new.state := btrim(new.state);
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists passenger_saved_places_limit on public.passenger_saved_places;
create trigger passenger_saved_places_limit
before insert or update on public.passenger_saved_places
for each row execute function public.timovo_limit_saved_places();

revoke all on function public.timovo_limit_saved_places() from public, anon, authenticated;

commit;
