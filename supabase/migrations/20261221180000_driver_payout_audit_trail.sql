-- TIMOVO immutable payout audit trail.
-- Records every request/review/transfer lifecycle event without storing bank details.
create table if not exists public.timovo_driver_payout_audit (
 id uuid primary key default gen_random_uuid(),
 payout_request_id uuid not null references public.timovo_driver_payout_requests(id) on delete restrict,
 actor_user_id uuid references auth.users(id) on delete set null,
 action text not null check (action in ('requested','approved','rejected','transfer_created','transfer_succeeded','transfer_failed','cancelled','reconciled')),
 from_status text,
 to_status text,
 provider_reference text,
 event_key text not null unique,
 details jsonb not null default '{}'::jsonb check (jsonb_typeof(details)='object'),
 created_at timestamptz not null default now()
);
create index if not exists timovo_driver_payout_audit_request_created_idx
 on public.timovo_driver_payout_audit(payout_request_id,created_at desc);
alter table public.timovo_driver_payout_audit enable row level security;
revoke all on public.timovo_driver_payout_audit from public,anon,authenticated;
comment on table public.timovo_driver_payout_audit is
 'Append-only, private audit trail for driver payout lifecycle. Never store bank account numbers, credentials, or sensitive payment data.';

-- Replace request RPC to atomically record the request and its audit event.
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
 v_event_key text;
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
 v_event_key:='payout:'||v_request_id::text||':requested';
 insert into public.timovo_driver_payout_audit
 (payout_request_id,actor_user_id,action,from_status,to_status,event_key,details)
 values(v_request_id,v_driver,'requested',null,'requested',v_event_key,
  jsonb_build_object('amount',p_amount,'currency','NGN'));
 return jsonb_build_object('requested',true,'request_id',v_request_id,
  'amount',p_amount,'currency','NGN','status','requested',
  'available_after_request',v_available-p_amount,
  'message','Your payout request has been recorded. Automatic transfer processing is not yet enabled.');
end;
$$;

-- Retain exceptional MFA-gated admin review, and record every decision atomically.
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
 v_event_key text;
begin
 if v_admin is null or coalesce(auth.jwt()->>'aal','')<>'aal2'
   or not exists(select 1 from public.admin_users a where a.user_id=v_admin) then
  raise exception 'Administrator MFA verification is required' using errcode='42501';
 end if;
 if p_decision not in ('approved','rejected') then raise exception 'Choose approve or reject'; end if;
 if p_note is not null and char_length(p_note)>500 then raise exception 'Review note is too long'; end if;
 select * into v_request from public.timovo_driver_payout_requests
 where id=p_request_id for update;
 if not found then raise exception 'Payout request not found'; end if;
 if v_request.status<>'requested' then raise exception 'Only new payout requests can be reviewed'; end if;
 if p_decision='approved' then
  update public.timovo_driver_payout_requests
  set status='approved',admin_note=nullif(btrim(p_note),'')
  where id=p_request_id;
 else
  update public.timovo_driver_payout_requests
  set status='rejected',admin_note=coalesce(nullif(btrim(p_note),''),'Rejected by administrator'),
      processed_at=now()
  where id=p_request_id;
 end if;
 v_event_key:='payout:'||p_request_id::text||':'||p_decision;
 insert into public.timovo_driver_payout_audit
 (payout_request_id,actor_user_id,action,from_status,to_status,event_key,details)
 values(p_request_id,v_admin,p_decision,'requested',p_decision,v_event_key,
  jsonb_build_object('admin_note',nullif(btrim(p_note),'')));
 return jsonb_build_object('reviewed',true,'request_id',p_request_id,'status',p_decision);
end;
$$;

-- Drivers can inspect only their own payout events. Administrators require MFA.
create or replace function public.timovo_get_my_payout_audit(p_limit integer default 30)
returns jsonb
language plpgsql
security definer
stable
set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_rows jsonb;
begin
 if v_user is null then raise exception 'Authentication required' using errcode='42501'; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'request_id',a.payout_request_id,'action',a.action,'from_status',a.from_status,
  'to_status',a.to_status,'amount',p.amount,'currency',p.currency,
  'provider_reference',a.provider_reference,'details',a.details,'created_at',a.created_at
 ) order by a.created_at desc),'[]'::jsonb)
 into v_rows
 from (
  select * from public.timovo_driver_payout_audit
  where payout_request_id in (
   select id from public.timovo_driver_payout_requests where driver_id=v_user
  )
  order by created_at desc limit greatest(1,least(coalesce(p_limit,30),100))
 ) a
 join public.timovo_driver_payout_requests p on p.id=a.payout_request_id;
 return v_rows;
end;
$$;

revoke all on function public.timovo_request_driver_payout(numeric) from public,anon;
grant execute on function public.timovo_request_driver_payout(numeric) to authenticated;
revoke all on function public.timovo_admin_review_payout_request(uuid,text,text) from public,anon,authenticated;
grant execute on function public.timovo_admin_review_payout_request(uuid,text,text) to authenticated;
revoke all on function public.timovo_get_my_payout_audit(integer) from public,anon,authenticated;
grant execute on function public.timovo_get_my_payout_audit(integer) to authenticated;
