-- TIMOVO intercity journey foundation
-- Keeps the existing pickup-area dispatch model while recording a separately validated destination area.

alter table public.bookings
  add column if not exists journey_type text not null default 'local',
  add column if not exists destination_city text,
  add column if not exists destination_state text;

alter table public.bookings
  drop constraint if exists bookings_journey_type_check;

alter table public.bookings
  add constraint bookings_journey_type_check
  check (journey_type in ('local','intercity'));

create or replace function public.validate_booking_journey_scope()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.journey_type not in ('local','intercity') then
    raise exception 'Choose a valid journey type.';
  end if;

  if new.journey_type = 'intercity' then
    if nullif(pg_catalog.btrim(coalesce(new.destination_city,'')),'') is null
       or nullif(pg_catalog.btrim(coalesce(new.destination_state,'')),'') is null then
      raise exception 'Choose the destination state and town for an intercity journey.';
    end if;

    if pg_catalog.lower(pg_catalog.btrim(new.destination_city)) = pg_catalog.lower(pg_catalog.btrim(new.city))
       and pg_catalog.lower(pg_catalog.btrim(new.destination_state)) = pg_catalog.lower(pg_catalog.btrim(new.state)) then
      raise exception 'For an intercity journey, choose a destination town different from the pickup town.';
    end if;

    if not exists (
      select 1 from public.service_cities s
      where s.country = 'Nigeria'
        and pg_catalog.lower(s.city) = pg_catalog.lower(pg_catalog.btrim(new.destination_city))
        and pg_catalog.lower(s.state) = pg_catalog.lower(pg_catalog.btrim(new.destination_state))
    ) then
      raise exception 'Choose a destination town listed in the TIMOVO location directory.';
    end if;

    new.destination_city := pg_catalog.btrim(new.destination_city);
    new.destination_state := pg_catalog.btrim(new.destination_state);
  else
    new.destination_city := null;
    new.destination_state := null;
  end if;

  return new;
end;
$function$;

drop trigger if exists validate_booking_journey_scope_trigger on public.bookings;
create trigger validate_booking_journey_scope_trigger
before insert on public.bookings
for each row execute function public.validate_booking_journey_scope();

create index if not exists bookings_intercity_pending_idx
  on public.bookings (journey_type, state, city, scheduled_at)
  where journey_type = 'intercity' and status = 'pending';

comment on column public.bookings.journey_type is
  'Local or intercity journey. Dispatch eligibility remains anchored to the pickup town.';
comment on column public.bookings.destination_city is
  'Validated destination town for intercity journeys; destination availability is not implied.';
comment on column public.bookings.destination_state is
  'Validated destination state for intercity journeys; destination availability is not implied.';
