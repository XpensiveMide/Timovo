CREATE OR REPLACE FUNCTION private.withdraw_offers_for_expired_vehicle_documents()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public', 'private'
AS $function$
DECLARE
  v_count integer := 0;
BEGIN
  WITH withdrawn AS (
    UPDATE public.driver_offers o
       SET status = 'rejected',
           negotiation_status = CASE
             WHEN o.negotiation_status IN ('countered','driver_countered')
               THEN 'rejected'
             ELSE o.negotiation_status
           END,
           counter_response_at = pg_catalog.now()
     WHERE o.status = 'pending'
       AND o.vehicle_id IS NOT NULL
       AND EXISTS (
         SELECT 1
         FROM public.bookings b
         WHERE b.id = o.booking_id
           AND b.status = 'pending'
           AND b.driver_id IS NULL
       )
       AND NOT public.vehicle_has_current_documents(o.vehicle_id)
    RETURNING o.booking_id, o.driver_id
  ),
  recipients AS (
    SELECT w.booking_id, b.customer_id AS user_id,
      'vehicle_document_offer_withdrawn'::text AS notification_type,
      'Driver offer withdrawn'::text AS title,
      'The selected vehicle no longer has all required current approved documents. You can continue reviewing other available offers.'::text AS body
    FROM withdrawn w
    JOIN public.bookings b ON b.id = w.booking_id
    WHERE b.customer_id IS NOT NULL
    UNION ALL
    SELECT w.booking_id, w.driver_id,
      'driver_offer_closed'::text,
      'Fare offer closed'::text,
      'Your fare offer was withdrawn because the vehicle no longer has all required current approved documents. Upload current documents and wait for approval before offering again.'
    FROM withdrawn w
    WHERE w.driver_id IS NOT NULL
  ),
  notified AS (
    INSERT INTO public.notifications
      (user_id, booking_id, notification_type, title, body)
    SELECT r.user_id, r.booking_id, r.notification_type, r.title, r.body
    FROM recipients r
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.notifications n
      WHERE n.user_id = r.user_id
        AND n.booking_id = r.booking_id
        AND n.notification_type = r.notification_type
    )
    ON CONFLICT DO NOTHING
    RETURNING id
  )
  SELECT count(*)::integer INTO v_count FROM withdrawn;

  RETURN v_count;
END;
$function$;