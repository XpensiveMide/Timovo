create or replace function public.notify_dispatch_offer_events()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_customer_id uuid;
  v_booking_status text;
  v_actor uuid := auth.uid();
begin
  select b.customer_id, b.status
    into v_customer_id, v_booking_status
  from public.bookings b
  where b.id = new.booking_id;

  if v_customer_id is null then return new; end if;

  if tg_op = 'INSERT' then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (v_customer_id,new.booking_id,'driver_fare_offer',
      'A driver sent you a fare offer',
      'A driver has offered ₦' || pg_catalog.to_char(new.offered_fare,'FM999,999,990.00') ||
      '. Open your booking to review the fare and vehicle.');
    return new;
  end if;

  if new.status = 'accepted' and old.status is distinct from 'accepted'
     and v_actor = v_customer_id then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (new.driver_id,new.booking_id,'driver_offer_accepted',
      'Your fare offer was accepted',
      'The passenger accepted your quoted fare. Open TIMOVO to view the confirmed trip.');
  elsif new.status = 'rejected' and old.status = 'pending'
     and v_actor = v_customer_id
     and v_booking_status is distinct from 'cancelled' then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (new.driver_id,new.booking_id,'driver_offer_declined',
      'Your fare offer was not selected',
      'The passenger declined your quote or selected another driver. You can review your driver workspace for new requests.');
  end if;

  return new;
end;
$function$;