-- Apply Paystack refund webhook state transitions under a row lock.
-- Only the verified webhook's service-role client may call this function.
create or replace function public.apply_verified_paystack_refund_event(
  p_request_id uuid,
  p_status text,
  p_provider_status text,
  p_provider_refund_id text default null,
  p_provider_refund_reference text default null,
  p_processed_at timestamptz default null
) returns text
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_request public.trip_refund_requests%rowtype;
  v_allowed text[];
begin
  if coalesce(auth.role(),'') <> 'service_role' then
    raise exception 'Verified Paystack webhook required' using errcode='42501';
  end if;
  if p_status not in ('pending','processing','needs_attention','failed','processed') then
    raise exception 'Invalid Paystack refund status';
  end if;
  if p_provider_status is null or length(p_provider_status)>100 then
    raise exception 'Invalid provider refund status';
  end if;
  if p_provider_refund_id is not null and length(p_provider_refund_id)>180 then
    raise exception 'Invalid provider refund ID';
  end if;
  if p_provider_refund_reference is not null and length(p_provider_refund_reference)>180 then
    raise exception 'Invalid provider refund reference';
  end if;
  select * into v_request
  from public.trip_refund_requests
  where id=p_request_id
  for update;
  if not found then raise exception 'Refund request not found'; end if;
  if v_request.status='processed' then return 'unchanged'; end if;

  v_allowed := case v_request.status
    when 'requested' then array['pending','processing','needs_attention','failed','processed']
    when 'approved' then array['pending','processing','needs_attention','failed','processed']
    when 'processing' then array['needs_attention','failed','processed']
    when 'pending' then array['processing','needs_attention','failed','processed']
    when 'needs_attention' then array['processing','failed','processed']
    when 'failed' then array['processed']
    else array[]::text[]
  end;
  if v_request.status=p_status then
    -- Idempotent duplicate event: enrich provider identifiers, never roll status back.
    update public.trip_refund_requests
    set provider_status=p_provider_status,
        provider_refund_id=coalesce(p_provider_refund_id,provider_refund_id),
        provider_refund_reference=coalesce(p_provider_refund_reference,provider_refund_reference),
        updated_at=now()
    where id=p_request_id;
    return 'unchanged';
  end if;
  if not (p_status=any(v_allowed)) then return 'stale'; end if;
  if p_status='processed' and p_processed_at is null then
    raise exception 'Processed refund timestamp required';
  end if;
  update public.trip_refund_requests
  set status=p_status,
      provider_status=p_provider_status,
      provider_refund_id=coalesce(p_provider_refund_id,provider_refund_id),
      provider_refund_reference=coalesce(p_provider_refund_reference,provider_refund_reference),
      processed_at=case when p_status='processed' then p_processed_at else processed_at end,
      updated_at=now()
  where id=p_request_id;
  return 'updated';
end;
$function$;

revoke all on function public.apply_verified_paystack_refund_event(uuid,text,text,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.apply_verified_paystack_refund_event(uuid,text,text,text,text,timestamptz) to service_role;
