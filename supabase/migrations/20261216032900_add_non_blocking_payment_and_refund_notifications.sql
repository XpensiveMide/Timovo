
create or replace function public.notify_passenger_of_paystack_payment_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status = 'succeeded'
     and (tg_op = 'INSERT' or old.status is distinct from new.status) then
    begin
      insert into public.notifications(user_id, booking_id, notification_type, title, body)
      values (
        new.payer_id,
        new.booking_id,
        'payment_succeeded',
        'Payment confirmed',
        'Your TIMOVO trip payment has been verified successfully.'
      );
    exception when others then
      raise warning 'TIMOVO payment notification could not be saved for payment attempt %', new.id;
    end;
  end if;
  return new;
end;
$function$;

revoke all on function public.notify_passenger_of_paystack_payment_status() from public, anon, authenticated;

drop trigger if exists notify_passenger_of_paystack_payment_status on public.trip_payment_attempts;
create trigger notify_passenger_of_paystack_payment_status
after insert or update of status on public.trip_payment_attempts
for each row execute function public.notify_passenger_of_paystack_payment_status();


create or replace function public.notify_passenger_of_trip_refund_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_title text;
  v_body text;
  v_type text;
begin
  if tg_op = 'UPDATE' and old.status is not distinct from new.status then
    return new;
  end if;

  v_type := case new.status
    when 'requested' then 'refund_requested'
    when 'approved' then 'refund_approved'
    when 'processing' then 'refund_processing'
    when 'pending' then 'refund_pending'
    when 'needs_attention' then 'refund_needs_attention'
    when 'failed' then 'refund_failed'
    when 'processed' then 'refund_processed'
    else null
  end;

  if v_type is null then
    return new;
  end if;

  v_title := case new.status
    when 'requested' then 'Refund request received'
    when 'approved' then 'Refund approved'
    when 'processing' then 'Refund being processed'
    when 'pending' then 'Refund pending'
    when 'needs_attention' then 'Refund needs attention'
    when 'failed' then 'Refund could not be completed'
    when 'processed' then 'Refund processed'
    else 'Refund update'
  end;

  v_body := case new.status
    when 'requested' then 'Your refund request has been received and is awaiting review.'
    when 'approved' then 'Your refund request has been approved and is awaiting submission.'
    when 'processing' then 'Your approved refund is being submitted for processing.'
    when 'pending' then 'Your refund is pending with the payment provider. Bank processing time may vary.'
    when 'needs_attention' then 'Your refund needs additional attention. Please contact TIMOVO support for an update.'
    when 'failed' then 'Your refund could not be completed. Please contact TIMOVO support before submitting another request.'
    when 'processed' then 'The payment provider has marked your refund as processed. Your bank may take additional time to show the funds.'
    else 'There is an update to your refund request.'
  end;

  begin
    insert into public.notifications(user_id, booking_id, notification_type, title, body)
    values (new.passenger_id, new.booking_id, v_type, v_title, v_body);
  exception when others then
    raise warning 'TIMOVO refund notification could not be saved for refund request %', new.id;
  end;

  return new;
end;
$function$;

revoke all on function public.notify_passenger_of_trip_refund_status() from public, anon, authenticated;

drop trigger if exists notify_passenger_of_trip_refund_status on public.trip_refund_requests;
create trigger notify_passenger_of_trip_refund_status
after insert or update of status on public.trip_refund_requests
for each row execute function public.notify_passenger_of_trip_refund_status();
