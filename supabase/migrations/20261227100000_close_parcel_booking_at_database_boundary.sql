-- Launch-only circuit breaker: reject new Express bookings at the database boundary.
-- Existing rows and unrelated updates remain available for safe completion/support.
create or replace function private.timovo_guard_parcel_launch_closed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if lower(btrim(coalesce(new.service_type,''))) = 'express' then
    if tg_op = 'INSERT' then
      raise exception 'TIMOVO Express is temporarily unavailable' using errcode = '42501';
    end if;
    if lower(btrim(coalesce(old.service_type,''))) is distinct from 'express' then
      raise exception 'TIMOVO Express is temporarily unavailable' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.timovo_guard_parcel_launch_closed() from public, anon, authenticated;
drop trigger if exists timovo_guard_parcel_launch_closed on public.bookings;
create trigger timovo_guard_parcel_launch_closed
before insert or update of service_type on public.bookings
for each row execute function private.timovo_guard_parcel_launch_closed();
