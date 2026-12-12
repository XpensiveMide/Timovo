\set ON_ERROR_STOP on

-- This test continues the exact synthetic booking accepted by
-- scheduled_booking_test.sql. No production rows or accounts are involved.

-- A different driver must never advance another driver's accepted trip.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $wrong_driver$
begin
  begin
    perform public.driver_update_trip_status(
      '30000000-0000-4000-8000-000000000003','arrived'
    );
    raise exception 'Unassigned driver unexpectedly changed trip status';
  exception when others then
    if sqlerrm='Unassigned driver unexpectedly changed trip status' then raise; end if;
    if sqlerrm <> 'This trip is not assigned to your driver account' then raise; end if;
  end;
end
$wrong_driver$;
rollback;

-- NULL and unknown states must fail closed; completion cannot skip arrival/start.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $invalid_transitions$
begin
  begin
    perform public.driver_update_trip_status(
      '30000000-0000-4000-8000-000000000003',null
    );
    raise exception 'NULL trip state unexpectedly succeeded';
  exception when others then
    if sqlerrm='NULL trip state unexpectedly succeeded' then raise; end if;
    if sqlerrm <> 'Invalid trip update' then raise; end if;
  end;

  begin
    perform public.driver_update_trip_status(
      '30000000-0000-4000-8000-000000000003','completed'
    );
    raise exception 'Trip completed before arrival/start';
  exception when others then
    if sqlerrm='Trip completed before arrival/start' then raise; end if;
    if sqlerrm <> 'Only an active trip can be completed' then raise; end if;
  end;
end
$invalid_transitions$;

-- The assigned driver can only advance through the required ordered states.
do $arrive$
declare result jsonb;
begin
  result := public.driver_update_trip_status(
    '30000000-0000-4000-8000-000000000003','arrived'
  );
  if result->>'status' <> 'arrived' then
    raise exception 'Arrival RPC did not confirm arrived status';
  end if;
  if not exists (
    select 1 from public.bookings
    where id='30000000-0000-4000-8000-000000000003'
      and status='arrived' and driver_arrived_at is not null
  ) then
    raise exception 'Arrival state or server timestamp was not stored';
  end if;
end
$arrive$;

do $duplicate_arrival$
begin
  begin
    perform public.driver_update_trip_status(
      '30000000-0000-4000-8000-000000000003','arrived'
    );
    raise exception 'Duplicate arrival unexpectedly succeeded';
  exception when others then
    if sqlerrm='Duplicate arrival unexpectedly succeeded' then raise; end if;
    if sqlerrm <> 'You can mark arrival only after the trip is accepted' then raise; end if;
  end;
end
$duplicate_arrival$;

do $start_trip$
declare result jsonb;
begin
  result := public.driver_update_trip_status(
    '30000000-0000-4000-8000-000000000003','in_progress'
  );
  if result->>'status' <> 'in_progress' then
    raise exception 'Trip start RPC did not confirm in_progress status';
  end if;
  if not exists (
    select 1 from public.bookings
    where id='30000000-0000-4000-8000-000000000003'
      and status='in_progress' and trip_started_at is not null
  ) then
    raise exception 'Trip start state or server timestamp was not stored';
  end if;
end
$start_trip$;

do $complete_trip$
declare result jsonb;
begin
  result := public.driver_update_trip_status(
    '30000000-0000-4000-8000-000000000003','completed'
  );
  if result->>'status' <> 'completed' then
    raise exception 'Trip completion RPC did not confirm completed status';
  end if;
  if not exists (
    select 1 from public.bookings
    where id='30000000-0000-4000-8000-000000000003'
      and status='completed'
      and driver_arrived_at is not null
      and trip_started_at is not null
      and trip_completed_at is not null
      and driver_arrived_at <= trip_started_at
      and trip_started_at <= trip_completed_at
  ) then
    raise exception 'Trip completion timestamps or final state are inconsistent';
  end if;
end
$complete_trip$;

do $completed_trip_is_terminal$
begin
  begin
    perform public.driver_update_trip_status(
      '30000000-0000-4000-8000-000000000003','in_progress'
    );
    raise exception 'Completed trip unexpectedly moved backwards';
  exception when others then
    if sqlerrm='Completed trip unexpectedly moved backwards' then raise; end if;
    if sqlerrm <> 'Mark arrival before starting the trip' then raise; end if;
  end;
end
$completed_trip_is_terminal$;
commit;

select 'PASS: assigned-driver trip lifecycle and invalid transitions' as test_result;
