do $test$
declare
  v_claimed boolean;
  v_status text;
begin
  perform set_config('request.jwt.claim.role','service_role',true);
  v_claimed:=public.claim_driver_payout_otp_finalization('otp-claim-test-001');
  if v_claimed is distinct from true then raise exception 'First OTP claim should succeed'; end if;
  v_claimed:=public.claim_driver_payout_otp_finalization('otp-claim-test-001');
  if v_claimed is distinct from false then raise exception 'Second OTP claim must fail'; end if;
  v_claimed:=public.claim_driver_payout_otp_finalization('unknown-reference');
  if v_claimed is distinct from false then raise exception 'Unknown transfer must not be claimed'; end if;
  select status into v_status from public.driver_payout_transfers where reference='otp-claim-test-001';
  if v_status<>'initiating' then raise exception 'Claimed transfer must remain locked as initiating'; end if;

  perform set_config('request.jwt.claim.role','authenticated',true);
  begin
    perform public.claim_driver_payout_otp_finalization('otp-claim-test-002');
    raise exception 'Authenticated role must not claim OTP transfers';
  exception when insufficient_privilege then
    null;
  end;
  select status into v_status from public.driver_payout_transfers where reference='otp-claim-test-002';
  if v_status<>'pending' then raise exception 'Unauthorized claim must not change transfer state'; end if;
end
$test$;
