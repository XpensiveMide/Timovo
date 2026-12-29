-- Preserve the exact Paystack recipient used for each transfer.
-- A later bank-detail update must not prevent reconciliation of an older transfer.
ALTER TABLE public.driver_payout_transfers
  ADD COLUMN IF NOT EXISTS recipient_code_snapshot text;

CREATE OR REPLACE FUNCTION public.admin_claim_driver_payout_transfer(p_transfer_id uuid)
RETURNS TABLE(transfer_reference text,amount_kobo bigint,driver_id uuid,purpose text,compensation_id uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
  v public.driver_payout_transfers%rowtype;
  v_recipient public.driver_payout_recipients%rowtype;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active' USING errcode='42501';
  END IF;
  IF auth.uid() IS NULL
     OR NOT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid())
     OR coalesce(auth.jwt()->>'aal','aal1')<>'aal2' THEN
    RAISE EXCEPTION 'Administrator MFA required' USING errcode='42501';
  END IF;

  SELECT * INTO v
  FROM public.driver_payout_transfers
  WHERE id=p_transfer_id AND status='prepared'
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transfer is not in prepared state; do not create a second transfer';
  END IF;

  SELECT * INTO v_recipient
  FROM public.driver_payout_recipients r
  WHERE r.driver_id=v.driver_id
    AND r.provider='paystack'
    AND r.currency='NGN'
    AND r.status='active'
  FOR UPDATE;
  IF NOT FOUND OR nullif(btrim(v_recipient.recipient_code),'') IS NULL THEN
    RAISE EXCEPTION 'An active verified NGN Paystack payout recipient is required';
  END IF;

  UPDATE public.driver_payout_transfers
  SET status='initiating',
      initiated_at=now(),
      recipient_code_snapshot=v_recipient.recipient_code,
      updated_at=now()
  WHERE id=v.id
  RETURNING * INTO v;

  RETURN QUERY SELECT v.reference,v.amount_kobo,v.driver_id,v.purpose,v.compensation_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_claim_driver_payout_transfer(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.admin_claim_driver_payout_transfer(uuid) TO authenticated;
