create or replace function public.notify_dispatch_offer_events()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_customer_id uuid;
  v_booking_id uuid;
  v_actor uuid := auth.uid();
begin
  v_booking_id := new.booking_id;
  select b.customer_id into v_customer_id
  from public.bookings b where b.id = v_booking_id;

  if v_customer_id is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values (
      v_customer_id,new.booking_id,'driver_fare_offer',
      'A driver sent you a fare offer',
      'A driver has offered ₦' || pg_catalog.to_char(new.offered_fare,'FM999,999,990.00') ||
      '. Open your booking to review the fare and vehicle.'
    );
    return new;
  end if;

  if new.negotiation_status is distinct from old.negotiation_status then
    if new.negotiation_status = 'countered' and old.negotiation_status = 'none' then
      insert into public.notifications(user_id,booking_id,notification_type,title,body)
      values (
        new.driver_id,new.booking_id,'passenger_counteroffer',
        'A passenger countered your fare',
        'The passenger proposed ₦' || pg_catalog.to_char(new.passenger_counter_fare,'FM999,999,990.00') ||
        '. Open the booking to accept or decline.'
      );
    elsif new.negotiation_status = 'driver_countered' then
      insert into public.notifications(user_id,booking_id,notification_type,title,body)
      values (
        v_customer_id,new.booking_id,'driver_counteroffer',
        'The driver sent a revised fare',
        'The driver proposed ₦' || pg_catalog.to_char(new.driver_counter_fare,'FM999,999,990.00') ||
        '. Review the revised fare in your booking.'
      );
    elsif new.negotiation_status = 'rejected' and old.negotiation_status = 'countered' then
      insert into public.notifications(user_id,booking_id,notification_type,title,body)
      values (
        v_customer_id,new.booking_id,'driver_declined_counteroffer',
        'The driver declined your counteroffer',
        'The driver could not accept your proposed fare. You can continue reviewing other offers.'
      );
    end if;
  end if;

  if new.status = 'accepted' and old.status is distinct from 'accepted' then
    if v_actor = v_customer_id then
      insert into public.notifications(user_id,booking_id,notification_type,title,body)
      values (
        new.driver_id,new.booking_id,'driver_offer_accepted',
        'Your fare offer was accepted',
        'The passenger accepted your offer. Open TIMOVO to view the confirmed trip.'
      );
    elsif v_actor = new.driver_id then
      insert into public.notifications(user_id,booking_id,notification_type,title,body)
      values (
        v_customer_id,new.booking_id,'passenger_counteroffer_accepted',
        'The driver accepted your counteroffer',
        'Your fare has been agreed. Open TIMOVO to view the confirmed trip.'
      );
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_dispatch_offer_events on public.driver_offers;
create trigger trg_notify_dispatch_offer_events
after insert or update of negotiation_status, status
on public.driver_offers
for each row execute function public.notify_dispatch_offer_events();

revoke all on function public.notify_dispatch_offer_events() from public, anon, authenticated;
