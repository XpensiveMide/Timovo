-- Paystack automated payout state machine. No live transfers are enabled by this migration.
alter table public.timovo_driver_payout_requests
 add column if not exists transfer_code text,
 add column if not exists transfer_failure_reason text,
 add column if not exists transfer_initiated_at timestamptz,
 add column if not exists transfer_completed_at timestamptz,
 add column if not exists transfer_attempt_count integer not null default 0
   check (transfer_attempt_count >= 0);
create index if not exists timovo_driver_payout_processing_idx
 on public.timovo_driver_payout_requests(status,transfer_initiated_at)
 where status in ('requested','processing');

create or replace function public.timovo_claim_driver_payouts(p_limit integer default 10)
returns table(
 request_id uuid,driver_id uuid,amount numeric,currency text,
 recipient_code text,provider_reference text,requested_at timestamptz
)
language plpgsql
security definer
set search_path=''
as $$
declare v_role text:=coalesce(auth.jwt()->>'role','');
begin
 if v_role<>'service_role' then
  raise exception 'Trusted payout worker required' using errcode='42501';
 end if;
 return query
 with candidates as (
  select p.id
  from public.timovo_driver_payout_requests p
  join public.timovo_driver_payout_recipients r on r.driver_id=p.driver_id
  join public.drivers d on d.id=p.driver_id and d.verification_status='approved'
  where p.status='requested'
  order by p.requested_at
  for update of p skip locked
  limit greatest(1,least(coalesce(p_limit,10),50))
 ), claimed as (
  update public.timovo_driver_payout_requests p
  set status='processing',
      recipient_code=r.recipient_code,
      provider_reference='tmv_'||replace(p.id::text,'-',''),
      transfer_initiated_at=now(),
      transfer_attempt_count=p.transfer_attempt_count+1
  from candidates c, public.timovo_driver_payout_recipients r
  where p.id=c.id and r.driver_id=p.driver_id
  returning p.id,p.driver_id,p.amount,p.currency,p.recipient_code,p.provider_reference,p.requested_at
 )
 select c.id,c.driver_id,c.amount,c.currency,c.recipient_code,c.provider_reference,c.requested_at
 from claimed c;
end;
$$;
revoke all on function public.timovo_claim_driver_payouts(integer) from public,anon,authenticated;
grant execute on function public.timovo_claim_driver_payouts(integer) to service_role;

create or replace function public.timovo_recover_stale_driver_payouts(p_age_minutes integer default 10,p_limit integer default 20)
returns table(
 request_id uuid,driver_id uuid,amount numeric,currency text,
 recipient_code text,provider_reference text,transfer_code text
)
language plpgsql
security definer
set search_path=''
as $$
declare v_role text:=coalesce(auth.jwt()->>'role','');
begin
 if v_role<>'service_role' then
  raise exception 'Trusted payout worker required' using errcode='42501';
 end if;
 return query
 select p.id,p.driver_id,p.amount,p.currency,p.recipient_code,p.provider_reference,p.transfer_code
 from public.timovo_driver_payout_requests p
 where p.status='processing'
   and p.transfer_initiated_at < now()-make_interval(mins=>greatest(1,least(coalesce(p_age_minutes,10),1440)))
   and p.provider_reference is not null
 order by p.transfer_initiated_at
 limit greatest(1,least(coalesce(p_limit,20),100));
end;
$$;
revoke all on function public.timovo_recover_stale_driver_payouts(integer,integer) from public,anon,authenticated;
grant execute on function public.timovo_recover_stale_driver_payouts(integer,integer) to service_role;

comment on column public.timovo_driver_payout_requests.provider_reference is
 'Deterministic unique Paystack transfer reference assigned before external transfer call; reused for safe recovery.';
