CREATE OR REPLACE FUNCTION public.customer_accept_driver_offer(p_offer_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_customer_id uuid;
  v_offer public.driver_offers%ROWTYPE;
  v_booking public.bookings%ROWTYPE;
BEGIN
  v_customer_id := auth.uid();

  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'You must be signed in to accept a driver offer';
  END IF;

  SELECT *
    INTO v_offer
    FROM public.driver_offers
   WHERE id = p_offer_id
   FOR UPDATE;

  IF NOT FOUND OR v_offer.status <> 'pending' THEN
    RAISE EXCEPTION 'This driver offer is no longer available';
  END IF;

  SELECT *
    INTO v_booking
    FROM public.bookings
   WHERE id = v_offer.booking_id
   FOR UPDATE;

  IF NOT FOUND
     OR v_booking.customer_id <> v_customer_id
     OR v_booking.status <> 'pending'
     OR v_booking.driver_id IS NOT NULL
  THEN
    RAISE EXCEPTION 'You cannot accept an offer for this booking, or the booking is no longer available';
  END IF;

  IF NOT EXISTS (
    SELECT 1
      FROM public.drivers d
     WHERE d.id = v_offer.driver_id
       AND d.verification_status = 'approved'
       AND d.is_available = true
  ) THEN
    RAISE EXCEPTION 'This driver is no longer approved and available';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer', 'on', true);
  PERFORM pg_catalog.set_config('timovo.driver_availability', 'on', true);

  UPDATE public.bookings
     SET driver_id = v_offer.driver_id,
         status = 'accepted'
   WHERE id = v_booking.id;

  UPDATE public.driver_offers
     SET status = CASE WHEN id = p_offer_id THEN 'accepted' ELSE 'rejected' END
   WHERE booking_id = v_booking.id
     AND status = 'pending';

  UPDATE public.driver_offers
     SET status = 'rejected'
   WHERE driver_id = v_offer.driver_id
     AND id <> p_offer_id
     AND status = 'pending';

  UPDATE public.drivers
     SET is_available = false
   WHERE id = v_offer.driver_id;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'customer_id', v_customer_id,
    'driver_id', v_offer.driver_id,
    'status', 'accepted',
    'offer_id', p_offer_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_accept_driver_offer(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_accept_driver_offer(uuid) TO authenticated;

