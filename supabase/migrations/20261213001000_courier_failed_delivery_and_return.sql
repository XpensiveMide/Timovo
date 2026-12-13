-- Failed-delivery handling and sender-authorized return with a separate return PIN.
begin;

alter table public.courier_delivery_secrets
  add column if not exists return_pin_hash text,
  add column if not exists return_pin_issued_at timestamptz,
  add column if not exists return_pin_expires_at timestamptz,
  add column if not exists return_verified_at timestamptz,
  add column if not exists return_attempt_count integer not null default 0
    check (return_attempt_count between 0 and 5);

create or replace function public.driver_report_courier_delivery_failure(
  p_job_id uuid,p_reason text
)
returns void
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_reason text:=pg_catalog.btrim(coalesce(p_reason,''));
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver'; end if;
  if pg_catalog.length(v_reason) not between 5 and 1000 then
    raise exception 'Explain why delivery could not be completed';
  end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_driver_id
    or v_job.status is distinct from 'delivery_arrived' then
    raise exception 'Only the assigned driver at the delivery location can report a failed delivery';
  end if;
  update public.courier_jobs
    set status='delivery_failed',failed_at=pg_catalog.now(),
        failure_reason=v_reason,updated_at=pg_catalog.now()
    where id=p_job_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
    values(p_job_id,v_driver_id,'delivery_failed',pg_catalog.left(v_reason,500));
end;
$function$;

create or replace function public.customer_request_courier_return(
  p_job_id uuid,p_return_note text default null
)
returns void
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_sender_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.sender_id is distinct from v_sender_id
    or v_job.status is distinct from 'delivery_failed' then
    raise exception 'Only the sender can request a return after a failed delivery';
  end if;
  update public.courier_jobs set status='returning',updated_at=pg_catalog.now()
    where id=p_job_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
    values(p_job_id,v_sender_id,'return_started',
      nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_return_note,'')),500),''));
end;
$function$;

create or replace function public.customer_issue_courier_return_pin(p_job_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_sender_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
  v_pin text;
  v_bytes bytea;
  v_value bigint;
  v_expiry timestamptz:=pg_catalog.now()+interval '12 hours';
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.sender_id is distinct from v_sender_id
    or v_job.status is distinct from 'returning'
    or v_job.assigned_driver_id is null then
    raise exception 'Return PIN is available only for your active return request';
  end if;
  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if not found then
    insert into public.courier_delivery_secrets(job_id) values(p_job_id);
    select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  end if;
  if v_secret.return_verified_at is not null then raise exception 'Return has already been verified'; end if;
  if v_secret.locked_until is not null and v_secret.locked_until>pg_catalog.now() then
    raise exception 'Courier PIN is temporarily locked';
  end if;
  if v_secret.return_pin_issued_at>pg_catalog.now()-interval '30 seconds' then
    raise exception 'Wait 30 seconds before replacing the return PIN';
  end if;
  v_bytes:=extensions.gen_random_bytes(4);
  v_value:=(pg_catalog.get_byte(v_bytes,0)::bigint*16777216)
    +(pg_catalog.get_byte(v_bytes,1)::bigint*65536)
    +(pg_catalog.get_byte(v_bytes,2)::bigint*256)
    +pg_catalog.get_byte(v_bytes,3)::bigint;
  v_pin:=pg_catalog.lpad((100000+(v_value%900000)::integer)::text,6,'0');
  update public.courier_delivery_secrets set
    return_pin_hash=extensions.crypt(v_pin,extensions.gen_salt('bf')),
    return_pin_issued_at=pg_catalog.now(),return_pin_expires_at=v_expiry,
    return_verified_at=null,return_attempt_count=0,locked_until=null,updated_at=pg_catalog.now()
    where job_id=p_job_id;
  return pg_catalog.jsonb_build_object('job_id',p_job_id,'return_pin',v_pin,'expires_at',v_expiry);
end;
$function$;

create or replace function public.driver_verify_courier_return_pin(p_job_id uuid,p_pin text)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver'; end if;
  if p_pin is null or p_pin !~ '^[0-9]{6}$' then
    return pg_catalog.jsonb_build_object('verified',false,'message','Enter the six-digit return PIN');
  end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_driver_id
    or v_job.status is distinct from 'returning' then
    raise exception 'Only the assigned driver on an active return can verify this PIN';
  end if;
  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if not found or v_secret.return_pin_hash is null then
    return pg_catalog.jsonb_build_object('verified',false,'message','The sender has not issued a return PIN');
  end if;
  if v_secret.return_verified_at is not null then
    return pg_catalog.jsonb_build_object('verified',true,'message','Return already verified');
  end if;
  if v_secret.locked_until is not null and v_secret.locked_until>pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Too many attempts. Wait for the lockout to end.');
  end if;
  if v_secret.return_pin_expires_at<=pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Return PIN expired. Ask the sender to issue a new one.');
  end if;
  if extensions.crypt(p_pin,v_secret.return_pin_hash)<>v_secret.return_pin_hash then
    update public.courier_delivery_secrets
      set return_attempt_count=least(return_attempt_count+1,5),
        locked_until=case when return_attempt_count+1>=5 then pg_catalog.now()+interval '15 minutes' else locked_until end,
        updated_at=pg_catalog.now()
      where job_id=p_job_id;
    return pg_catalog.jsonb_build_object('verified',false,'attempts_remaining',greatest(4-v_secret.return_attempt_count,0),'message','Return PIN is incorrect');
  end if;
  update public.courier_delivery_secrets set return_verified_at=pg_catalog.now(),updated_at=pg_catalog.now()
    where job_id=p_job_id;
  update public.courier_jobs set status='returned',updated_at=pg_catalog.now() where id=p_job_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
    values(p_job_id,v_driver_id,'returned','Return PIN verified; parcel returned to sender.');
  return pg_catalog.jsonb_build_object('verified',true,'message','Return verified; parcel returned to sender');
end;
$function$;

revoke all on function public.driver_report_courier_delivery_failure(uuid,text) from public,anon;
revoke all on function public.customer_request_courier_return(uuid,text) from public,anon;
revoke all on function public.customer_issue_courier_return_pin(uuid) from public,anon;
revoke all on function public.driver_verify_courier_return_pin(uuid,text) from public,anon;
grant execute on function public.driver_report_courier_delivery_failure(uuid,text) to authenticated;
grant execute on function public.customer_request_courier_return(uuid,text) to authenticated;
grant execute on function public.customer_issue_courier_return_pin(uuid) to authenticated;
grant execute on function public.driver_verify_courier_return_pin(uuid,text) to authenticated;

commit;
