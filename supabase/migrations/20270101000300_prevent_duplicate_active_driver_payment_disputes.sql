-- Prevent concurrent active payment disputes for the same driver's completed trip.
-- Existing records are preserved; fail visibly if historical duplicates need manual review.
DO $migration$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.driver_payment_disputes
    WHERE status IN ('open', 'investigating', 'needs_information')
    GROUP BY booking_id, driver_id
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'Cannot add active dispute uniqueness: duplicate active driver payment disputes require manual reconciliation';
  END IF;
END;
$migration$;

CREATE UNIQUE INDEX IF NOT EXISTS driver_payment_disputes_one_active_per_booking_driver_idx
ON public.driver_payment_disputes (booking_id, driver_id)
WHERE status IN ('open', 'investigating', 'needs_information');

CREATE OR REPLACE FUNCTION public.driver_open_payment_dispute(
  p_booking_id uuid,
  p_issue_type text,
  p_disputed_amount numeric,
  p_description text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_driver uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_id uuid;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  IF v_driver IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver) THEN
    RAISE EXCEPTION 'Only a signed-in driver can open a payment dispute' USING ERRCODE = '42501';
  END IF;

  IF p_issue_type NOT IN ('fare_not_received','amount_mismatch','platform_fee_mismatch','cash_payment_dispute','refund_or_deduction_dispute','other') THEN
    RAISE EXCEPTION 'Choose a valid payment issue type';
  END IF;
  IF char_length(btrim(coalesce(p_description,''))) NOT BETWEEN 10 AND 1500 THEN
    RAISE EXCEPTION 'Explain the payment issue in 10 to 1500 characters';
  END IF;
  IF p_disputed_amount IS NOT NULL AND p_disputed_amount <= 0 THEN
    RAISE EXCEPTION 'Disputed amount must be positive';
  END IF;

  -- Serialize submissions for one trip before checking for an existing dispute.
  SELECT b.* INTO v_booking
  FROM public.bookings b
  WHERE b.id = p_booking_id
    AND b.driver_id = v_driver
    AND b.status = 'completed'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'You can open a payment dispute only for your completed trip';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.driver_payment_disputes d
    WHERE d.booking_id = p_booking_id
      AND d.driver_id = v_driver
      AND d.status IN ('open','investigating','needs_information')
  ) THEN
    RAISE EXCEPTION 'An active payment dispute already exists for this trip';
  END IF;

  INSERT INTO public.driver_payment_disputes (
    booking_id, driver_id, issue_type, disputed_amount, description
  )
  VALUES (
    p_booking_id, v_driver, p_issue_type, p_disputed_amount, btrim(p_description)
  )
  RETURNING id INTO v_id;

  RETURN v_id;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'An active payment dispute already exists for this trip';
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_open_payment_dispute(uuid,text,numeric,text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.driver_open_payment_dispute(uuid,text,numeric,text) TO authenticated;
