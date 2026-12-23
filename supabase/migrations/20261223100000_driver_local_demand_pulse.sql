create or replace function public.driver_get_local_demand_pulse()
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver uuid:=auth.uid();
  v_city text;
  v_state text;
  v_total integer;
  v_car integer;
  v_parcel integer;
  v_result jsonb;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if v_driver is null
     or not exists(select 1 from public.drivers d where d.id=v_driver) then
    raise exception 'Sign in as a registered driver' using errcode='42501';
  end if;
  if exists(select 1 from public.admin_users a where a.user_id=v_driver) then
    raise exception 'This driver-only view is unavailable to administrator accounts' using errcode='42501';
  end if;

  select nullif(trim(d.operating_city),''),nullif(trim(d.operating_state),'')
    into v_city,v_state
  from public.drivers d where d.id=v_driver;

  if v_city is null or v_state is null then
    return jsonb_build_object('available',false,'reason','Set your operating town to see local demand.');
  end if;

  select count(*)::integer,
         count(*) filter(where b.service_type='ride')::integer,
         count(*) filter(where b.service_type='express' and lower(coalesce(b.vehicle_type,''))='motorcycle')::integer
    into v_total,v_car,v_parcel
  from public.bookings b
  where lower(trim(b.city))=lower(v_city)
    and lower(trim(coalesce(b.state,'')))=lower(v_state)
    and b.created_at>=now()-interval '6 hours'
    and b.status not in ('cancelled','rejected','expired');

  v_result:=jsonb_build_object(
    'available',true,
    'city',v_city,
    'state',v_state,
    'window_hours',6,
    'privacy_threshold',3,
    'demand_level',case when v_total<3 then 'insufficient' when v_total<8 then 'steady' when v_total<20 then 'busy' else 'high' end,
    'total_requests',case when v_total>=3 then v_total else null end,
    'car_ride_requests',case when v_car>=3 then v_car else null end,
    'motorcycle_parcel_requests',case when v_parcel>=3 then v_parcel else null end,
    'updated_at',now()
  );
  return v_result;
end;
$function$;

revoke all on function public.driver_get_local_demand_pulse() from public,anon;
grant execute on function public.driver_get_local_demand_pulse() to authenticated;
