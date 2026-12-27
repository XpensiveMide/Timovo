-- Atomically claim an OTP-awaiting driver transfer before calling Paystack.
-- A timeout leaves the transfer locked in "initiating" for manual reconciliation.
create or replace function public.claim_driver_payout_otp_finalization(p_reference text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_claimed boolean := false;
begin
  if coalesce(auth.role(),'') <> 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  if nullif(btrim(p_reference),'') is null then
    raise exception 'Transfer reference required';
  end if;

  update public.driver_payout_transfers
  set status='initiating', updated_at=now()
  where reference=p_reference
    and status='otp'
  returning true into v_claimed;

  return coalesce(v_claimed,false);
end;
$function$;

revoke all on function public.claim_driver_payout_otp_finalization(text) from public,anon,authenticated;
grant execute on function public.claim_driver_payout_otp_finalization(text) to service_role;
