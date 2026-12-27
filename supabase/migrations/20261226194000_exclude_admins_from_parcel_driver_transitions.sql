-- Keep administrator identities out of driver-only parcel state transitions,
-- even if an identity also has an approved driver row.
CREATE OR REPLACE FUNCTION public.driver_update_parcel_delivery(
  p_booking_id uuid,
  p_next_status text,
  p_delivery_pin text DEFAULT NULL::text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_state private.parcel_delivery_state%rowtype;
  v_driver uuid := auth.uid();
  v_attempts integer;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active'
      USING ERRCODE = '42501';
  END IF;

  IF v_driver IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver)
     OR NOT EXISTS (
       SELECT 1 FROM public.drivers d
       WHERE d.id = v_driver AND d.verification_status = 'approved'
     ) THEN
    RAISE EXCEPTION 'Approved non-administrator driver account required'
      USING ERRCODE = '42501';
  END IF;

  SELECT s.* INTO v_state
  FROM private.parcel_delivery_state s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE s.booking_id = p_booking_id
    AND b.driver_id = v_driver
    AND b.service_type = 'express'
    AND b.vehicle_type = 'Motorcycle'
  FOR UPDATE OF s;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assigned parcel delivery not found'
      USING ERRCODE = '42501';
  END IF;

  IF p_next_status = 'picked_up' AND v_state.delivery_status = 'rider_assigned' THEN
    UPDATE private.parcel_delivery_state
    SET delivery_status = 'picked_up', picked_up_at = now(), updated_at = now()
    WHERE booking_id = p_booking_id;
  ELSIF p_next_status = 'in_transit' AND v_state.delivery_status = 'picked_up' THEN
    UPDATE private.parcel_delivery_state
    SET delivery_status = 'in_transit', in_transit_at = now(), updated_at = now()
    WHERE booking_id = p_booking_id;
  ELSIF p_next_status = 'delivered' AND v_state.delivery_status IN ('picked_up','in_transit') THEN
    IF v_state.pin_attempts >= 5 THEN
      RETURN jsonb_build_object(
        'ok', false, 'code', 'PIN_LOCKED',
        'message', 'Delivery PIN is locked after five failed attempts. Contact TIMOVO support.',
        'attemptsRemaining', 0
      );
    END IF;

    IF p_delivery_pin IS NULL
       OR p_delivery_pin !~ '^[0-9]{6}$'
       OR p_delivery_pin <> v_state.delivery_pin THEN
      UPDATE private.parcel_delivery_state
      SET pin_attempts = least(pin_attempts + 1, 5), updated_at = now()
      WHERE booking_id = p_booking_id
      RETURNING pin_attempts INTO v_attempts;

      RETURN jsonb_build_object(
        'ok', false, 'code', 'PIN_MISMATCH',
        'message', 'Recipient delivery PIN does not match.',
        'attemptsRemaining', greatest(5 - v_attempts, 0)
      );
    END IF;

    UPDATE private.parcel_delivery_state
    SET delivery_status = 'delivered', delivered_at = now(),
        updated_at = now(), delivery_pin = '******'
    WHERE booking_id = p_booking_id;
  ELSE
    RAISE EXCEPTION 'Invalid parcel delivery status transition';
  END IF;

  INSERT INTO private.parcel_delivery_events(booking_id, actor_id, event_type)
  VALUES (p_booking_id, v_driver, p_next_status);

  SELECT * INTO v_state
  FROM private.parcel_delivery_state
  WHERE booking_id = p_booking_id;

  RETURN jsonb_build_object(
    'ok', true, 'status', v_state.delivery_status,
    'updatedAt', v_state.updated_at
  );
END
$function$;

REVOKE ALL ON FUNCTION public.driver_update_parcel_delivery(uuid, text, text)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_update_parcel_delivery(uuid, text, text)
TO authenticated;
