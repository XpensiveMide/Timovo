insert into private.parcel_delivery_state(booking_id,customer_id,driver_id,delivery_pin,delivery_status)
select b.id,b.customer_id,b.driver_id,lpad((floor(random()*1000000))::int::text,6,'0'),
 case when b.driver_id is null then 'awaiting_rider' else 'rider_assigned' end
from public.bookings b
join public.booking_parcel_specs p on p.booking_id=b.id
where b.service_type='express' and b.vehicle_type='Motorcycle'
on conflict(booking_id) do nothing;
revoke all on function private.initialize_parcel_delivery_state() from public,anon,authenticated;
revoke all on function private.sync_parcel_delivery_assignment() from public,anon,authenticated;
