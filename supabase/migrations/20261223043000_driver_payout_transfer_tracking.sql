create table if not exists public.driver_payout_transfers (
 id uuid primary key default gen_random_uuid(),
 reference text not null unique,
 purpose text not null check(purpose in ('cancellation_compensation','trip_earnings')),
 compensation_id uuid unique references public.driver_cancellation_compensations(id) on delete restrict,
 booking_id uuid references public.bookings(id) on delete restrict,
 driver_id uuid not null references public.drivers(id) on delete restrict,
 amount_kobo bigint not null check(amount_kobo>0),
 currency text not null default 'NGN' check(currency='NGN'),
 status text not null default 'prepared' check(status in ('prepared','pending','otp','success','failed','reversed')),
 provider text not null default 'paystack' check(provider='paystack'),
 provider_transfer_code text,
 failure_reason text,
 prepared_by uuid not null references public.admin_users(user_id),
 prepared_at timestamptz not null default now(),
 initiated_at timestamptz,
 verified_at timestamptz,
 updated_at timestamptz not null default now(),
 check((purpose='cancellation_compensation' and compensation_id is not null) or (purpose='trip_earnings' and compensation_id is null))
);
alter table public.driver_payout_transfers enable row level security;
revoke all on public.driver_payout_transfers from public,anon,authenticated;
grant select on public.driver_payout_transfers to authenticated;
create policy driver_reads_own_payout_transfers on public.driver_payout_transfers
 for select to authenticated using(driver_id=auth.uid());
create policy admin_reads_payout_transfers on public.driver_payout_transfers
 for select to authenticated using(exists(select 1 from public.admin_users a where a.user_id=auth.uid()));

create or replace function public.admin_prepare_cancellation_compensation_transfer(p_compensation_id uuid)
returns table(transfer_id uuid,transfer_reference text,amount_kobo bigint)
language plpgsql security definer set search_path=''
as $$
declare v_comp public.driver_cancellation_compensations%rowtype; v_id uuid; v_ref text; v_kobo bigint;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 select * into v_comp from public.driver_cancellation_compensations where id=p_compensation_id for update;
 if not found or v_comp.decision_status<>'approved' then raise exception 'Only approved, unpaid compensation can be prepared'; end if;
 if exists(select 1 from public.driver_payout_transfers t where t.compensation_id=p_compensation_id) then raise exception 'A transfer request already exists for this compensation'; end if;
 v_kobo:=round(v_comp.amount*100)::bigint;
 if v_kobo<=0 then raise exception 'Invalid compensation amount'; end if;
 v_ref:='tmv_comp_'||replace(gen_random_uuid()::text,'-','');
 insert into public.driver_payout_transfers(reference,purpose,compensation_id,booking_id,driver_id,amount_kobo,prepared_by)
 values(v_ref,'cancellation_compensation',v_comp.id,v_comp.booking_id,v_comp.driver_id,v_kobo,auth.uid())
 returning id into v_id;
 return query select v_id,v_ref,v_kobo;
end;$$;
revoke all on function public.admin_prepare_cancellation_compensation_transfer(uuid) from public,anon;
grant execute on function public.admin_prepare_cancellation_compensation_transfer(uuid) to authenticated;

create or replace function public.record_paystack_driver_transfer_event(
 p_reference text,p_status text,p_transfer_code text,p_verified_at timestamptz,p_failure_reason text default null
) returns void language plpgsql security definer set search_path=''
as $$
declare v_transfer public.driver_payout_transfers%rowtype;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Verified Paystack webhook required' using errcode='42501'; end if;
 if p_status not in ('pending','otp','success','failed','reversed') then raise exception 'Invalid transfer status'; end if;
 select * into v_transfer from public.driver_payout_transfers where reference=p_reference for update;
 if not found then raise exception 'Unknown transfer reference'; end if;
 if v_transfer.status in ('success','reversed') and p_status not in ('reversed') then return; end if;
 if p_status='success' and (p_verified_at is null or p_verified_at>now()+interval '5 minutes') then raise exception 'Verified success timestamp required'; end if;
 update public.driver_payout_transfers set status=p_status,provider_transfer_code=coalesce(nullif(p_transfer_code,''),provider_transfer_code),
 failure_reason=case when p_status='failed' then left(coalesce(p_failure_reason,'Transfer failed'),500) else null end,
 initiated_at=case when p_status in ('pending','otp','success','failed','reversed') then coalesce(initiated_at,now()) else initiated_at end,
 verified_at=case when p_status in ('success','failed','reversed') then coalesce(p_verified_at,now()) else verified_at end,
 updated_at=now() where id=v_transfer.id;
 if p_status='success' and v_transfer.purpose='cancellation_compensation' then
  perform public.record_verified_driver_cancellation_compensation(v_transfer.compensation_id,'paystack',p_reference,'success',p_verified_at);
 end if;
end;$$;
revoke all on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) from public,anon,authenticated;
grant execute on function public.record_paystack_driver_transfer_event(text,text,text,timestamptz,text) to service_role;