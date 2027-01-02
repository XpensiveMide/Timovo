create or replace function public.admin_list_trip_earnings_payout_candidates(p_limit integer default 50)
returns table(booking_id uuid,driver_id uuid,agreed_fare numeric,trip_completed_at timestamptz,pickup text,destination text,city text)
language plpgsql
security definer
set search_path=''
as $function$
begin
 if not private.timovo_session_is_active()
    or auth.uid() is null
    or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
    or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
  raise exception 'Administrator MFA required' using errcode='42501';
 end if;
 return query
 select b.id,b.driver_id,b.agreed_fare,b.trip_completed_at,b.pickup,b.destination,b.city
 from public.bookings b
 where b.status='completed'
   and b.trip_completed_at is not null
   and b.driver_id is not null
   and b.vehicle_id is not null
   and b.currency='NGN'
   and exists(
     select 1 from public.driver_offers o
     join private.fairfare_quotes q on q.consumed_offer_id=o.id
     where o.booking_id=b.id and o.driver_id=b.driver_id
       and o.vehicle_id=b.vehicle_id and o.status='accepted'
       and b.agreed_fare in (o.offered_fare,o.passenger_counter_fare,o.driver_counter_fare)
       and q.booking_id=b.id and q.driver_id=b.driver_id
       and q.vehicle_id=b.vehicle_id and q.consumed_at is not null
       and q.currency='NGN' and q.required_driver_net>0
       and q.commission_rate is not null and q.commission_rate between 0 and 0.25
   )
   and exists(
     select 1 from public.trip_payment_attempts p
     where p.booking_id=b.id and p.payer_id=b.customer_id
       and p.provider='paystack' and p.currency='NGN'
       and p.status='succeeded' and p.amount=b.agreed_fare
       and p.amount_refunded=0 and p.paid_at is not null
       and nullif(btrim(p.provider_reference),'') is not null
   )
   and (
     select count(*) from public.trip_payment_attempts p
     where p.booking_id=b.id and p.payer_id=b.customer_id
       and p.provider='paystack' and p.currency='NGN' and p.status='succeeded'
   )=1
   and exists(
     select 1 from public.driver_payout_recipients r
     where r.driver_id=b.driver_id and r.provider='paystack'
       and r.currency='NGN' and r.status='active'
   )
   and not exists(select 1 from public.driver_payout_transfers t where t.booking_id=b.id and t.purpose='trip_earnings')
   and not exists(select 1 from public.driver_payout_ledger l where l.booking_id=b.id)
 order by b.trip_completed_at asc
 limit greatest(1,least(coalesce(p_limit,50),100));
end;
$function$;
revoke all on function public.admin_list_trip_earnings_payout_candidates(integer) from public,anon;
grant execute on function public.admin_list_trip_earnings_payout_candidates(integer) to authenticated;
