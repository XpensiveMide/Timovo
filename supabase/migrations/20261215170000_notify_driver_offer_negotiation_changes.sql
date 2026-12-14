create or replace function public.notify_driver_offer_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_customer_id uuid;
  v_recipient_id uuid;
begin
  select b.customer_id into v_customer_id
  from public.bookings b
  where b.id = new.booking_id;

  if v_customer_id is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    insert into public.notifications
      (user_id, booking_id, notification_type, title, body)
    values
      (v_customer_id, new.booking_id, 'driver_offer',
       'New driver fare offer',
       'A driver has sent a fare offer. Open your booking to review the fare and vehicle details.');
    return new;
  end if;

  if new.negotiation_status is distinct from old.negotiation_status then
    if new.negotiation_status = 'countered' and new.status = 'pending' then
      v_recipient_id := new.driver_id;
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      values
        (v_recipient_id, new.booking_id, 'passenger_counteroffer',
         'Passenger sent a counteroffer',
         'A passenger has proposed a different fare. Open the booking to respond.');

    elsif new.negotiation_status = 'driver_countered' and new.status = 'pending' then
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      values
        (v_customer_id, new.booking_id, 'driver_counteroffer',
         'Driver revised the fare',
         'The driver has sent a revised fare. Open your booking to accept or decline it.');

    elsif new.negotiation_status = 'rejected' and new.status = 'pending' then
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      values
        (v_customer_id, new.booking_id, 'counteroffer_declined',
         'Driver declined your counteroffer',
         'The driver could not accept your proposed fare. You can continue reviewing other offers.');

    elsif new.negotiation_status = 'driver_counter_declined' and new.status = 'pending' then
      insert into public.notifications
        (user_id, booking_id, notification_type, title, body)
      values
        (new.driver_id, new.booking_id, 'counteroffer_declined',
         'Passenger declined your revised fare',
         'The passenger declined your revised fare. You can continue reviewing other available bookings.');

    elsif new.negotiation_status = 'accepted' and new.status = 'accepted' then
      if auth.uid() = new.driver_id then
        v_recipient_id := v_customer_id;
        insert into public.notifications
          (user_id, booking_id, notification_type, title, body)
        values
          (v_recipient_id, new.booking_id, 'offer_accepted',
           'Fare agreed',
           'The driver accepted your counteroffer. Your booking is now assigned.');
      else
        v_recipient_id := new.driver_id;
        insert into public.notifications
          (user_id, booking_id, notification_type, title, body)
        values
          (v_recipient_id, new.booking_id, 'offer_accepted',
           'Your offer was accepted',
           'The passenger accepted your fare. The booking is now assigned.');
      end if;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_driver_offer_changes on public.driver_offers;
create trigger trg_notify_driver_offer_changes
after insert or update of status, negotiation_status
on public.driver_offers
for each row
execute function public.notify_driver_offer_changes();

revoke all on function public.notify_driver_offer_changes() from public, anon, authenticated;
