-- Atomically claim an OTP transfer before calling Paystack finalization.
-- An uncertain provider outcome stays locked for manual reconciliation.
create or replace function public.claim_driver_payout_otp_finalization(p_reference text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if coalesce(auth.role(),'') <> 'service_role' then
    raise exception 'Service role required for OTP finalization claim' using errcode='42501';
  end if;
  if nullif(btrim(p_reference),'') is null then
    return false;
  end if;

  update public.driver_payout_transfers
  set status='initiating',updated_at=pg_catalog.now()
  where reference=p_reference and status='otp';
  return found;
end;
$function$;

revoke all on function public.claim_driver_payout_otp_finalization(text) from public,anon,authenticated;
grant execute on function public.claim_driver_payout_otp_finalization(text) to service_role;
