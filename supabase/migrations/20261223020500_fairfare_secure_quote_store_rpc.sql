create or replace function public.fairfare_store_quote(p_quote jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare v_id uuid;
begin
  if auth.role() <> 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;
  if jsonb_typeof(p_quote) <> 'object'
     or nullif(p_quote->>'booking_id','') is null
     or nullif(p_quote->>'driver_id','') is null
     or nullif(p_quote->>'vehicle_id','') is null
     or nullif(p_quote->>'fuel_price_id','') is null then
    raise exception 'Incomplete FairFare quote payload';
  end if;
  insert into private.fairfare_quotes (
    booking_id,driver_id,vehicle_id,service_type,currency,minimum_passenger_fare,
    estimated_operating_cost,required_driver_net,platform_fee_at_minimum,driver_net_at_minimum,
    commission_rate,route_distance_km,route_duration_minutes,route_provider,route_attribution,
    fuel_price_id,fuel_price_per_litre,cost_profile_snapshot,calculation_snapshot,expires_at
  ) values (
    (p_quote->>'booking_id')::uuid,(p_quote->>'driver_id')::uuid,(p_quote->>'vehicle_id')::uuid,
    p_quote->>'service_type',coalesce(p_quote->>'currency','NGN'),
    (p_quote->>'minimum_passenger_fare')::numeric,(p_quote->>'estimated_operating_cost')::numeric,
    (p_quote->>'required_driver_net')::numeric,(p_quote->>'platform_fee_at_minimum')::numeric,
    (p_quote->>'driver_net_at_minimum')::numeric,(p_quote->>'commission_rate')::numeric,
    (p_quote->>'route_distance_km')::numeric,(p_quote->>'route_duration_minutes')::numeric,
    p_quote->>'route_provider',p_quote->>'route_attribution',(p_quote->>'fuel_price_id')::uuid,
    (p_quote->>'fuel_price_per_litre')::numeric,p_quote->'cost_profile_snapshot',
    p_quote->'calculation_snapshot',(p_quote->>'expires_at')::timestamptz
  ) returning id into v_id;
  return v_id;
end;
$function$;
revoke all on function public.fairfare_store_quote(jsonb) from public,anon,authenticated;
grant execute on function public.fairfare_store_quote(jsonb) to service_role;
