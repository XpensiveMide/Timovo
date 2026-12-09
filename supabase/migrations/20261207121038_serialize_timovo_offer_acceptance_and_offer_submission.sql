create or replace function public.validate_driver_offer()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_driver public.drivers%rowtype;
begin
 if v_user is null or new.driver_id is distinct from v_user then
  raise exception 'You can only submit offers as yourself';
 end if;
 if new.offered_fare is null or new.offered_fare < 100 then
  raise exception 'Offer fare must be at least 100';
 end if;

 -- Lock in the same order used by offer acceptance and cancellation:
 -- booking first, then driver.
 select * into v_booking
 from public.bookings
 where id=new.booking_id
 for update;
 if not found then raise exception 'Booking not found'; end if;

 select * into v_driver
 from public.drivers
 where id=v_user
 for update;
 if not found
   or v_driver.verification_status<>'approved'
   or v_driver.is_available is distinct from true
   or v_driver.operating_state is distinct from v_booking.state
   or v_driver.operating_city is distinct from v_booking.city
 then
  raise exception 'You are not eligible to offer on this booking or are outside its active operating area';
 end if;

 if v_booking.status<>'pending' or v_booking.customer_id=v_user then
  raise exception 'This booking is no longer available for offers';
 end if;

 if not exists (
  select 1 from public.service_cities s
  where lower(s.state)=lower(v_booking.state)
   and lower(s.city)=lower(v_booking.city)
   and s.country='Nigeria'
   and s.is_active=true
 ) then
  raise exception 'This booking location is not currently active';
 end if;

 new.status:='pending';
 return new;
end;
$function$;

create or replace function public.customer_accept_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_customer_id uuid:=auth.uid();
 v_booking_id uuid;
 v_driver_id uuid;
 v_offer public.driver_offers%rowtype;
 v_booking public.bookings%rowtype;
 v_driver public.drivers%rowtype;
begin
 if v_customer_id is null then
  raise exception 'You must be signed in to accept a driver offer';
 end if;

 -- Read identifiers without locking, then use one consistent lock order.
 select o.booking_id,o.driver_id
 into v_booking_id,v_driver_id
 from public.driver_offers o
 where o.id=p_offer_id;
 if not found then raise exception 'This driver offer no longer exists'; end if;

 select * into v_booking
 from public.bookings
 where id=v_booking_id
 for update;
 if not found
  or v_booking.customer_id is distinct from v_customer_id
  or v_booking.status<>'pending'
  or v_booking.driver_id is not null
 then
  raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
 end if;

 select * into v_driver
 from public.drivers
 where id=v_driver_id
 for update;
 if not found
  or v_driver.verification_status<>'approved'
  or v_driver.is_available is distinct from true
  or v_driver.operating_state is distinct from v_booking.state
  or v_driver.operating_city is distinct from v_booking.city
  or not exists (
   select 1 from public.service_cities s
   where lower(s.state)=lower(v_booking.state)
    and lower(s.city)=lower(v_booking.city)
    and s.country='Nigeria'
    and s.is_active=true
  )
 then
  raise exception 'This driver is no longer approved, available, or serving this location';
 end if;

 select * into v_offer
 from public.driver_offers
 where id=p_offer_id
  and booking_id=v_booking_id
  and driver_id=v_driver_id
 for update;
 if not found or v_offer.status<>'pending' then
  raise exception 'This driver offer is no longer available';
 end if;

 perform pg_catalog.set_config('timovo.accept_offer','on',true);
 perform pg_catalog.set_config('timovo.driver_availability','on',true);

 update public.bookings
 set driver_id=v_driver_id,status='accepted'
 where id=v_booking_id;

 update public.driver_offers
 set status=case when id=p_offer_id then 'accepted' else 'rejected' end
 where booking_id=v_booking_id and status='pending';

 update public.driver_offers
 set status='rejected'
 where driver_id=v_driver_id and id<>p_offer_id and status='pending';

 update public.drivers
 set is_available=false
 where id=v_driver_id;

 return jsonb_build_object(
  'booking_id',v_booking_id,
  'customer_id',v_customer_id,
  'driver_id',v_driver_id,
  'status','accepted',
  'offer_id',p_offer_id
 );
end;
$function$;

revoke all on function public.validate_driver_offer() from public,anon,authenticated;
revoke all on function public.customer_accept_driver_offer(uuid) from public,anon;
grant execute on function public.customer_accept_driver_offer(uuid) to authenticated;

