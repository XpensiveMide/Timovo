-- Authenticated driver payout request creation. This records a request only;
-- it does not initiate a bank transfer or expose bank details.
create or replace function public.timovo_request_driver_payout(p_amount numeric)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_driver uuid:=auth.uid();
 v_driver_status text;
 v_ledger_balance numeric(14,2);
 v_pending numeric(14,2);
 v_available numeric(14,2);
 v_request_id uuid;
begin
 if v_driver is null then raise exception 'Sign in required' using errcode='42501'; end if;
 if p_amount is null or p_amount < 1000 or p_amount <> round(p_amount,2) then
  raise exception 'Minimum payout request is ₦1,000';
 end if;
 select d.verification_status into v_driver_status
 from public.drivers d where d.id=v_driver for update;
 if not found or v_driver_status<>'approved' then
  raise exception 'Only approved drivers can request a payout';
 end if;
 select coalesce(sum(e.amount),0)::numeric(14,2) into v_ledger_balance
 from public.timovo_driver_earnings_ledger e where e.driver_id=v_driver;
 select coalesce(sum(p.amount),0)::numeric(14,2) into v_pending
 from public.timovo_driver_payout_requests p
 where p.driver_id=v_driver and p.status in ('requested','approved','processing');
 v_available:=greatest(v_ledger_balance-v_pending,0);
 if p_amount>v_available then
  raise exception 'Requested amount exceeds your available balance';
 end if;
 insert into public.timovo_driver_payout_requests(driver_id,amount,idempotency_key)
 values(v_driver,p_amount,'driver-request:'||v_driver::text||':'||gen_random_uuid()::text)
 returning id into v_request_id;
 return jsonb_build_object('requested',true,'request_id',v_request_id,
  'amount',p_amount,'currency','NGN','status','requested',
  'available_after_request',v_available-p_amount,
  'message','Your payout request has been recorded for administrator review. No bank transfer has been initiated.');
end;
$$;
revoke all on function public.timovo_request_driver_payout(numeric) from public,anon;
grant execute on function public.timovo_request_driver_payout(numeric) to authenticated;