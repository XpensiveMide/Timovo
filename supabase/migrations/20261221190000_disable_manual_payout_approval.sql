-- Remove administrator approval as a normal payout path.
-- Administrators may only reject a request for a documented exception; ordinary
-- withdrawals will be processed by the trusted automated payout worker when enabled.
create or replace function public.timovo_admin_review_payout_request(
 p_request_id uuid,p_decision text,p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare
 v_admin uuid:=auth.uid();
 v_request public.timovo_driver_payout_requests%rowtype;
begin
 if v_admin is null or coalesce(auth.jwt()->>'aal','')<>'aal2'
   or not exists(select 1 from public.admin_users a where a.user_id=v_admin) then
  raise exception 'Administrator MFA verification is required' using errcode='42501';
 end if;
 if p_decision is distinct from 'rejected' then
  raise exception 'Administrator approval is disabled. Eligible payouts are intended for automatic processing.';
 end if;
 if p_note is null or char_length(btrim(p_note))<10 or char_length(p_note)>500 then
  raise exception 'A documented exception reason of 10 to 500 characters is required';
 end if;
 select * into v_request from public.timovo_driver_payout_requests
 where id=p_request_id for update;
 if not found then raise exception 'Payout request not found'; end if;
 if v_request.status not in ('requested','approved') then
  raise exception 'Only an unprocessed payout request can be rejected';
 end if;
 update public.timovo_driver_payout_requests
 set status='rejected',admin_note=btrim(p_note),processed_at=now()
 where id=p_request_id;
 insert into public.timovo_driver_payout_audit
 (payout_request_id,actor_user_id,action,from_status,to_status,event_key,details)
 values(p_request_id,v_admin,'rejected',v_request.status,'rejected',
  'payout:'||p_request_id::text||':rejected',
  jsonb_build_object('exception_reason',btrim(p_note)));
 return jsonb_build_object('reviewed',true,'request_id',p_request_id,
  'status','rejected','automatic_approval_disabled',true);
end;
$$;
revoke all on function public.timovo_admin_review_payout_request(uuid,text,text) from public,anon,authenticated;
grant execute on function public.timovo_admin_review_payout_request(uuid,text,text) to authenticated;
