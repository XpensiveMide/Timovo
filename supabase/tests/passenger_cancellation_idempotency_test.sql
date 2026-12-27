do $test$
declare
  v_result jsonb;
  v_count integer;
  v_reason text;
begin
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);

  v_result:=public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000001','Passenger changed plans');
  if v_result->>'already_cancelled'<>'false' then raise exception 'First pending cancellation must report a new cancellation'; end if;
  select count(*) into v_count from public.notifications
  where booking_id='20000000-0000-4000-8000-000000000001' and notification_type='driver_offer_closed';
  if v_count<>1 then raise exception 'Pending cancellation must notify each affected driver once'; end if;
  select cancellation_reason into v_reason from public.bookings where id='20000000-0000-4000-8000-000000000001';
  v_result:=public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000001','A different retry reason');
  if v_result->>'already_cancelled'<>'true' then raise exception 'Pending cancellation retry must return success'; end if;
  if (select cancellation_reason from public.bookings where id='20000000-0000-4000-8000-000000000001') is distinct from v_reason then
    raise exception 'Cancellation retry must not overwrite the original reason';
  end if;
  select count(*) into v_count from public.notifications
  where booking_id='20000000-0000-4000-8000-000000000001' and notification_type='driver_offer_closed';
  if v_count<>1 then raise exception 'Cancellation retry must not duplicate driver notifications'; end if;

  v_result:=public.customer_cancel_assigned_booking('20000000-0000-4000-8000-000000000002','Vehicle does not match');
  if v_result->>'already_cancelled'<>'false' then raise exception 'First assigned cancellation must report a new cancellation'; end if;
  v_result:=public.customer_cancel_assigned_booking('20000000-0000-4000-8000-000000000002','Retry after network timeout');
  if v_result->>'already_cancelled'<>'true' then raise exception 'Assigned cancellation retry must return success'; end if;

  begin
    perform public.customer_cancel_assigned_booking('20000000-0000-4000-8000-000000000004','Trip already completed');
    raise exception 'Completed trip must not be cancelled';
  exception when raise_exception then
    if sqlerrm not like '%not started%' then raise; end if;
  end;
  begin
    perform public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000005','Already cancelled by driver');
    raise exception 'Cancellation by another party must not be reported as passenger success';
  exception when raise_exception then
    if sqlerrm not like '%unassigned pending bookings%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
  begin
    perform public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000001','Not my booking');
    raise exception 'Another passenger must not cancel this booking';
  exception when raise_exception then
    if sqlerrm not like '%does not belong%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
  begin
    perform public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000001','Driver must not cancel');
    raise exception 'Driver must not use passenger cancellation';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
  begin
    perform public.customer_cancel_pending_booking('20000000-0000-4000-8000-000000000001','Admin must not cancel');
    raise exception 'Administrator must not use passenger cancellation';
  exception when insufficient_privilege then null;
  end;
end
$test$;
