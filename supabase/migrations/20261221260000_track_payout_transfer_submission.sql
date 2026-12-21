-- Distinguish a claimed payout from one whose external transfer request may have been sent.
alter table public.timovo_driver_payout_requests
 add column if not exists transfer_submitted_at timestamptz;

create or replace function public.timovo_mark_driver_payout_submitted(
 p_request_id uuid,p_provider_reference text
) returns boolean
language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.jwt()->>'role','')<>'service_role' then
  raise exception 'Trusted payout worker required' using errcode='42501';
 end if;
 update public.timovo_driver_payout_requests
 set transfer_submitted_at=now()
 where id=p_request_id and status='processing'
   and provider_reference=p_provider_reference
   and transfer_submitted_at is null;
 return found;
end;
$$;
revoke all on function public.timovo_mark_driver_payout_submitted(uuid,text) from public,anon,authenticated;
grant execute on function public.timovo_mark_driver_payout_submitted(uuid,text) to service_role;

create or replace function public.timovo_recover_stale_driver_payouts_v2(p_age_minutes integer default 10,p_limit integer default 20)
returns table(
 request_id uuid,driver_id uuid,amount numeric,currency text,
 recipient_code text,provider_reference text,transfer_code text,
 transfer_submitted_at timestamptz
)
language plpgsql security definer set search_path=''
as $$
declare v_role text:=coalesce(auth.jwt()->>'role','');
begin
 if v_role<>'service_role' then
  raise exception 'Trusted payout worker required' using errcode='42501';
 end if;
 return query
 select p.id,p.driver_id,p.amount,p.currency,p.recipient_code,p.provider_reference,p.transfer_code,p.transfer_submitted_at
 from public.timovo_driver_payout_requests p
 where p.status='processing'
   and p.transfer_initiated_at < now()-make_interval(mins=>greatest(1,least(coalesce(p_age_minutes,10),1440)))
   and p.provider_reference is not null
 order by p.transfer_initiated_at
 limit greatest(1,least(coalesce(p_limit,20),100));
end;
$$;
revoke all on function public.timovo_recover_stale_driver_payouts_v2(integer,integer) from public,anon,authenticated;
grant execute on function public.timovo_recover_stale_driver_payouts_v2(integer,integer) to service_role;
