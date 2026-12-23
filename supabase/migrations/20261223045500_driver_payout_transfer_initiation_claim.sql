alter table public.driver_payout_transfers drop constraint if exists driver_payout_transfers_status_check;
alter table public.driver_payout_transfers add constraint driver_payout_transfers_status_check
 check(status in ('prepared','initiating','pending','otp','success','failed','reversed','rejected'));
create or replace function public.admin_claim_driver_payout_transfer(p_transfer_id uuid)
returns table(transfer_reference text,amount_kobo bigint,driver_id uuid,purpose text,compensation_id uuid)
language plpgsql security definer set search_path=''
as $$
declare v public.driver_payout_transfers%rowtype;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 update public.driver_payout_transfers set status='initiating',initiated_at=now(),updated_at=now()
 where id=p_transfer_id and status='prepared' returning * into v;
 if not found then raise exception 'Transfer is not in prepared state; do not create a second transfer'; end if;
 return query select v.reference,v.amount_kobo,v.driver_id,v.purpose,v.compensation_id;
end;$$;
revoke all on function public.admin_claim_driver_payout_transfer(uuid) from public,anon;
grant execute on function public.admin_claim_driver_payout_transfer(uuid) to authenticated;
create or replace function public.record_paystack_driver_transfer_event(
 p_reference text,p_status text,p_transfer_code text,p_verified_at timestamptz,p_failure_reason text default null
) returns void language plpgsql security definer set search_path=''
as $$
declare v_transfer public.driver_payout_transfers%rowtype;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Verified Paystack webhook required' using errcode='42501'; end if;
 if p_status not in ('pending','otp','success','failed','reversed','rejected') then raise exception 'Invalid transfer status'; end if;
 select * into v_transfer from public.driver_payout_transfers where reference=p_reference for update;
 if not found then raise exception 'Unknown transfer reference'; end if;
 if v_transfer.status in ('success','reversed') and p_status not in ('reversed') then return; end if;
 if p_status in ('success','failed','reversed') and (p_verified_at is null or p_verified_at>now()+interval '5 minutes') then raise exception 'Verified transfer timestamp required'; end if;
 update public.driver_payout_transfers set status=p_status,provider_transfer_code=coalesce(nullif(p_transfer_code,''),provider_transfer_code),
 failure_reason=case when p_status in ('failed','rejected') then left(coalesce(p_failure_reason,'Transfer failed'),500) else null end,
 initiated_at=coalesce(initiated_at,now()),verified_at=case when p_status in ('success','failed','reversed','rejected') then coalesce(p_verified_at,now()) else verified_at end,
 updated_at=now() where id=v_transfer.id;
 if p_status='success' and v_transfer.purpose='cancellation_compensation' then
  perform public.record_verified_driver_cancellation_compensation(v_transfer.compensation_id,'paystack',p_reference,'success',p_verified_at);
 elsif p_status='reversed' and v_transfer.purpose='cancellation_compensation' then
  update public.driver_cancellation_compensations set decision_status='approved',provider=null,provider_reference=null,provider_status=null,paid_at=null
  where id=v_transfer.compensation_id and decision_status='paid' and provider_reference=p_reference;
 end if;
end;$$;
revoke all on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) from public,anon,authenticated;
grant execute on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) to service_role;