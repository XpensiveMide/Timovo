-- Tighten pilot readiness: a driver/vehicle is only a viable pilot unit when its
-- own verified payout recipient, complete FairFare profile and fresh local fuel record exist.
create or replace function private.timovo_pilot_driver_vehicle_setup_ready(
  p_city text,p_state text,p_service_mode text
) returns boolean
language sql stable security definer set search_path=''
as $$
 select exists(
  select 1
  from public.drivers d
  join public.vehicles v on v.driver_id=d.id
  join public.vehicle_cost_profiles p on p.driver_id=d.id and p.vehicle_id=v.id
  join public.driver_payout_recipients r on r.driver_id=d.id
  join public.fairfare_fuel_prices f on lower(f.state)=lower(p_state) and lower(f.city)=lower(p_city) and f.fuel_type=p.fuel_type
  where d.verification_status='approved'
    and lower(d.operating_city)=lower(p_city) and lower(d.operating_state)=lower(p_state)
    and public.driver_has_current_license(d.id)
    and v.verification_status='approved' and public.vehicle_has_current_documents(v.id)
    and v.vehicle_type=case p_service_mode when 'car_ride' then 'car' when 'motorcycle_parcel' then 'motorcycle' else null end
    and p.currency='NGN' and p.litres_per_100km between 0.1 and 100
    and p.maintenance_per_km is not null and p.maintenance_per_km>=0
    and p.depreciation_per_km is not null and p.depreciation_per_km>=0
    and p.driver_time_value_per_hour is not null and p.driver_time_value_per_hour>0
    and p.trip_overhead is not null and p.trip_overhead>=0
    and p.target_driver_earnings is not null and p.target_driver_earnings>0
    and p.vehicle_access_type in ('owned','rented','financed','leased')
    and p.vehicle_access_cost_per_trip is not null and p.vehicle_access_cost_per_trip>=0
    and (p.vehicle_access_type='owned' or p.vehicle_access_cost_per_trip>0)
    and p.fuel_type in ('petrol','diesel')
    and p.trip_time_buffer_minutes between 0 and 180
    and p.fuel_buffer_percent between 0 and 100
    and (p_service_mode='car_ride' or (
      p.parcel_handling_minutes between 1 and 120
      and p.parcel_cost_per_kg is not null and p.parcel_cost_per_kg>=0
      and p.parcel_cost_per_litre_volume is not null and p.parcel_cost_per_litre_volume>=0
      and p.fragile_parcel_surcharge is not null and p.fragile_parcel_surcharge>=0
    ))
    and r.status='active' and r.currency='NGN' and r.recipient_code is not null and r.confirmed_by_driver_at is not null
    and f.country='Nigeria' and f.currency='NGN' and f.price_per_litre>0
    and nullif(btrim(f.source_name),'') is not null
    and f.observed_at>=now()-interval '72 hours' and f.observed_at<=now()
    and f.verified_at>=now()-interval '72 hours' and f.verified_at<=now()
 );
$$;
revoke all on function private.timovo_pilot_driver_vehicle_setup_ready(text,text,text) from public,anon,authenticated;

do $$
declare v_definition text;
begin
 v_definition:=pg_get_functiondef('public.admin_get_launch_readiness()'::regprocedure);
 if position('v_car_pilot_ready := v_car_pilot_ready and private.timovo_pilot_driver_vehicle_setup_ready' in v_definition)>0 then
   raise notice 'Launch readiness FairFare gate already applied';
   return;
 end if;
 if position('  return jsonb_build_object(' in v_definition)=0 then
   raise exception 'Launch readiness return point changed; refusing automatic patch';
 end if;
 v_definition:=replace(v_definition,
   '  return jsonb_build_object(',
   '  v_car_pilot_ready := v_car_pilot_ready and private.timovo_pilot_driver_vehicle_setup_ready(''Ado-Ekiti'',''Ekiti'',''car_ride'');'||chr(10)||
   '  v_parcel_pilot_ready := v_parcel_pilot_ready and private.timovo_pilot_driver_vehicle_setup_ready(''Ado-Ekiti'',''Ekiti'',''motorcycle_parcel'');'||chr(10)||chr(10)||
   '  return jsonb_build_object(');
 execute v_definition;
end $$;
