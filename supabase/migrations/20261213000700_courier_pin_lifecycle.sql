-- TIMOVO courier pickup/delivery PIN lifecycle.
-- The sender receives one-time codes; only the assigned driver can verify them.
-- PIN hashes remain private. A successful verification advances the job state.

begin;

alter table public.courier_delivery_secrets
  add column if not exists pickup_pin_issued_at timestamptz,
  add column if not exists delivery_pin_issued_at timestamptz;

create or replace function public.customer_issue_courier_pickup_pin(p_job_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sender_id uuid := auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
  v_pin text;
  v_bytes bytea;
  v_value bigint;
  v_expiry timestamptz := pg_catalog.now() + interval '20 minutes';
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.sender_id is distinct from v_sender_id
    or v_job.assigned_driver_id is null
    or v_job.status not in ('assigned','pickup_arrived') then
    raise exception 'Pickup PIN is available only for your assigned courier job';
  end if;

  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if found and v_secret.pickup_verified_at is not null then
    raise exception 'Parcel pickup has already been verified';
  end if;
  if found and v_secret.locked_until is not null and v_secret.locked_until > pg_catalog.now() then
    raise exception 'Courier PIN is temporarily locked';
  end if;
  if found and v_secret.pickup_pin_issued_at > pg_catalog.now() - interval '30 seconds' then
    raise exception 'Wait 30 seconds before replacing the pickup PIN';
  end if;

  v_bytes := extensions.gen_random_bytes(4);
  v_value := (pg_catalog.get_byte(v_bytes,0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes,1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes,2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes,3)::bigint;
  v_pin := pg_catalog.lpad((100000 + (v_value % 900000)::integer)::text,6,'0');

  insert into public.courier_delivery_secrets(
    job_id,pickup_pin_hash,pickup_pin_issued_at,pickup_pin_expires_at,
    pickup_verified_at,pickup_attempt_count,locked_until,updated_at
  ) values (
    p_job_id,extensions.crypt(v_pin,extensions.gen_salt('bf')),
    pg_catalog.now(),v_expiry,null,0,null,pg_catalog.now()
  )
  on conflict(job_id) do update set
    pickup_pin_hash=excluded.pickup_pin_hash,
    pickup_pin_issued_at=excluded.pickup_pin_issued_at,
    pickup_pin_expires_at=excluded.pickup_pin_expires_at,
    pickup_verified_at=null,pickup_attempt_count=0,
    locked_until=null,updated_at=pg_catalog.now();

  return pg_catalog.jsonb_build_object('job_id',p_job_id,'pickup_pin',v_pin,'expires_at',v_expiry);
end;
$function$;

create or replace function public.customer_issue_courier_delivery_pin(p_job_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_sender_id uuid := auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
  v_pin text;
  v_bytes bytea;
  v_value bigint;
  v_expiry timestamptz := pg_catalog.now() + interval '12 hours';
begin
  if v_sender_id is null then raise exception 'Sign in as the sender'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.sender_id is distinct from v_sender_id
    or v_job.assigned_driver_id is null
    or v_job.status not in ('assigned','pickup_arrived','picked_up','in_transit','delivery_arrived') then
    raise exception 'Delivery PIN is available only for your assigned courier job';
  end if;

  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if found and v_secret.delivery_verified_at is not null then
    raise exception 'Delivery has already been verified';
  end if;
  if found and v_secret.locked_until is not null and v_secret.locked_until > pg_catalog.now() then
    raise exception 'Courier PIN is temporarily locked';
  end if;
  if found and v_secret.delivery_pin_issued_at > pg_catalog.now() - interval '30 seconds' then
    raise exception 'Wait 30 seconds before replacing the delivery PIN';
  end if;

  v_bytes := extensions.gen_random_bytes(4);
  v_value := (pg_catalog.get_byte(v_bytes,0)::bigint * 16777216)
    + (pg_catalog.get_byte(v_bytes,1)::bigint * 65536)
    + (pg_catalog.get_byte(v_bytes,2)::bigint * 256)
    + pg_catalog.get_byte(v_bytes,3)::bigint;
  v_pin := pg_catalog.lpad((100000 + (v_value % 900000)::integer)::text,6,'0');

  insert into public.courier_delivery_secrets(
    job_id,delivery_pin_hash,delivery_pin_issued_at,delivery_pin_expires_at,
    delivery_verified_at,delivery_attempt_count,locked_until,updated_at
  ) values (
    p_job_id,extensions.crypt(v_pin,extensions.gen_salt('bf')),
    pg_catalog.now(),v_expiry,null,0,null,pg_catalog.now()
  )
  on conflict(job_id) do update set
    delivery_pin_hash=excluded.delivery_pin_hash,
    delivery_pin_issued_at=excluded.delivery_pin_issued_at,
    delivery_pin_expires_at=excluded.delivery_pin_expires_at,
    delivery_verified_at=null,delivery_attempt_count=0,
    locked_until=null,updated_at=pg_catalog.now();

  return pg_catalog.jsonb_build_object('job_id',p_job_id,'delivery_pin',v_pin,'expires_at',v_expiry);
end;
$function$;

create or replace function public.driver_update_courier_status(p_job_id uuid,p_next_status text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_job public.courier_jobs%rowtype;
  v_event text;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned courier driver'; end if;
  if p_next_status not in ('pickup_arrived','in_transit','delivery_arrived') then
    raise exception 'Invalid courier status update';
  end if;

  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_driver_id then
    raise exception 'This courier job is not assigned to your account';
  end if;

  if p_next_status='pickup_arrived' and v_job.status is distinct from 'assigned' then
    raise exception 'Only an assigned job can be marked as pickup arrival';
  elsif p_next_status='in_transit' and v_job.status is distinct from 'picked_up' then
    raise exception 'Verify pickup before starting courier transit';
  elsif p_next_status='delivery_arrived' and v_job.status is distinct from 'in_transit' then
    raise exception 'The parcel must be in transit before delivery arrival';
  end if;

  update public.courier_jobs
  set status=p_next_status,
      pickup_arrived_at=case when p_next_status='pickup_arrived' then pg_catalog.now() else pickup_arrived_at end,
      updated_at=pg_catalog.now()
  where id=p_job_id;

  v_event := p_next_status;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(p_job_id,v_driver_id,v_event,case p_next_status
    when 'pickup_arrived' then 'Driver arrived at pickup.'
    when 'in_transit' then 'Parcel is in transit.'
    else 'Driver arrived at delivery location.' end);

  return pg_catalog.jsonb_build_object('job_id',p_job_id,'status',p_next_status);
end;
$function$;

create or replace function public.driver_verify_courier_pickup_pin(p_job_id uuid,p_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver'; end if;
  if p_pin is null or p_pin !~ '^[0-9]{6}$' then
    return pg_catalog.jsonb_build_object('verified',false,'message','Enter the six-digit pickup PIN');
  end if;

  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_driver_id
    or v_job.status is distinct from 'pickup_arrived' then
    raise exception 'Only the assigned driver at pickup can verify this PIN';
  end if;

  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if not found or v_secret.pickup_pin_hash is null then
    return pg_catalog.jsonb_build_object('verified',false,'message','The sender has not issued a pickup PIN');
  end if;
  if v_secret.pickup_verified_at is not null then
    return pg_catalog.jsonb_build_object('verified',true,'message','Pickup already verified');
  end if;
  if v_secret.locked_until is not null and v_secret.locked_until > pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Too many attempts. Wait for the lockout to end.');
  end if;
  if v_secret.pickup_pin_expires_at <= pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Pickup PIN expired. Ask the sender to issue a new one.');
  end if;

  if extensions.crypt(p_pin,v_secret.pickup_pin_hash) <> v_secret.pickup_pin_hash then
    update public.courier_delivery_secrets
    set pickup_attempt_count=least(pickup_attempt_count+1,5),
        locked_until=case when pickup_attempt_count+1>=5 then pg_catalog.now()+interval '15 minutes' else locked_until end,
        updated_at=pg_catalog.now()
    where job_id=p_job_id;
    return pg_catalog.jsonb_build_object('verified',false,'attempts_remaining',greatest(4-v_secret.pickup_attempt_count,0),'message','Pickup PIN is incorrect');
  end if;

  update public.courier_delivery_secrets
  set pickup_verified_at=pg_catalog.now(),updated_at=pg_catalog.now()
  where job_id=p_job_id;
  update public.courier_jobs
  set status='picked_up',picked_up_at=pg_catalog.now(),updated_at=pg_catalog.now()
  where id=p_job_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(p_job_id,v_driver_id,'pickup_pin_verified','Pickup PIN verified; parcel collected.');

  return pg_catalog.jsonb_build_object('verified',true,'message','Pickup verified; parcel collected');
end;
$function$;

create or replace function public.driver_verify_courier_delivery_pin(p_job_id uuid,p_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_job public.courier_jobs%rowtype;
  v_secret public.courier_delivery_secrets%rowtype;
begin
  if v_driver_id is null then raise exception 'Sign in as the assigned driver'; end if;
  if p_pin is null or p_pin !~ '^[0-9]{6}$' then
    return pg_catalog.jsonb_build_object('verified',false,'message','Enter the six-digit delivery PIN');
  end if;

  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_driver_id
    or v_job.status is distinct from 'delivery_arrived' then
    raise exception 'Only the assigned driver at delivery can verify this PIN';
  end if;

  select * into v_secret from public.courier_delivery_secrets where job_id=p_job_id for update;
  if not found or v_secret.delivery_pin_hash is null then
    return pg_catalog.jsonb_build_object('verified',false,'message','The sender has not issued a delivery PIN');
  end if;
  if v_secret.delivery_verified_at is not null then
    return pg_catalog.jsonb_build_object('verified',true,'message','Delivery already verified');
  end if;
  if v_secret.locked_until is not null and v_secret.locked_until > pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Too many attempts. Wait for the lockout to end.');
  end if;
  if v_secret.delivery_pin_expires_at <= pg_catalog.now() then
    return pg_catalog.jsonb_build_object('verified',false,'message','Delivery PIN expired. Ask the sender to issue a new one.');
  end if;

  if extensions.crypt(p_pin,v_secret.delivery_pin_hash) <> v_secret.delivery_pin_hash then
    update public.courier_delivery_secrets
    set delivery_attempt_count=least(delivery_attempt_count+1,5),
        locked_until=case when delivery_attempt_count+1>=5 then pg_catalog.now()+interval '15 minutes' else locked_until end,
        updated_at=pg_catalog.now()
    where job_id=p_job_id;
    return pg_catalog.jsonb_build_object('verified',false,'attempts_remaining',greatest(4-v_secret.delivery_attempt_count,0),'message','Delivery PIN is incorrect');
  end if;

  update public.courier_delivery_secrets
  set delivery_verified_at=pg_catalog.now(),updated_at=pg_catalog.now()
  where job_id=p_job_id;
  update public.courier_jobs
  set status='delivered',delivered_at=pg_catalog.now(),updated_at=pg_catalog.now()
  where id=p_job_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
  values(p_job_id,v_driver_id,'delivery_pin_verified','Delivery PIN verified; parcel delivered.');

  return pg_catalog.jsonb_build_object('verified',true,'message','Delivery verified');
end;
$function$;

revoke all on function public.customer_issue_courier_pickup_pin(uuid) from public,anon;
revoke all on function public.customer_issue_courier_delivery_pin(uuid) from public,anon;
revoke all on function public.driver_update_courier_status(uuid,text) from public,anon;
revoke all on function public.driver_verify_courier_pickup_pin(uuid,text) from public,anon;
revoke all on function public.driver_verify_courier_delivery_pin(uuid,text) from public,anon;
grant execute on function public.customer_issue_courier_pickup_pin(uuid) to authenticated;
grant execute on function public.customer_issue_courier_delivery_pin(uuid) to authenticated;
grant execute on function public.driver_update_courier_status(uuid,text) to authenticated;
grant execute on function public.driver_verify_courier_pickup_pin(uuid,text) to authenticated;
grant execute on function public.driver_verify_courier_delivery_pin(uuid,text) to authenticated;

comment on function public.customer_issue_courier_pickup_pin(uuid) is
  'Issues a 6-digit, 20-minute pickup PIN to the sender after driver assignment.';
comment on function public.customer_issue_courier_delivery_pin(uuid) is
  'Issues a 6-digit, 12-hour delivery PIN to the sender for sharing with the recipient.';
comment on function public.driver_verify_courier_pickup_pin(uuid,text) is
  'Assigned driver verifies the pickup PIN; success advances job to picked_up.';
comment on function public.driver_verify_courier_delivery_pin(uuid,text) is
  'Assigned driver verifies recipient delivery PIN; success marks job delivered.';

commit;
