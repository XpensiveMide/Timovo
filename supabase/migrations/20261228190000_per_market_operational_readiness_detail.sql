-- Show each target city's own driver/vehicle/FairFare/payout readiness alongside compliance.
-- This is a read-only snapshot enhancement; it does not activate or approve any service.
do $migration$
declare
  v_definition text;
  v_anchor text;
  v_replacement text;
begin
  v_definition:=pg_get_functiondef('public.admin_get_launch_readiness()'::regprocedure);
  if position('car_ride_operational_data_ready' in v_definition)>0 then
    raise notice 'Per-market operational readiness fields already exist';
    return;
  end if;

  v_anchor:='      ''car_ride_missing_checks'',coalesce(private.timovo_service_area_compliance_snapshot(c.id,''car_ride'')->''missing_checks'',''[]''::jsonb),';
  v_replacement:=v_anchor||chr(10)||
    '      ''car_ride_driver_vehicle_ready'',coalesce(private.timovo_pilot_driver_vehicle_setup_ready(c.city,c.state,''car_ride''),false),'||chr(10)||
    '      ''car_ride_operational_data_ready'',coalesce(c.is_active,false) and coalesce((private.timovo_service_area_compliance_snapshot(c.id,''car_ride'')->>''ready'')::boolean,false) and coalesce(private.timovo_pilot_driver_vehicle_setup_ready(c.city,c.state,''car_ride''),false),'||chr(10)||
    '      ''motorcycle_parcel_driver_vehicle_ready'',coalesce(private.timovo_pilot_driver_vehicle_setup_ready(c.city,c.state,''motorcycle_parcel''),false),'||chr(10)||
    '      ''motorcycle_parcel_operational_data_ready'',coalesce(c.is_active,false) and coalesce((private.timovo_service_area_compliance_snapshot(c.id,''motorcycle_parcel'')->>''ready'')::boolean,false) and coalesce(private.timovo_pilot_driver_vehicle_setup_ready(c.city,c.state,''motorcycle_parcel''),false),';
  if position(v_anchor in v_definition)=0 then
    raise exception 'Launch readiness market JSON anchor changed; refusing to patch';
  end if;
  v_definition:=replace(v_definition,v_anchor,v_replacement);
  execute v_definition;
end
$migration$;
