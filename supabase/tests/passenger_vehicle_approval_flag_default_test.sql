do $test$
begin
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  if private.timovo_passenger_vehicle_approval_enabled() is distinct from false then
    raise exception 'Base passenger vehicle approval flag must default off';
  end if;
  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000007','approved');
    raise exception 'Vehicle approval must not run while the feature flag is off';
  exception when raise_exception then
    if sqlerrm not like '%not enabled yet%' then raise; end if;
  end;
  update public.bookings set status='in_progress'
  where id='30000000-0000-4000-8000-000000000007';
  if not exists(select 1 from public.bookings where id='30000000-0000-4000-8000-000000000007' and status='in_progress') then
    raise exception 'Base migration must not strand existing trips while the feature flag is off';
  end if;
end
$test$;
