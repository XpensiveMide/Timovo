do $test$
declare
 v_result jsonb;
 v_count integer;
begin
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
 v_result:=public.driver_get_benefits_summary();
 if v_result->>'enabled'<>'false' or v_result->>'balance' is not null
   or v_result->>'lifetime_earned' is not null
   or v_result->>'message' not ilike '%No points, cash bonuses, gifts or welfare credits are currently active%' then
  raise exception 'Driver benefits must remain explicitly disabled and show no redeemable value';
 end if;

 insert into public.driver_benefits_accounts(driver_id,points_balance,lifetime_earned,lifetime_redeemed)
 values
 ('10000000-0000-4000-8000-000000000001',200,250,50),
 ('10000000-0000-4000-8000-000000000002',900,900,0);
 insert into public.driver_benefits_ledger(driver_id,entry_type,points_delta,booking_id,idempotency_key,description)
 values
 ('10000000-0000-4000-8000-000000000001','completed_trip',250,'20000000-0000-4000-8000-000000000001','driver-benefit-test-001','Test-only completed trip entry'),
 ('10000000-0000-4000-8000-000000000002','completed_trip',900,'20000000-0000-4000-8000-000000000001','driver-benefit-test-002','Other driver entry');

 v_result:=public.driver_get_benefits_summary();
 if v_result->>'enabled'<>'false' or v_result->>'balance' is not null
   or v_result->'recent_activity'<>'[]'::jsonb then
  raise exception 'Disabled programme must not expose stored points or ledger activity';
 end if;

 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
 select count(*) into v_count from public.driver_benefits_accounts;
 if v_count<>1 then raise exception 'Driver can only read their own benefits account'; end if;
 select count(*) into v_count from public.driver_benefits_ledger;
 if v_count<>1 then raise exception 'Driver can only read their own benefits ledger'; end if;
 begin
  insert into public.driver_benefits_ledger(driver_id,entry_type,points_delta,idempotency_key,description)
  values('10000000-0000-4000-8000-000000000001','promotion',10,'browser-insert-test','Browser must not award points');
  raise exception 'Browser roles must not insert benefits ledger entries';
 exception when insufficient_privilege then null;
 end;
 execute 'reset role';

 execute 'set local role service_role';
 begin
  update public.driver_benefits_ledger set description='tampered'
  where idempotency_key='driver-benefit-test-001';
  raise exception 'Service role must not rewrite ledger history';
 exception when raise_exception then
  if sqlerrm not like '%immutable%' then raise; end if;
 end;
 execute 'reset role';

 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
 begin
  perform public.driver_get_benefits_summary();
  raise exception 'Admin identities must not use driver benefits view';
 exception when insufficient_privilege then null;
 end;
 perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
 perform set_config('app.session_active','false',true);
 begin
  perform public.driver_get_benefits_summary();
  raise exception 'Inactive sessions must not read driver benefits';
 exception when insufficient_privilege then null;
 end;
end
$test$;
