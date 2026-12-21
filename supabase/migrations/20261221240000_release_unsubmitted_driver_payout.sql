-- Release a claimed payout only when no Paystack transfer has been submitted.
-- This is safe for provider-balance preflight failures and is atomic with its audit event.
create or replace function public.timovo_release_unsubmitted_driver_payout(
 p_request_id uuid,p_provider_reference text,p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_role text:=coalesce(auth.jwt()->>'role','');
 v_payout public.timovo_driver_payout_requests%rowtype;
 v_reason text:=left(coalesce(nullif(btrim(p_reason),''),'Transfer was not submitted to Paystack.'),300);
begin
 if v_role<>'service_role' then raise exception 'Trusted payout worker required' using errcode='42501'; end if;
 select * into v_payout from public.timovo_driver_payout_requests
 where id=p_request_id for update;
 if not found then raise exception 'Payout request not found'; end if;
 if v_payout.status='requested' and v_payout.provider_reference is null then
  return jsonb_build_object('released',true,'idempotent',true);
 end if;
 if v_payout.status<>'processing'
   or v_payout.provider_reference is distinct from p_provider_reference
   or v_payout.transfer_code is not null
   or v_payout.transfer_submitted_at is not null then
  raise exception 'Payout may already have been submitted; keep funds reserved for reconciliation';
 end if;
 update public.timovo_driver_payout_requests
 set status='requested',recipient_code=null,provider_reference=null,
  transfer_initiated_at=null,transfer_failure_reason=v_reason
 where id=v_payout.id;
 insert into public.timovo_driver_payout_audit
  (payout_request_id,action,from_status,to_status,provider_reference,event_key,details)
 values(v_payout.id,'reconciled','processing','requested',p_provider_reference,
  'payout:'||v_payout.id::text||':not_submitted:'||v_payout.transfer_attempt_count::text,
  jsonb_build_object('reason',v_reason,'transfer_submitted',false))
 on conflict(event_key) do nothing;
 return jsonb_build_object('released',true,'idempotent',false);
end;
$$;
revoke all on function public.timovo_release_unsubmitted_driver_payout(uuid,text,text) from public,anon,authenticated;
grant execute on function public.timovo_release_unsubmitted_driver_payout(uuid,text,text) to service_role;
