create or replace function public.clear_driver_presence_when_unavailable()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_notified integer := 0;
begin
  if new.is_available is distinct from true
     or new.verification_status is distinct from 'approved' then
    delete from public.driver_presence
    where driver_id = new.id;

    with withdrawn as (
      update public.driver_offers o
      set status = 'rejected',
          negotiation_status = case
            when o.negotiation_status in ('countered','driver_countered')
              then 'rejected'
            else o.negotiation_status
          end,
          counter_response_at = pg_catalog.now()
      where o.driver_id = new.id
        and o.status = 'pending'
        and exists (
          select 1 from public.bookings b
          where b.id = o.booking_id
            and b.status = 'pending'
            and b.driver_id is null
        )
      returning o.booking_id
    ),
    affected as (
      select distinct booking_id from withdrawn
    ),
    passenger_notices as (
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      select distinct b.customer_id, b.id, 'driver_unavailable',
        'Driver offer withdrawn',
        'A driver who sent an offer is no longer available. You can continue reviewing other driver offers.'
      from affected a
      join public.bookings b on b.id = a.booking_id
      where b.customer_id is not null
        and not exists (
          select 1 from public.notifications n
          where n.user_id = b.customer_id
            and n.booking_id = b.id
            and n.notification_type = 'driver_unavailable'
        )
      on conflict do nothing
      returning 1
    ),
    driver_notices as (
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      select new.id, a.booking_id, 'driver_offer_closed',
        'Your fare offer was closed',
        case
          when exists (
            select 1 from public.bookings active_trip
            where active_trip.driver_id = new.id
              and active_trip.status in ('accepted','arrived','in_progress')
          )
          then 'This offer was withdrawn because you have an assigned trip and are unavailable for new requests. Your active trip is not affected.'
          else 'This offer was withdrawn because you are offline or no longer eligible for new requests. You can go online again when ready.'
        end
      from affected a
      where not exists (
        select 1 from public.notifications n
        where n.user_id = new.id
          and n.booking_id = a.booking_id
          and n.notification_type = 'driver_offer_closed'
      )
      on conflict do nothing
      returning 1
    )
    select count(*)::integer into v_notified from driver_notices;
  end if;

  return new;
end;
$function$;