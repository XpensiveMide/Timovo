CREATE OR REPLACE FUNCTION public.protect_booking_records()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NOT NULL
     AND current_setting('timovo.accept_offer', true) IS DISTINCT FROM 'on'
  THEN
    RAISE EXCEPTION 'Booking changes must go through authorized TIMOVO services';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.accept_driver_offer(p_offer_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid;
  v_offer public.driver_offers%ROWTYPE;
  v_booking public.bookings%ROWTYPE;
BEGIN
  v_uid := auth.uid();

  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'You must be signed in to accept a driver offer';
  END IF;

  SELECT *
    INTO v_offer
    FROM public.driver_offers
   WHERE id = p_offer_id
     AND driver_id = v_uid
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Offer not found for this driver';
  END IF;

  IF v_offer.status <> 'pending' THEN
    RAISE EXCEPTION 'This offer has already been answered';
  END IF;

  SELECT *
    INTO v_booking
    FROM public.bookings
   WHERE id = v_offer.booking_id
   FOR UPDATE;

  IF NOT FOUND OR v_booking.status <> 'pending' OR v_booking.driver_id IS NOT NULL THEN
    RAISE EXCEPTION 'This booking is no longer available';
  END IF;

  IF v_booking.customer_id = v_uid THEN
    RAISE EXCEPTION 'You cannot accept an offer on your own booking';
  END IF;

  IF NOT EXISTS (
    SELECT 1
      FROM public.drivers d
     WHERE d.id = v_uid
       AND d.verification_status = 'approved'
       AND d.is_available = true
  ) THEN
    RAISE EXCEPTION 'Only approved, available drivers can accept bookings';
  END IF;

  PERFORM pg_catalog.set_config('timovo.accept_offer', 'on', true);

  UPDATE public.bookings
     SET driver_id = v_uid,
         status = 'accepted'
   WHERE id = v_booking.id;

  UPDATE public.driver_offers
     SET status = CASE WHEN id = p_offer_id THEN 'accepted' ELSE 'rejected' END
   WHERE booking_id = v_booking.id
     AND status = 'pending';

  UPDATE public.drivers
     SET is_available = false
   WHERE id = v_uid;

  RETURN jsonb_build_object(
    'booking_id', v_booking.id,
    'driver_id', v_uid,
    'status', 'accepted',
    'offer_id', p_offer_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.accept_driver_offer(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_driver_offer(uuid) TO authenticated;

