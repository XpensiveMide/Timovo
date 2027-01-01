-- A registered approved vehicle must not override the driver's declared access
-- arrangement. In particular, "no_vehicle" is an application-intake state only:
-- it must never coexist with online dispatch presence.
begin;

create or replace function private.timovo_guard_dispatch_vehicle_arrangement()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.is_available is true
     and (new.vehicle_arrangement is null
       or new.vehicle_arrangement not in ('own_vehicle','partner_vehicle','rented_leased')) then
    raise exception
      'A valid vehicle arrangement is required before a driver can go online.';
  end if;

  return new;
end;
$function$;

revoke all on function private.timovo_guard_dispatch_vehicle_arrangement()
  from public, anon, authenticated;

drop trigger if exists timovo_guard_dispatch_vehicle_arrangement
  on public.drivers;
create trigger timovo_guard_dispatch_vehicle_arrangement
before insert or update of is_available, vehicle_arrangement
on public.drivers
for each row
execute function private.timovo_guard_dispatch_vehicle_arrangement();

-- Repair any legacy inconsistent online state without interrupting an assigned trip.
update public.drivers d
set is_available = false
where d.is_available is true
  and d.verification_status = 'approved'
  and (d.vehicle_arrangement is null
    or d.vehicle_arrangement not in ('own_vehicle','partner_vehicle','rented_leased'))
  and not exists (
    select 1 from public.bookings b
    where b.driver_id = d.id
      and b.status in ('accepted','arrived','in_progress')
  );

commit;
