create or replace function public.customer_get_assigned_driver_details(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_result jsonb;
begin
 if v_user is null then raise exception 'Sign in to view driver details.'; end if;
 select * into v_booking from public.bookings
 where id=p_booking_id and customer_id=v_user
 for share;
 if not found then raise exception 'Booking not found for this account.'; end if;
 if v_booking.driver_id is null or v_booking.status not in ('accepted','arrived','in_progress') then
  raise exception 'Driver details are available only for an assigned active trip.';
 end if;
 select jsonb_build_object(
  'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
  'driver_phone',p.phone,
  'vehicle_make',v.make,
  'vehicle_model',v.model,
  'vehicle_type',v.vehicle_type,
  'plate_number',v.plate_number,
  'verified',d.verification_status='approved'
 ) into v_result
 from public.drivers d
 left join public.profiles p on p.id=d.id
 left join lateral (
  select vehicle_type,make,model,plate_number
  from public.vehicles
  where driver_id=d.id
  order by created_at desc
  limit 1
 ) v on true
 where d.id=v_booking.driver_id and d.verification_status='approved';
 if v_result is null then raise exception 'Assigned driver verification could not be confirmed.'; end if;
 return v_result;
end;
$function$;
revoke all on function public.customer_get_assigned_driver_details(uuid) from public,anon;
grant execute on function public.customer_get_assigned_driver_details(uuid) to authenticated;

