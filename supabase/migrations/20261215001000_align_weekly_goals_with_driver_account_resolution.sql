-- The app resolves driver accounts from the presence of the user's own
-- public.drivers row. Requiring profiles.role='driver' as well caused
-- legitimate driver applications to be rejected when the profile role field
-- still reflected the original passenger signup.
-- Keep the driver-row ownership check and continue excluding administrators.

CREATE OR REPLACE FUNCTION public.driver_get_my_weekly_goal()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_goal record;
  v_week_start timestamptz;
  v_completed integer := 0;
  v_gross numeric(14,2) := 0;
BEGIN
  IF v_driver_id IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver_id) THEN
    RAISE EXCEPTION 'Sign in with a registered driver account';
  END IF;

  INSERT INTO private.timovo_driver_weekly_goals(driver_id)
  VALUES (v_driver_id) ON CONFLICT (driver_id) DO NOTHING;

  SELECT g.weekly_trip_goal, g.weekly_gross_fare_goal, g.updated_at
  INTO v_goal
  FROM private.timovo_driver_weekly_goals g
  WHERE g.driver_id = v_driver_id;

  v_week_start := pg_catalog.date_trunc(
    'week',
    pg_catalog.timezone('Africa/Lagos', pg_catalog.now())
  ) AT TIME ZONE 'Africa/Lagos';

  SELECT count(*)::integer,
         coalesce(sum(b.agreed_fare), 0)::numeric(14,2)
  INTO v_completed, v_gross
  FROM public.bookings b
  WHERE b.driver_id = v_driver_id
    AND b.status = 'completed'
    AND b.trip_completed_at >= v_week_start
    AND b.trip_completed_at <= pg_catalog.now();

  RETURN pg_catalog.jsonb_build_object(
    'weekly_trip_goal', v_goal.weekly_trip_goal,
    'weekly_gross_fare_goal', v_goal.weekly_gross_fare_goal,
    'completed_trips', v_completed,
    'gross_agreed_fares', v_gross,
    'week_starts_at', v_week_start,
    'updated_at', v_goal.updated_at
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_set_my_weekly_goal(
  p_weekly_trip_goal integer,
  p_weekly_gross_fare_goal numeric DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
BEGIN
  IF v_driver_id IS NULL
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_driver_id)
     OR NOT EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_driver_id) THEN
    RAISE EXCEPTION 'Sign in with a registered driver account';
  END IF;

  IF p_weekly_trip_goal IS NULL OR p_weekly_trip_goal < 1 OR p_weekly_trip_goal > 200 THEN
    RAISE EXCEPTION 'Set a weekly trip target between 1 and 200';
  END IF;
  IF p_weekly_gross_fare_goal IS NULL
     OR p_weekly_gross_fare_goal < 0
     OR p_weekly_gross_fare_goal > 50000000 THEN
    RAISE EXCEPTION 'Set a gross-fare target between ₦0 and ₦50,000,000';
  END IF;

  INSERT INTO private.timovo_driver_weekly_goals(
    driver_id, weekly_trip_goal, weekly_gross_fare_goal, updated_at
  )
  VALUES (
    v_driver_id, p_weekly_trip_goal, p_weekly_gross_fare_goal, pg_catalog.now()
  )
  ON CONFLICT (driver_id) DO UPDATE
  SET weekly_trip_goal = excluded.weekly_trip_goal,
      weekly_gross_fare_goal = excluded.weekly_gross_fare_goal,
      updated_at = pg_catalog.now();

  RETURN public.driver_get_my_weekly_goal();
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_get_my_weekly_goal() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.driver_set_my_weekly_goal(integer,numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_get_my_weekly_goal() TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_set_my_weekly_goal(integer,numeric) TO authenticated;
