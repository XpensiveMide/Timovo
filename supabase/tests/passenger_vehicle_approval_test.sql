do $test$
declare
  v_decision jsonb;
  v_history jsonb;
  v_count integer;
  v_vehicle uuid;
begin
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);

  -- The base migration keeps the gate disabled until the UI and release migration are ready.
  if private.timovo_passenger_vehicle_approval_enabled() is distinct from false then
    raise exception 'Base passenger vehicle approval flag must default off';
  end if;

  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000001','approved');
    raise exception 'Vehicle approval must not run while the feature flag is off';
  exception when raise_exception then
    if sqlerrm not like '%not enabled yet%' then raise; end if;
  end;

  -- The release migration turns on the database gate after the UI is ready.
  if private.timovo_passenger_vehicle_approval_enabled() is distinct from true then
    raise exception 'Passenger vehicle approval release flag must be enabled';
  end if;
  if public.customer_passenger_vehicle_approval_is_enabled() is distinct from true then
    raise exception 'Passenger feature check RPC must expose the enabled state to the passenger';
  end if;
  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000006','approved');
    raise exception 'Passenger must not approve a vehicle before the driver arrives';
  exception when raise_exception then
    if sqlerrm not like '%after your assigned driver has arrived%' then raise; end if;
  end;

  begin
    update public.bookings set status='in_progress' where id='30000000-0000-4000-8000-000000000001';
    raise exception 'Trip start must be blocked until passenger approval';
  exception when raise_exception then
    if sqlerrm not like '%Passenger approval%' then raise; end if;
  end;

  perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000001','approved');
  update public.bookings set status='in_progress' where id='30000000-0000-4000-8000-000000000001';
  select count(*) into v_count from public.booking_vehicle_approval_events where booking_id='30000000-0000-4000-8000-000000000001';
  if v_count<>1 then raise exception 'Initial vehicle approval must be audited'; end if;

  -- A changed vehicle invalidates the old approval and requires a new decision.
  perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000002','approved');
  update public.bookings set vehicle_id='20000000-0000-4000-8000-000000000002' where id='30000000-0000-4000-8000-000000000002';
  v_decision:=public.customer_get_assigned_vehicle_decision('30000000-0000-4000-8000-000000000002');
  if v_decision->>'decision' is not null then raise exception 'Old approval must not transfer to a replacement vehicle'; end if;
  begin
    update public.bookings set status='in_progress' where id='30000000-0000-4000-8000-000000000002';
    raise exception 'Replacement vehicle must require fresh approval';
  exception when raise_exception then
    if sqlerrm not like '%Passenger approval%' then raise; end if;
  end;
  perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000002','approved');
  update public.bookings set status='in_progress' where id='30000000-0000-4000-8000-000000000002';
  select count(*) into v_count from public.booking_vehicle_approval_events where booking_id='30000000-0000-4000-8000-000000000002';
  if v_count<>2 then raise exception 'Both original and replacement vehicle approvals must remain in history'; end if;
  v_history:=public.customer_get_assigned_vehicle_decision_history('30000000-0000-4000-8000-000000000002');
  if jsonb_array_length(v_history->'events')<>2 then raise exception 'Passenger must be able to view complete vehicle approval history'; end if;
  if v_history->'events'->0->>'vehicle_color'<>'Silver' or v_history->'events'->1->>'vehicle_color'<>'Black' then
    raise exception 'Vehicle approval history must preserve the exact vehicle identities';
  end if;

  perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000003','rejected');
  begin
    update public.bookings set status='in_progress' where id='30000000-0000-4000-8000-000000000003';
    raise exception 'A rejected vehicle must never start the trip';
  exception when raise_exception then
    if sqlerrm not like '%Passenger approval%' then raise; end if;
  end;

  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000004','approved');
    raise exception 'Unapproved vehicle must not be reviewable';
  exception when raise_exception then
    if sqlerrm not like '%no longer approved%' then raise; end if;
  end;
  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000005','approved');
    raise exception 'Vehicle with expired documents must not be reviewable';
  exception when raise_exception then
    if sqlerrm not like '%no longer approved%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000003','approved');
    raise exception 'Driver must not approve a passenger vehicle decision';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.customer_get_assigned_vehicle_decision_history('30000000-0000-4000-8000-000000000002');
    raise exception 'Driver must not read passenger vehicle approval history';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.customer_get_assigned_vehicle_decision('30000000-0000-4000-8000-000000000002');
    raise exception 'Driver must not read passenger vehicle approval decisions';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
  begin
    perform public.customer_review_assigned_vehicle('30000000-0000-4000-8000-000000000003','approved');
    raise exception 'Administrator must not approve a passenger vehicle decision';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.customer_get_assigned_vehicle_decision('30000000-0000-4000-8000-000000000002');
    raise exception 'Administrator must not read passenger vehicle approval decisions';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
  begin
    perform public.customer_get_assigned_vehicle_decision_history('30000000-0000-4000-8000-000000000002');
    raise exception 'Another passenger must not read someone else vehicle approval history';
  exception when raise_exception then
    if sqlerrm not like '%Booking not found%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  if has_table_privilege('authenticated','public.booking_vehicle_approval_events','INSERT') then
    raise exception 'Passengers must not directly insert approval audit events';
  end if;
  select id into v_vehicle from public.booking_vehicle_approval_events where booking_id='30000000-0000-4000-8000-000000000002' limit 1;
  begin
    update public.booking_vehicle_approval_events set decision='rejected' where id=v_vehicle;
    raise exception 'Approval history must be immutable';
  exception when raise_exception then
    if sqlerrm not like '%immutable%' then raise; end if;
  end;
  begin
    delete from public.booking_vehicle_approval_events where id=v_vehicle;
    raise exception 'Approval history must not be deletable';
  exception when raise_exception then
    if sqlerrm not like '%immutable%' then raise; end if;
  end;
end
$test$;
