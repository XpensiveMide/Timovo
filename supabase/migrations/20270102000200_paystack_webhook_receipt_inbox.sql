-- Durable, service-role-only Paystack webhook receipt inbox.
begin;
create schema if not exists private;
create table if not exists private.paystack_webhook_events (
 id uuid primary key default gen_random_uuid(),
 idempotency_key text not null unique check(length(idempotency_key) between 16 and 512),
 event_name text not null check(length(event_name) between 1 and 100),
 resource_reference text not null check(length(resource_reference) between 1 and 512),
 payload_sha256 text not null check(payload_sha256 ~ '^[a-f0-9]{64}$'),
 status text not null default 'processing' check(status in ('processing','completed','failed')),
 lease_token uuid not null default gen_random_uuid(),
 lease_until timestamptz not null default(clock_timestamp()+interval '2 minutes'),
 attempts integer not null default 1 check(attempts>0),
 received_at timestamptz not null default clock_timestamp(),
 completed_at timestamptz,
 last_error text,
 constraint paystack_webhook_completed_timestamp_check
   check((status='completed')=(completed_at is not null))
);
create index if not exists paystack_webhook_events_recovery_idx
 on private.paystack_webhook_events(status,lease_until) where status<>'completed';
alter table private.paystack_webhook_events enable row level security;
revoke all on table private.paystack_webhook_events from public,anon,authenticated,service_role;

create or replace function public.claim_paystack_webhook_event(
 p_idempotency_key text,p_event_name text,p_resource_reference text,
 p_payload_sha256 text,p_lease_seconds integer default 120
) returns table(claim_status text,claim_token uuid)
language plpgsql security definer set search_path=''
as $function$
declare v_row private.paystack_webhook_events%rowtype;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Service role required' using errcode='42501'; end if;
 if nullif(btrim(p_idempotency_key),'') is null or length(p_idempotency_key)>512
  or nullif(btrim(p_event_name),'') is null or length(p_event_name)>100
  or nullif(btrim(p_resource_reference),'') is null or length(p_resource_reference)>512
  or p_payload_sha256 is null or p_payload_sha256 !~ '^[a-f0-9]{64}$'
  or p_lease_seconds is null or p_lease_seconds<30 or p_lease_seconds>900 then
  raise exception 'Invalid Paystack webhook receipt';
 end if;
 insert into private.paystack_webhook_events(
  idempotency_key,event_name,resource_reference,payload_sha256,status,
  lease_token,lease_until,attempts,received_at
 ) values(
  p_idempotency_key,p_event_name,p_resource_reference,p_payload_sha256,'processing',
  gen_random_uuid(),clock_timestamp()+make_interval(secs=>p_lease_seconds),1,clock_timestamp()
 )
 on conflict(idempotency_key) do update set
  status='processing',lease_token=gen_random_uuid(),
  lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds),
  attempts=private.paystack_webhook_events.attempts+1,completed_at=null,last_error=null
 where private.paystack_webhook_events.payload_sha256=excluded.payload_sha256
  and private.paystack_webhook_events.event_name=excluded.event_name
  and private.paystack_webhook_events.resource_reference=excluded.resource_reference
  and (private.paystack_webhook_events.status='failed'
   or (private.paystack_webhook_events.status='processing'
    and private.paystack_webhook_events.lease_until<=clock_timestamp()))
 returning * into v_row;
 if found then return query select 'claimed'::text,v_row.lease_token; return; end if;
 select * into v_row from private.paystack_webhook_events e where e.idempotency_key=p_idempotency_key;
 if not found then raise exception 'Paystack webhook receipt claim could not be established'; end if;
 if v_row.payload_sha256<>p_payload_sha256 or v_row.event_name<>p_event_name
  or v_row.resource_reference<>p_resource_reference then
  raise exception 'Conflicting Paystack payload for an existing event identity';
 end if;
 if v_row.status='completed' then return query select 'completed'::text,null::uuid;
 elsif v_row.status='processing' and v_row.lease_until>clock_timestamp() then
  return query select 'busy'::text,null::uuid;
 else raise exception 'Paystack webhook receipt is not claimable';
 end if;
end;$function$;

create or replace function public.complete_paystack_webhook_event(
 p_idempotency_key text,p_payload_sha256 text,p_claim_token uuid
) returns boolean language plpgsql security definer set search_path=''
as $function$
declare v_count integer;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Service role required' using errcode='42501'; end if;
 update private.paystack_webhook_events set status='completed',completed_at=clock_timestamp(),
  lease_until=clock_timestamp(),last_error=null
 where idempotency_key=p_idempotency_key and payload_sha256=p_payload_sha256
  and lease_token=p_claim_token and status='processing';
 get diagnostics v_count=row_count; return v_count=1;
end;$function$;

create or replace function public.fail_paystack_webhook_event(
 p_idempotency_key text,p_payload_sha256 text,p_claim_token uuid,p_error text
) returns boolean language plpgsql security definer set search_path=''
as $function$
declare v_count integer;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Service role required' using errcode='42501'; end if;
 update private.paystack_webhook_events set status='failed',lease_until=clock_timestamp(),
  last_error=left(coalesce(nullif(btrim(p_error),''),'Webhook processing failed'),500)
 where idempotency_key=p_idempotency_key and payload_sha256=p_payload_sha256
  and lease_token=p_claim_token and status='processing';
 get diagnostics v_count=row_count; return v_count=1;
end;$function$;

revoke all on function public.claim_paystack_webhook_event(text,text,text,text,integer) from public,anon,authenticated;
revoke all on function public.complete_paystack_webhook_event(text,text,uuid) from public,anon,authenticated;
revoke all on function public.fail_paystack_webhook_event(text,text,uuid,text) from public,anon,authenticated;
grant execute on function public.claim_paystack_webhook_event(text,text,text,text,integer) to service_role;
grant execute on function public.complete_paystack_webhook_event(text,text,uuid) to service_role;
grant execute on function public.fail_paystack_webhook_event(text,text,uuid,text) to service_role;
commit;
