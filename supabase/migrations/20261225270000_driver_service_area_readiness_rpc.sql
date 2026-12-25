-- A driver may see only the compliance readiness for their own operating area.
-- Never expose administrator notes, evidence, reviewer identities or other cities.
create or replace function public.driver_service_area_readiness()
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  v_driver public.drivers%rowtype;
  v_city_id uuid;
  v_city_active boolean := false;
  v_car_snapshot jsonb := '{}'::jsonb;
  v_parcel_snapshot jsonb := '{}'::jsonb;
  v_has_car boolean := false;
  v_has_motorcycle boolean := false;
begin
  if auth.uid() is null or not private.timovo_session_is_active() then
    raise exception 'An active authenticated driver session is required' using errcode='42501';
  end if;

  select * into v_driver
    from public.drivers
   where id = auth.uid();

  if not found then
    raise exception 'Driver profile not found' using errcode='42501';
  end if;

  select sc.id, sc.is_active
    into v_city_id, v_city_active
    from public.service_cities sc
   where sc.country='Nigeria'
     and lower(btrim(sc.state))=lower(btrim(coalesce(v_driver.operating_state,'')))
     and lower(btrim(sc.city))=lower(btrim(coalesce(v_driver.operating_city,'')))
   limit 1;

  if v_city_id is not null then
    v_car_snapshot := private.timovo_service_area_compliance_snapshot(v_city_id,'car_ride');
    v_parcel_snapshot := private.timovo_service_area_compliance_snapshot(v_city_id,'motorcycle_parcel');
  end if;

  select exists(
    select 1 from public.vehicles v
     where v.driver_id=v_driver.id
       and v.vehicle_type='car'
       and v.verification_status='approved'
       and public.vehicle_has_current_documents(v.id)
  ) into v_has_car;

  select exists(
    select 1 from public.vehicles v
     where v.driver_id=v_driver.id
       and v.vehicle_type='motorcycle'
       and v.verification_status='approved'
       and public.vehicle_has_current_documents(v.id)
  ) into v_has_motorcycle;

  return jsonb_build_object(
    'city_found',v_city_id is not null,
    'city_active',coalesce(v_city_active,false),
    'city',v_driver.operating_city,
    'state',v_driver.operating_state,
    'car_ride',jsonb_build_object(
      'has_approved_vehicle',v_has_car,
      'independently_approved',coalesce((v_car_snapshot->>'independently_verified')::boolean,false),
      'ready',coalesce((v_car_snapshot->>'ready')::boolean,false) and v_has_car and coalesce(v_city_active,false),
      'missing_checks',coalesce(v_car_snapshot->'missing_checks','[]'::jsonb)
    ),
    'motorcycle_parcel',jsonb_build_object(
      'has_approved_vehicle',v_has_motorcycle,
      'independently_approved',coalesce((v_parcel_snapshot->>'independently_verified')::boolean,false),
      'ready',coalesce((v_parcel_snapshot->>'ready')::boolean,false) and v_has_motorcycle and coalesce(v_city_active,false),
      'missing_checks',coalesce(v_parcel_snapshot->'missing_checks','[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.driver_service_area_readiness() from public,anon;
grant execute on function public.driver_service_area_readiness() to authenticated;
