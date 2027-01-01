do $migration$
declare
  v_definition text;
  v_old text := '  if p_next_status = ''in_progress'' then';
  v_new text := '  if p_next_status = ''completed'' and p_pickup_code is distinct from ''COMPLETE'' then
    return pg_catalog.jsonb_build_object(
      ''ok'', false,
      ''message'', ''Confirm the passenger has safely reached the agreed destination and send the required COMPLETE confirmation.''
    );
  end if;

  if p_next_status = ''in_progress'' then';
  v_first integer;
begin
  v_definition := pg_catalog.pg_get_functiondef('public.driver_update_trip_status(uuid,text,text)'::pg_catalog.regprocedure);
  v_first := pg_catalog.strpos(v_definition, v_old);
  if v_first = 0 then
    raise exception 'Expected trip-status function section was not found; migration stopped without changing the function.';
  end if;
  if pg_catalog.strpos(pg_catalog.substr(v_definition, v_first + pg_catalog.length(v_old)), v_old) > 0 then
    raise exception 'Unexpected duplicate trip-status section; migration stopped.';
  end if;
  v_definition := pg_catalog.replace(v_definition, v_old, v_new);
  execute v_definition;
end
$migration$;