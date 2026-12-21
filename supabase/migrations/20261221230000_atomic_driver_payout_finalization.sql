-- Atomically finalize payout state, driver ledger and audit trail in one DB transaction.
create or replace function public.timovo_finalize_driver_payout(
 p_request_id uuid,
 p_provider_reference text,
 p_result text,
 p_transfer_code text default null,
 p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_role text:=coalesce(auth.jwt()->>'role','');
 v_payout public.timovo_driver_payout_requests%rowtype;
 v_reason text:=left(coalesce(nullif(btrim(p_reason),''),'Paystack transfer status: '||p_result),300);
begin
 if v_role<>'service_role' then
  raise exception 'Trusted payout worker required' using errcode='42501';
 end if;
 if p_result is null or p_result not in ('success','failed','reversed') then raise exception 'Invalid transfer result'; end if;
 select * into v_payout from public.timovo_driver_payout_requests
 where id=p_request_id for update;
 if not found then raise exception 'Payout request not found'; end if;
 if v_payout.provider_reference is distinct from p_provider_reference then
  raise exception 'Provider reference mismatch';
 end if;

 if p_result='success' then
  if v_payout.status='paid' then
   return jsonb_build_object('finalized',true,'status','paid','idempotent',true);
  end if;
  if v_payout.status='failed' then
   -- A contradictory verified success must reserve the funds again. Do not
   -- debit or auto-settle here; move back to processing so the worker's
   -- deterministic-reference verification/manual reconciliation can resolve it.
   update public.timovo_driver_payout_requests set status='processing',
    transfer_failure_reason='Paystack reported success after a prior failed result; funds reserved for reconciliation',
    transfer_submitted_at=coalesce(transfer_submitted_at,now())
   where id=v_payout.id;
   insert into public.timovo_driver_payout_audit
    (payout_request_id,action,from_status,to_status,provider_reference,event_key,details)
   values(v_payout.id,'late_success_requires_reconciliation','failed','processing',p_provider_reference,
    'payout:'||v_payout.id::text||':late_success_reconciliation',
    jsonb_build_object('amount',v_payout.amount,'currency',v_payout.currency))
   on conflict(event_key) do nothing;
   return jsonb_build_object('finalized',false,'status','processing','manual_reconciliation',true);
  end if;
  if v_payout.status<>'processing' then
   raise exception 'Payout is not eligible for success finalization';
  end if;
  -- Success settlement is permitted only from the reserved processing state.
  insert into public.timovo_driver_earnings_ledger
   (driver_id,amount,entry_type,currency,idempotency_key,description)
  values(v_payout.driver_id,-abs(v_payout.amount),'payout_debit',v_payout.currency,
   'payout-transfer:'||v_payout.id::text||':debit',
   'Confirmed Paystack driver withdrawal '||p_provider_reference)
  on conflict(idempotency_key) do nothing;
  update public.timovo_driver_payout_requests set status='paid',
   transfer_code=coalesce(p_transfer_code,transfer_code),
   transfer_completed_at=now(),processed_at=now(),transfer_failure_reason=null
  where id=v_payout.id;
  insert into public.timovo_driver_payout_audit
   (payout_request_id,action,from_status,to_status,provider_reference,event_key,details)
  values(v_payout.id,'transfer_succeeded',v_payout.status,'paid',p_provider_reference,
   'payout:'||v_payout.id::text||':transfer_succeeded',
   jsonb_build_object('amount',v_payout.amount,'currency',v_payout.currency))
  on conflict(event_key) do nothing;
  return jsonb_build_object('finalized',true,'status','paid','idempotent',false);
 end if;

 if p_result='failed' then
  if v_payout.status='paid' then
   raise exception 'A paid transfer cannot be downgraded to failed';
  end if;
  if v_payout.status='failed' then
   return jsonb_build_object('finalized',true,'status','failed','idempotent',true);
  end if;
  if v_payout.status<>'processing' then raise exception 'Payout is not processing'; end if;
  update public.timovo_driver_payout_requests set status='failed',
   transfer_failure_reason=v_reason,processed_at=now()
  where id=v_payout.id;
  insert into public.timovo_driver_payout_audit
   (payout_request_id,action,from_status,to_status,provider_reference,event_key,details)
  values(v_payout.id,'transfer_failed',v_payout.status,'failed',p_provider_reference,
   'payout:'||v_payout.id::text||':transfer_failed',
   jsonb_build_object('reason',v_reason))
  on conflict(event_key) do nothing;
  return jsonb_build_object('finalized',true,'status','failed','idempotent',false);
 end if;

 -- A reversed transfer returns funds to the platform. Restore the driver's
 -- available balance exactly once if a payout debit had already been posted.
 if v_payout.status='paid' then
  insert into public.timovo_driver_earnings_ledger
   (driver_id,amount,entry_type,currency,idempotency_key,description)
  values(v_payout.driver_id,abs(v_payout.amount),'adjustment',v_payout.currency,
   'payout-transfer:'||v_payout.id::text||':reversal',
   'Reversed Paystack driver withdrawal '||p_provider_reference)
  on conflict(idempotency_key) do nothing;
 elsif v_payout.status not in ('processing','failed') then
  raise exception 'Payout is not eligible for reversal';
 end if;
 update public.timovo_driver_payout_requests set status='failed',
  transfer_failure_reason=v_reason,processed_at=now()
 where id=v_payout.id;
 insert into public.timovo_driver_payout_audit
  (payout_request_id,action,from_status,to_status,provider_reference,event_key,details)
 values(v_payout.id,'transfer_failed',v_payout.status,'failed',p_provider_reference,
  'payout:'||v_payout.id::text||':transfer_reversed',
  jsonb_build_object('reason',v_reason,'provider_status','reversed'))
 on conflict(event_key) do nothing;
 return jsonb_build_object('finalized',true,'status','failed','reversed',true);
end;
$$;
revoke all on function public.timovo_finalize_driver_payout(uuid,text,text,text,text) from public,anon,authenticated;
grant execute on function public.timovo_finalize_driver_payout(uuid,text,text,text,text) to service_role;
