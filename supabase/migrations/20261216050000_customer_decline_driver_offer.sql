-- Passenger-only decline for an individual pending driver fare quote.
-- Declining one quote leaves the booking pending and does not affect other offers.

create or replace function public.customer_decline_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_booking public.bookings%rowtype;
  v_offer public.driver_offers%rowtype;
begin
  if v_customer_id is null then
    raise exception 'You must be signed in to decline a driver offer' using errcode = '42501';
  end if;

  if exists (select 1 from public.admin_users a where a.user_id = v_customer_id)
     or exists (select 1 from public.drivers d where d.id = v_customer_id) then
    raise exception 'Only passenger accounts can decline a driver offer' using errcode = '42501';
  end if;

  select o.booking_id, o.driver_id
    into v_booking_id, v_driver_id
  from public.driver_offers o
  where o.id = p_offer_id;

  if not found then
    raise exception 'This driver offer no longer exists';
  end if;

  select * into v_booking
  from public.bookings b
  where b.id = v_booking_id
  for update;

  if not found
     or v_booking.customer_id is distinct from v_customer_id
     or v_booking.status <> 'pending'
     or v_booking.driver_id is not null then
    raise exception 'You cannot decline an offer for this booking, or the booking is no longer available'
      using errcode = '42501';
  end if;

  select * into v_offer
  from public.driver_offers o
  where o.id = p_offer_id
    and o.booking_id = v_booking_id
    and o.driver_id = v_driver_id
  for update;

  if not found or v_offer.status <> 'pending' then
    raise exception 'This driver offer is no longer available';
  end if;

  update public.driver_offers
  set status = 'rejected'
  where id = p_offer_id
    and booking_id = v_booking_id
    and status = 'pending';

  if not found then
    raise exception 'This driver offer has already changed';
  end if;

  return jsonb_build_object(
    'booking_id', v_booking_id,
    'offer_id', p_offer_id,
    'driver_id', v_driver_id,
    'status', 'rejected'
  );
end;
$function$;

revoke all on function public.customer_decline_driver_offer(uuid) from public, anon;
grant execute on function public.customer_decline_driver_offer(uuid) to authenticated;

-- Notify a driver when a passenger declines the quote or selects another driver.
create or replace function public.notify_dispatch_offer_events()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_customer_id uuid;
  v_actor uuid := auth.uid();
begin
  select b.customer_id into v_customer_id
  from public.bookings b where b.id = new.booking_id;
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
     and v_actor = v_customer_id then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (new.driver_id,new.booking_id,'driver_offer_declined',
      'Your fare offer was not selected',
      'The passenger declined your quote or selected another driver. You can review your driver workspace for new requests.');
  end if;

  return new;
end;
$function$;
