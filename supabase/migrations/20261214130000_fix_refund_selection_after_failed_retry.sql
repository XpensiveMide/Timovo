create or replace function public.customer_request_trip_refund(p_booking_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_user uuid := auth.uid();
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_request_id uuid;
 v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
 if v_user is null
   or exists(select 1 from public.admin_users a where a.user_id=v_user)
   or exists(select 1 from public.drivers d where d.id=v_user)
   or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer') then
  raise exception 'Passenger account required' using errcode='42501';
 end if;
 if pg_catalog.char_length(v_reason)<5 or pg_catalog.char_length(v_reason)>500 then
  raise exception 'Provide a reason between 5 and 500 characters';
 end if;

 select * into v_booking
 from public.bookings
 where id=p_booking_id and customer_id=v_user
 for update;
 if not found or v_booking.status<>'cancelled' then
  raise exception 'Only your cancelled bookings can be submitted for refund review';
 end if;

 -- Select the newest successful payment that still has a refundable balance.
 -- A later failed checkout must not hide an earlier captured payment.
 select * into v_payment
 from public.trip_payment_attempts
 where booking_id=p_booking_id
   and payer_id=v_user
   and provider='paystack'
   and status in ('succeeded','partially_refunded')
   and amount > amount_refunded
 order by created_at desc
 limit 1
 for update;

 if not found then
  raise exception 'No successful refundable online payment was found';
 end if;

 insert into public.trip_refund_requests
   (payment_attempt_id,booking_id,passenger_id,amount,currency,passenger_reason)
 values
   (v_payment.id,p_booking_id,v_user,v_payment.amount-v_payment.amount_refunded,'NGN',v_reason)
 returning id into v_request_id;

 return pg_catalog.jsonb_build_object(
   'request_id',v_request_id,
   'status','requested',
   'amount',v_payment.amount-v_payment.amount_refunded,
   'currency','NGN'
 );
exception when unique_violation then
 raise exception 'A refund request is already open for this payment';
end
$function$;