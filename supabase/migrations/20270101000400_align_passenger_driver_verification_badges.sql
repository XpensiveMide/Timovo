-- Keep passenger-facing driver verification labels aligned with current licence evidence.
-- Trip-partner details remain visible during an assigned trip, but an expired or
-- unverified licence must never continue to display as a verified driver.

CREATE OR REPLACE FUNCTION public.get_trip_counterpart_profile(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_other uuid;
  v_profile public.profiles%rowtype;
  v_verified boolean := false;
  v_average numeric;
  v_count bigint;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())) THEN
    RAISE EXCEPTION 'Administrator accounts cannot use passenger or driver trip actions' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL THEN RAISE EXCEPTION 'Sign in required.'; END IF;

  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
  IF NOT FOUND OR v_booking.status NOT IN ('accepted','arrived','in_progress','completed') THEN
    RAISE EXCEPTION 'Profile is available only for an assigned or completed trip.';
  END IF;

  IF v_booking.customer_id = v_user THEN
    v_other := v_booking.driver_id;
  ELSIF v_booking.driver_id = v_user THEN
    v_other := v_booking.customer_id;
  ELSE
    RAISE EXCEPTION 'Only trip participants can view each other’s profile.';
  END IF;
  IF v_other IS NULL THEN RAISE EXCEPTION 'Trip partner is unavailable.'; END IF;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_other;
  IF NOT FOUND THEN RAISE EXCEPTION 'Trip partner profile is unavailable.'; END IF;

  IF v_booking.customer_id = v_user THEN
    SELECT (d.verification_status = 'approved' AND public.driver_has_current_license(d.id))
    INTO v_verified
    FROM public.drivers d
    WHERE d.id = v_other;
  END IF;

  SELECT round(avg(r.rating)::numeric,2), count(*)
  INTO v_average, v_count
  FROM public.trip_reviews r
  WHERE r.reviewee_id = v_other;

  RETURN jsonb_build_object(
    'full_name', coalesce(nullif(v_profile.full_name,''),'TIMOVO user'),
    'avatar_url', v_profile.avatar_url,
    'role', v_profile.role,
    'verified_driver', coalesce(v_verified,false),
    'rating_average', v_average,
    'rating_count', v_count
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.customer_get_assigned_driver_details(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'pg_catalog'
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

  SELECT * INTO v_booking
  FROM public.bookings
  WHERE id = p_booking_id AND customer_id = v_user
  FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found for this account.'; END IF;
  IF v_booking.driver_id IS NULL
     OR v_booking.status NOT IN ('accepted','arrived','in_progress') THEN
    RAISE EXCEPTION 'Driver details are available only for an assigned active trip.';
  END IF;

  IF v_booking.vehicle_id IS NULL THEN
    SELECT jsonb_build_object(
      'driver_name', coalesce(nullif(p.full_name,''),'TIMOVO driver'),
      'driver_phone', p.phone,
      'vehicle_make', v.make,
      'vehicle_model', v.model,
      'vehicle_type', v.vehicle_type,
      'vehicle_color', v.color,
      'plate_number', v.plate_number,
      'verified', d.verification_status = 'approved' AND public.driver_has_current_license(d.id),
      'vehicle_verified', false,
      'legacy_vehicle_record', true
    )
    INTO v_result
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

  SELECT jsonb_build_object(
    'driver_name', coalesce(nullif(p.full_name,''),'TIMOVO driver'),
    'driver_phone', p.phone,
    'vehicle_make', v.make,
    'vehicle_model', v.model,
    'vehicle_type', v.vehicle_type,
    'vehicle_color', v.color,
    'plate_number', v.plate_number,
    'verified', d.verification_status = 'approved' AND public.driver_has_current_license(d.id),
    'vehicle_verified', v.verification_status = 'approved'
      AND public.vehicle_has_current_documents(v.id),
    'legacy_vehicle_record', false
  )
  INTO v_result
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
