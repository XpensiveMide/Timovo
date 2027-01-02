-- Keep the first-market motorcycle pilot indicator scoped to Ado-Ekiti.
-- A motorcycle-ready driver in another city must never make this pilot look ready.
do $migration$
declare
  v_definition text;
  v_anchor text:='  return jsonb_build_object(';
  v_guard text:='  v_parcel_pilot_ready := v_parcel_pilot_ready and private.timovo_pilot_driver_vehicle_setup_ready(''Ado-Ekiti'',''Ekiti'',''motorcycle_parcel'');'||chr(10)||chr(10);
begin
  v_definition:=pg_get_functiondef('public.admin_get_launch_readiness()'::regprocedure);
  if position(v_guard in v_definition)>0 then
    raise notice 'Ado-Ekiti motorcycle pilot readiness scope already applied';
    return;
  end if;
  if position(v_anchor in v_definition)=0 then
    raise exception 'Launch readiness return point changed; refusing to patch';
  end if;
  v_definition:=replace(v_definition,v_anchor,v_guard||v_anchor);
  execute v_definition;
end
$migration$;
