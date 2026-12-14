-- Give passengers a clear eligibility error if a driver already has
-- another active trip. The unique partial index remains the final race guard.
do $$
declare
  v_def text;
  v_new text;
begin
  select pg_get_functiondef('public.customer_accept_driver_offer(uuid)'::regprocedure)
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
      raise exception 'Could not safely patch customer_accept_driver_offer';
    end if;
    execute v_new;
  end if;
end
$$;
