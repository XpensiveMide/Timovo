-- Verify admin MFA/session gates and preserve driver self-only ledger access.
set role authenticated;

select set_config('request.timovo.session_active','true',false);
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000000d1',false);
select set_config('request.jwt.claims','{"aal":"aal1"}',false);

do $test$
declare v_count integer;
begin
  select count(*) into v_count from public.driver_payout_ledger;
  if v_count<>1 then
    raise exception 'Driver must see only their own payout ledger row; saw %',v_count;
  end if;
end
$test$;

-- An administrator without MFA must not see payout ledger rows.
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000000a1',false);
select set_config('request.jwt.claims','{"aal":"aal1"}',false);

do $test$
declare v_count integer;
begin
  select count(*) into v_count from public.driver_payout_ledger;
  if v_count<>0 then
    raise exception 'Administrator without MFA must see zero payout ledger rows; saw %',v_count;
  end if;
end
$test$;

-- An administrator with MFA but an inactive TIMOVO session must also be denied.
select set_config('request.jwt.claims','{"aal":"aal2"}',false);
select set_config('request.timovo.session_active','false',false);

do $test$
declare v_count integer;
begin
  select count(*) into v_count from public.driver_payout_ledger;
  if v_count<>0 then
    raise exception 'Administrator with inactive session must see zero payout ledger rows; saw %',v_count;
  end if;
end
$test$;

-- Active administrator session plus aal2 may read the ledger.
select set_config('request.timovo.session_active','true',false);

do $test$
declare v_count integer;
begin
  select count(*) into v_count from public.driver_payout_ledger;
  if v_count<>2 then
    raise exception 'MFA administrator should see both fixture ledger rows; saw %',v_count;
  end if;
end
$test$;

reset role;
