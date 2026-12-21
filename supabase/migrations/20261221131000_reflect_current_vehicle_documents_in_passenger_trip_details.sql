CREATE OR REPLACE FUNCTION public.customer_get_assigned_driver_details(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_result jsonb;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;

  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Only passenger accounts can use this action' USING ERRCODE = '42501';
  END IF;

  IF v_user IS NULL THEN RAISE EXCEPTION 'Sign in to view driver details.'; END IF;

  SELECT * INTO v_booking FROM public.bookings
  WHERE id = p_booking_id AND customer_id = v_user
  FOR SHARE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found for this account.'; END IF;
  IF v_booking.driver_id IS NULL
    OR v_booking.status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Driver details are available only for an assigned active trip.';
  END IF;

  -- Preserve details for legacy trips, but never label their vehicle verified.
  IF v_booking.vehicle_id IS NULL THEN
    SELECT jsonb_build_object(
      'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
      'driver_phone',p.phone,
      'vehicle_make',v.make,
      'vehicle_model',v.model,
      'vehicle_type',v.vehicle_type,
      'vehicle_color',v.color,
      'plate_number',v.plate_number,
      'verified',d.verification_status = 'approved',
      'vehicle_verified',false,
      'legacy_vehicle_record',true
    ) INTO v_result
    FROM public.drivers d
    LEFT JOIN public.profiles p ON p.id = d.id
    LEFT JOIN LATERAL (
      SELECT vehicle_type,make,model,color,plate_number
      FROM public.vehicles
      WHERE driver_id = d.id
      ORDER BY created_at DESC
      LIMIT 1
    ) v ON true
    WHERE d.id = v_booking.driver_id
      AND d.verification_status = 'approved';

    IF v_result IS NULL THEN
      RAISE EXCEPTION 'Assigned driver verification could not be confirmed.';
    END IF;
    RETURN v_result;
  END IF;

  -- Keep assigned contact and vehicle details visible during an active trip,
  -- while reflecting expired or rejected documents accurately.
  SELECT jsonb_build_object(
    'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
    'driver_phone',p.phone,
    'vehicle_make',v.make,
    'vehicle_model',v.model,
    'vehicle_type',v.vehicle_type,
    'vehicle_color',v.color,
    'plate_number',v.plate_number,
    'verified',d.verification_status = 'approved',
    'vehicle_verified',v.verification_status = 'approved'
      AND public.vehicle_has_current_documents(v.id),
    'legacy_vehicle_record',false
  ) INTO v_result
  FROM public.drivers d
  JOIN public.vehicles v ON v.id = v_booking.vehicle_id
    AND v.driver_id = d.id
    AND v.verification_status = 'approved'
  LEFT JOIN public.profiles p ON p.id = d.id
  WHERE d.id = v_booking.driver_id
    AND d.verification_status = 'approved';

  IF v_result IS NULL THEN
    RAISE EXCEPTION 'Assigned driver or vehicle verification could not be confirmed.';
  END IF;
  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_get_assigned_driver_details(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_assigned_driver_details(uuid) TO authenticated;
