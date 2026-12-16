create or replace function public.timovo_protect_accepted_booking_assignment()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  if old.status = 'pending'
     and old.driver_id is null
     and new.status = 'accepted'
     and new.driver_id is not null
     and new.vehicle_id is not null
     and new.agreed_fare is not null
     and new.agreed_fare > 0
     and current_setting('timovo.accept_offer', true) = 'on' then
    return new;
  end if;

  if old.driver_id is not null
     and (
       new.driver_id is distinct from old.driver_id
       or new.vehicle_id is distinct from old.vehicle_id
       or new.agreed_fare is distinct from old.agreed_fare
     ) then
    raise exception 'The assigned driver, vehicle and accepted fare are locked for this booking';
  end if;

  if old.status in ('accepted','arrived','in_progress','completed')
     and (
       new.driver_id is distinct from old.driver_id
       or new.vehicle_id is distinct from old.vehicle_id
       or new.agreed_fare is distinct from old.agreed_fare
     ) then
    raise exception 'The assigned driver, vehicle and accepted fare are locked for this trip';
  end if;

  return new;
end;
$function$;

drop trigger if exists protect_accepted_booking_assignment_trigger on public.bookings;
create trigger protect_accepted_booking_assignment_trigger
before update of driver_id, vehicle_id, agreed_fare on public.bookings
for each row execute function public.timovo_protect_accepted_booking_assignment();

revoke all on function public.timovo_protect_accepted_booking_assignment() from public, anon, authenticated, service_role;