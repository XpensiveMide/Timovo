CREATE OR REPLACE FUNCTION private.expire_unassigned_pending_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_expired_ids uuid[];
  v_count integer;
  v_offer_count integer;
BEGIN
  WITH candidates AS MATERIALIZED (
    SELECT b.id
    FROM public.bookings b
    WHERE b.status = 'pending'
      AND b.driver_id IS NULL
      AND (
        (b.scheduled_at IS NOT NULL AND b.scheduled_at <= pg_catalog.now())
        OR
        (b.scheduled_at IS NULL AND b.created_at <= pg_catalog.now() - interval '30 minutes')
      )
    ORDER BY COALESCE(b.scheduled_at, b.created_at), b.id
    FOR UPDATE SKIP LOCKED
    LIMIT 200
  ),
  expired AS (
    UPDATE public.bookings b
    SET status = 'cancelled',
        cancelled_at = pg_catalog.now(),
        cancelled_by = NULL,
        cancellation_reason = CASE
          WHEN b.scheduled_at IS NOT NULL
            THEN 'Automatically expired: scheduled pickup time passed before driver assignment.'
          ELSE 'Automatically expired: no driver accepted within 30 minutes.'
        END
    FROM candidates c
    WHERE b.id = c.id
      AND b.status = 'pending'
      AND b.driver_id IS NULL
    RETURNING b.id
  )
  SELECT COALESCE(pg_catalog.array_agg(e.id), ARRAY[]::uuid[])
  INTO v_expired_ids
  FROM expired e;

  v_count := pg_catalog.cardinality(v_expired_ids);

  IF v_count > 0 THEN
    WITH rejected_offers AS (
      UPDATE public.driver_offers o
      SET status = 'rejected'
      WHERE o.booking_id = ANY(v_expired_ids)
        AND o.status = 'pending'
      RETURNING o.id, o.booking_id, o.driver_id
    ),
    notices AS (
      INSERT INTO public.notifications
        (user_id, booking_id, notification_type, title, body)
      SELECT ro.driver_id, ro.booking_id,
        'driver_offer_closed',
        'Fare offer closed',
        'This booking expired before a driver was assigned. Your fare offer is no longer active.'
      FROM rejected_offers ro
      WHERE NOT EXISTS (
        SELECT 1
        FROM public.notifications n
        WHERE n.user_id = ro.driver_id
          AND n.booking_id = ro.booking_id
          AND n.notification_type = 'driver_offer_closed'
      )
      RETURNING id
    )
    SELECT count(*) INTO v_offer_count
    FROM rejected_offers;
  END IF;

  RETURN v_count;
END;
$function$;