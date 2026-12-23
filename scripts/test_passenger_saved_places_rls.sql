\set ON_ERROR_STOP on
begin;
set role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);

insert into public.passenger_saved_places(user_id,label,address,city,state)
select auth.uid(),'Place '||g,'Address '||g,'Akure','Ondo'
from generate_series(1,10) g;

do $$
declare
  failure_message text;
begin
  begin
    insert into public.passenger_saved_places(user_id,label,address,city,state)
    values(auth.uid(),'Eleventh','11 Test Road','Akure','Ondo');
    raise exception 'TEST_FAILURE: eleventh place was accepted';
  exception when raise_exception then
    get stacked diagnostics failure_message = message_text;
    if failure_message <> 'You can save up to 10 places' then
      raise;
    end if;
  end;
end;
$$;

do $$
begin
  if (select count(*) from public.passenger_saved_places) <> 10 then
    raise exception 'TEST_FAILURE: owner cannot read exactly ten own places';
  end if;
end;
$$;

-- A passenger cannot create a row for another user.
do $$
declare failure_message text;
begin
  begin
    insert into public.passenger_saved_places(user_id,label,address,city,state)
    values('22222222-2222-4222-8222-222222222222','Other','Other Road','Akure','Ondo');
    raise exception 'TEST_FAILURE: cross-account insert was accepted';
  exception when raise_exception then
    get stacked diagnostics failure_message = message_text;
    if failure_message <> 'You can only manage your own saved places' then raise; end if;
  end;
end;
$$;

-- Switching identity must hide the first passenger's saved places.
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
do $$
begin
  if (select count(*) from public.passenger_saved_places) <> 0 then
    raise exception 'TEST_FAILURE: another account can read saved places';
  end if;
  if has_table_privilege('anon','public.passenger_saved_places','select') then
    raise exception 'TEST_FAILURE: anon has SELECT privilege';
  end if;
end;
$$;

-- A driver account cannot create passenger saved places.
do $$
declare failure_message text;
begin
  begin
    insert into public.passenger_saved_places(user_id,label,address,city,state)
    values(auth.uid(),'Driver place','Driver Road','Akure','Ondo');
    raise exception 'TEST_FAILURE: driver account created a saved place';
  exception when raise_exception then
    get stacked diagnostics failure_message = message_text;
    if failure_message <> 'Saved places are available to passenger accounts only' then raise; end if;
  end;
end;
$$;
rollback;
