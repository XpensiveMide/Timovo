\set ON_ERROR_STOP on
insert into public.drivers(id,verification_status) values
 ('00000000-0000-0000-0000-000000000001','approved');

insert into public.timovo_driver_payout_requests(id,driver_id,amount,status,provider_reference)
values
 ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',1000,'processing','tmv_success_1'),
 ('10000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000001',2000,'processing','tmv_fail_1'),
 ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001',3000,'processing','tmv_reverse_1'),
 ('10000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000001',4000,'processing','tmv_reverse_pending_1');

select set_config('request.jwt.claims','{"role":"service_role"}',false);

do $success$
declare r jsonb; n integer; bal numeric; v_status text;
begin
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000001','tmv_success_1','success','tr_success',null);
 if r->>'status'<>'paid' or r->>'idempotent'<>'false' then raise exception 'First success did not finalize: %',r; end if;
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000001','tmv_success_1','success','tr_success',null);
 if r->>'status'<>'paid' or r->>'idempotent'<>'true' then raise exception 'Duplicate success not idempotent: %',r; end if;
 select count(*),sum(amount) into n,bal from public.timovo_driver_earnings_ledger where idempotency_key='payout-transfer:10000000-0000-0000-0000-000000000001:debit';
 if n<>1 or bal<>-1000 then raise exception 'Success debit not exactly once: count %, balance %',n,bal; end if;
 begin
  perform public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000001','tmv_success_1','failed',null,'late failure');
  raise exception 'Paid transfer was downgraded to failed';
 exception when others then
  if sqlerrm='Paid transfer was downgraded to failed' then raise; end if;
 end;
 select status into v_status from public.timovo_driver_payout_requests where id='10000000-0000-0000-0000-000000000001';
 if v_status<>'paid' then raise exception 'Paid status changed after late failure'; end if;
end
$success$;

do $failure$
declare r jsonb; n integer; v_status text;
begin
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000002','tmv_fail_1','failed',null,'provider declined');
 if r->>'status'<>'failed' then raise exception 'Failure was not recorded: %',r; end if;
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000002','tmv_fail_1','failed',null,'duplicate');
 if r->>'idempotent'<>'true' then raise exception 'Duplicate failure not idempotent: %',r; end if;
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000002','tmv_fail_1','success','late_success',null);
 if r->>'manual_reconciliation'<>'true' or r->>'status'<>'processing' then
  raise exception 'Late success did not enter protected reconciliation state: %',r;
 end if;
 select status into v_status from public.timovo_driver_payout_requests where id='10000000-0000-0000-0000-000000000002';
 if v_status<>'processing' then raise exception 'Late success did not reserve the payout amount'; end if;
 select count(*) into n from public.timovo_driver_earnings_ledger where idempotency_key like 'payout-transfer:10000000-0000-0000-0000-000000000002:%';
 if n<>0 then raise exception 'Late success was auto-debited before reconciliation'; end if;
end
$failure$;

do $reversal$
declare r jsonb; n integer; bal numeric;
begin
 perform public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000003','tmv_reverse_1','success','tr_reverse',null);
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000003','tmv_reverse_1','reversed','tr_reverse','provider reversal');
 if r->>'reversed'<>'true' then raise exception 'Reversal not recorded: %',r; end if;
 perform public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000003','tmv_reverse_1','reversed','tr_reverse','duplicate reversal');
 select count(*),sum(amount) into n,bal from public.timovo_driver_earnings_ledger
 where idempotency_key like 'payout-transfer:10000000-0000-0000-0000-000000000003:%';
 if n<>2 or bal<>0 then raise exception 'Reversal did not restore balance exactly once: entries %, net %',n,bal; end if;
end
$reversal$;

do $pending_reversal$
declare r jsonb; n integer;
begin
 r:=public.timovo_finalize_driver_payout('10000000-0000-0000-0000-000000000004','tmv_reverse_pending_1','reversed',null,'provider reversed before confirmation');
 if r->>'status'<>'failed' then raise exception 'Pending reversal not closed safely: %',r; end if;
 select count(*) into n from public.timovo_driver_earnings_ledger
 where idempotency_key like 'payout-transfer:10000000-0000-0000-0000-000000000004:%';
 if n<>0 then raise exception 'Unpaid transfer reversal created an incorrect balance credit'; end if;
end
$pending_reversal$;

do $grants$
begin
 if has_function_privilege('authenticated','public.timovo_finalize_driver_payout(uuid,text,text,text,text)','EXECUTE') then
  raise exception 'Authenticated users must not execute payout finalizer';
 end if;
 if not has_function_privilege('service_role','public.timovo_finalize_driver_payout(uuid,text,text,text,text)','EXECUTE') then
  raise exception 'Service role must execute payout finalizer';
 end if;
end
$grants$;

select 'PASS: payout success/failure/reversal idempotency, stale-event protection, ledger accounting and RPC permissions' as test_result;
