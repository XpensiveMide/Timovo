create or replace function public.clear_driver_presence_when_unavailable()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_booking_id uuid;
begin
  if new.is_available is distinct from true
     or new.verification_status is distinct from 'approved' then
    delete from public.driver_presence
    where driver_id = new.id;
  end if;

  -- Withdraw this driver's unaccepted offers when they go offline or lose approval.
  -- Accepted trips are not touched.
  if new.is_available is distinct from true
     or new.verification_status is distinct from 'approved' then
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
    )
    insert into public.notifications
      (user_id, booking_id, notification_type, title, body)
    select distinct b.customer_id, b.id, 'driver_unavailable',
      'Driver offer withdrawn',
      'A driver who sent an offer is no longer available. You can continue reviewing other driver offers.'
    from withdrawn w
    join public.bookings b on b.id = w.booking_id
    where b.customer_id is not null;
  end if;

  return new;
end;
$function$;