-- Recheck active-trip state at the database boundary before a driver
-- submits a fare or accepts a passenger counteroffer. This supplements the
-- driver availability flag and the unique active-trip index.
do $$
declare
  v_def text;
  v_new text;
begin
  select pg_get_functiondef('public.driver_submit_fare_offer(uuid,numeric,numeric,uuid)'::regprocedure)
    into v_def;
  if position('active_trip.status in (''accepted'',''arrived'',''in_progress'')' in v_def) = 0 then
    v_new := replace(
      v_def,
      'OR v_driver.is_available IS DISTINCT FROM true',
      'OR v_driver.is_available IS DISTINCT FROM true
     OR EXISTS (
       SELECT 1 FROM public.bookings active_trip
       WHERE active_trip.driver_id = v_driver_id
         AND active_trip.status IN (''accepted'',''arrived'',''in_progress'')
     )'
    );
    if v_new = v_def then
      raise exception 'Could not safely patch driver_submit_fare_offer';
    end if;
    execute v_new;
  end if;

  select pg_get_functiondef('public.driver_respond_to_counteroffer(uuid,boolean)'::regprocedure)
    into v_def;
  if position('active_trip.status in (''accepted'',''arrived'',''in_progress'')' in v_def) = 0 then
    v_new := replace(
      v_def,
      'or v_driver.is_available is distinct from true',
      'or v_driver.is_available is distinct from true
     or exists (
       select 1 from public.bookings active_trip
       where active_trip.driver_id = v_driver_id
         and active_trip.status in (''accepted'',''arrived'',''in_progress'')
     )'
    );
    if v_new = v_def then
      raise exception 'Could not safely patch driver_respond_to_counteroffer';
    end if;
    execute v_new;
  end if;
end
$$;
