-- Support intake rate limit: three customer-originated cases per hour.
insert into auth.sessions(id,user_id) values ('f0000000-0000-4000-8000-000000000007','11111111-1111-4111-8111-111111111111');
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select set_config('request.jwt.claims','{"aal":"aal1","session_id":"f0000000-0000-4000-8000-000000000007"}',false);
set role authenticated;
do $support_intake_rate_limit$
begin
  if not exists (
    select 1 from pg_trigger
    where tgname='support_case_intake_rate_limit_before_insert'
      and tgrelid='public.support_cases'::regclass
      and not tgisinternal
  ) then
    raise exception 'Support intake rate-limit trigger is missing';
  end if;
  if has_table_privilege('authenticated','private.support_case_intake_rate_limits','SELECT')
    or has_table_privilege('authenticated','private.support_case_intake_rate_limits','INSERT')
    or has_table_privilege('anon','private.support_case_intake_rate_limits','SELECT') then
    raise exception 'Support intake counters must not be directly accessible';
  end if;

  -- support_case_test has already opened one case for this customer.
  perform public.customer_open_support_case(
    null,'other','Second synthetic issue','A second synthetic support request.'
  );
  perform public.customer_open_support_case(
    null,'other','Third synthetic issue','A third synthetic support request.'
  );
  begin
    perform public.customer_open_support_case(
      null,'other','Fourth synthetic issue','A fourth synthetic support request.'
    );
    raise exception 'Fourth customer support case unexpectedly succeeded';
  exception when sqlstate 'P0001' then
    if sqlerrm not like 'For abuse prevention, you can open up to three new support cases per hour%' then
      raise;
    end if;
  end;
end;
$support_intake_rate_limit$;
reset role;

-- Inspect the private counter only as the database owner, never as a customer.
do $support_intake_counter_assertion$
declare v_count integer;
begin
  select request_count into v_count
  from private.support_case_intake_rate_limits
  where user_id='11111111-1111-4111-8111-111111111111';
  if v_count<>3 then
    raise exception 'Expected exactly three accepted support cases in the active window, found %',v_count;
  end if;
end;
$support_intake_counter_assertion$;
-- Expired windows reset atomically and permit a fresh three-case window.
update private.support_case_intake_rate_limits
set window_started_at=clock_timestamp()-interval '1 hour 1 second',
    request_count=3
where user_id='11111111-1111-4111-8111-111111111111';
set role authenticated;
select public.customer_open_support_case(
  null,'other','Fresh-window synthetic issue','A request after the one-hour window expired.'
);
reset role;
do $support_intake_window_reset$
declare
  v_count integer;
  v_started_at timestamptz;
begin
  select request_count,window_started_at into v_count,v_started_at
  from private.support_case_intake_rate_limits
  where user_id='11111111-1111-4111-8111-111111111111';
  if v_count<>1 then
    raise exception 'Expired support intake window did not reset to one accepted case; found %',v_count;
  end if;
  if v_started_at < clock_timestamp()-interval '2 minutes' then
    raise exception 'Expired support intake window did not receive a fresh start timestamp';
  end if;
  if not exists (
    select 1 from public.support_cases
    where user_id='11111111-1111-4111-8111-111111111111'
      and subject='Fresh-window synthetic issue'
  ) then
    raise exception 'Fresh-window support request was not persisted';
  end if;
end;
$support_intake_window_reset$;
select 'PASS: support intake is atomically limited to three cases per user per hour' as test_result;
