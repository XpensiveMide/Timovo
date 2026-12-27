do $test$
declare
  i integer;
  v_created timestamptz;
begin
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  for i in 1..10 loop
    insert into public.trip_messages(booking_id,sender_id,body,created_at)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','  passenger message '||i||'  ','2000-01-01');
  end loop;
  select min(created_at) into v_created from public.trip_messages
  where booking_id='20000000-0000-4000-8000-000000000001' and sender_id='10000000-0000-4000-8000-000000000001';
  if v_created<now()-interval '5 seconds' then raise exception 'Client must not be able to spoof an old message timestamp'; end if;
  if exists(select 1 from public.trip_messages where booking_id='20000000-0000-4000-8000-000000000001' and body like ' %') then
    raise exception 'Trip message bodies must be normalized before storage';
  end if;

  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','eleventh message');
    raise exception 'Per-booking message rate limit must block message eleven';
  exception when raise_exception then
    if sqlerrm not like '%Trip message limit reached%' then raise; end if;
  end;

  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001',repeat('x',1001));
    raise exception 'Server must reject messages longer than 1000 characters';
  exception when raise_exception then
    if sqlerrm not like '%1 to 1000 characters%' then raise; end if;
  end;
  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','   ');
    raise exception 'Server must reject empty messages';
  exception when raise_exception then
    if sqlerrm not like '%1 to 1000 characters%' then raise; end if;
  end;

  -- A separate driver account may send at most 30 messages per minute across trips.
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
  for i in 1..10 loop
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','driver one '||i);
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','driver two '||i);
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002','driver three '||i);
  end loop;
  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000002','global limit exceeded');
    raise exception 'Global message rate limit must block message thirty-one';
  exception when raise_exception then
    if sqlerrm not like '%Message limit reached%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','outsider message');
    raise exception 'Non-participants must not send trip messages';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000001','completed trip message');
    raise exception 'Completed trips must not accept new chat messages';
  exception when insufficient_privilege then null;
  end;

  perform set_config('app.session_active','false',true);
  begin
    insert into public.trip_messages(booking_id,sender_id,body)
    values('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000001','stale session message');
    raise exception 'Inactive sessions must not send trip messages';
  exception when insufficient_privilege then null;
  end;
end
$test$;
