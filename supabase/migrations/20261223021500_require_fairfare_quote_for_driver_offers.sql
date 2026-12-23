create or replace function public.driver_submit_fare_offer(
  p_booking_id uuid,
  p_offered_fare numeric,
  p_minimum_fare numeric,
  p_vehicle_id uuid
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
begin
  raise exception 'A server-issued FairFare quote is required. Refresh the booking and request a protected estimate.'
    using errcode = '42501';
end;
$function$;
revoke all on function public.driver_submit_fare_offer(uuid,numeric,numeric,uuid) from public,anon,authenticated;
