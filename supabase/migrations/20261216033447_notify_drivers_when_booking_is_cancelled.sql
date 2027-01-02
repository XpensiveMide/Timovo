create or replace function public.notify_drivers_when_booking_becomes_unavailable()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_reason text;
begin
  if new.status is not distinct from old.status or new.status <> 'cancelled' then
    return new;
  end if;

  v_reason := coalesce(nullif(pg_catalog.btrim(new.cancellation_reason), ''), 'The passenger cancelled this request.');

  begin
    insert into public.notifications(user_id, booking_id, notification_type, title, body)
    select distinct recipients.user_id, new.id, 'driver_booking_cancelled',
      'Passenger cancelled this booking',
      'This booking is no longer available. ' || v_reason
    from (
      select n.user_id
      from public.notifications n
      where n.booking_id = new.id
        and n.notification_type in ('driver_new_booking_request','driver_scheduled_booking_request','passenger_counteroffer')
      union
      select o.driver_id as user_id
      from public.driver_offers o
      where o.booking_id = new.id
    ) recipients
    where recipients.user_id is not null
      and recipients.user_id is distinct from new.driver_id
      and not exists (
        select 1 from public.notifications already_sent
        where already_sent.user_id = recipients.user_id
          and already_sent.booking_id = new.id
          and already_sent.notification_type = 'driver_booking_cancelled'
      );
  exception when others then
    raise warning 'TIMOVO driver cancellation notifications could not be saved for booking %', new.id;
  end;

  return new;
end;
$function$;

revoke all on function public.notify_drivers_when_booking_becomes_unavailable() from public, anon, authenticated;

drop trigger if exists trg_notify_drivers_when_booking_becomes_unavailable on public.bookings;
create trigger trg_notify_drivers_when_booking_becomes_unavailable
after update of status on public.bookings
for each row
when (old.status is distinct from new.status and new.status = 'cancelled')
execute function public.notify_drivers_when_booking_becomes_unavailable();