CREATE OR REPLACE FUNCTION public.customer_cancel_pending_booking(p_booking_id uuid, p_reason text DEFAULT 'Customer cancelled before driver assignment'::text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  IF v_customer_id IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=v_customer_id AND p.role='customer')
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_customer_id)
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id=v_customer_id) THEN
    RAISE EXCEPTION 'Only signed-in passenger accounts can cancel a booking' USING ERRCODE='42501';
  END IF;
  IF pg_catalog.char_length(v_reason)<5 OR pg_catalog.char_length(v_reason)>300 THEN
    RAISE EXCEPTION 'Please provide a cancellation reason between 5 and 300 characters';
  END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.customer_id IS DISTINCT FROM v_customer_id THEN
    RAISE EXCEPTION 'This booking does not belong to your account';
  END IF;
  IF v_booking.status<>'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only unassigned pending bookings can be cancelled here';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer','on',true);
  UPDATE public.bookings
  SET status='cancelled',cancelled_at=pg_catalog.now(),
      cancelled_by=v_customer_id,cancellation_reason=v_reason
  WHERE id=p_booking_id;

  WITH rejected AS (
    UPDATE public.driver_offers
    SET status='rejected'
    WHERE booking_id=p_booking_id AND status='pending'
    RETURNING driver_id
  )
  INSERT INTO public.notifications(user_id,booking_id,notification_type,title,body)
  SELECT DISTINCT r.driver_id,p_booking_id,'driver_offer_closed',
    'Fare offer closed',
    'The passenger cancelled this booking. Your fare offer is no longer active.'
  FROM rejected r
  WHERE r.driver_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM public.notifications n
      WHERE n.user_id=r.driver_id AND n.booking_id=p_booking_id
        AND n.notification_type='driver_offer_closed'
    );

  RETURN pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
END;
$function$;