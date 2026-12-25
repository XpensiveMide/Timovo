-- Run scheduled-booking release notifications every minute and require
-- verified city/service compliance before telling drivers a request is open.
-- Immediate-booking fallback notifications remain part of this scheduler.
BEGIN;

CREATE OR REPLACE FUNCTION private.notify_drivers_of_scheduled_bookings_entering_dispatch_window()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
 v_inserted integer:=0;
BEGIN
 WITH eligible_notifications AS (
  SELECT DISTINCT
   d.id AS user_id,
   b.id AS booking_id,
   CASE WHEN b.scheduled_at IS NULL THEN 'driver_new_booking_request'::text
        ELSE 'driver_scheduled_booking_request'::text END AS notification_type,
   CASE WHEN b.scheduled_at IS NULL THEN 'New trip request in your area'::text
        ELSE 'Scheduled trip is now open for offers'::text END AS title,
   CASE WHEN b.scheduled_at IS NULL
    THEN 'A passenger has requested a ' ||
      CASE pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
       WHEN 'motorcycle' THEN 'motorcycle' WHEN 'car' THEN 'car'
       WHEN 'economy car' THEN 'car' WHEN 'comfort car' THEN 'car'
       WHEN 'executive car' THEN 'car' ELSE 'vehicle' END
      ||' in '||b.city||', '||b.state||'. Open Available booking requests to review the journey and send a fare offer.'
    ELSE 'A scheduled ' ||
      CASE pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
       WHEN 'motorcycle' THEN 'motorcycle' WHEN 'car' THEN 'car'
       WHEN 'economy car' THEN 'car' WHEN 'comfort car' THEN 'car'
       WHEN 'executive car' THEN 'car' ELSE 'vehicle' END
      ||' request in '||b.city||', '||b.state||' is now within the dispatch window. Open Available booking requests to review it and send a fare offer.' END AS body
  FROM public.bookings b
  JOIN public.drivers d ON d.verification_status='approved' AND d.is_available IS TRUE
   AND pg_catalog.lower(d.operating_state)=pg_catalog.lower(b.state)
   AND pg_catalog.lower(d.operating_city)=pg_catalog.lower(b.city)
  JOIN public.driver_presence dp ON dp.driver_id=d.id
   AND dp.updated_at>=pg_catalog.now()-interval '90 seconds'
   AND dp.latitude BETWEEN -90 AND 90 AND dp.longitude BETWEEN -180 AND 180
  WHERE b.status='pending' AND b.driver_id IS NULL
   AND (b.scheduled_at IS NULL OR (b.scheduled_at>pg_catalog.now()
      AND b.scheduled_at<=pg_catalog.now()+interval '30 minutes'))
   AND (
     (b.service_type='ride'
       AND pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
         IN ('car','economy car','comfort car','executive car')
       AND private.timovo_service_area_dispatch_approved(b.city,b.state,'car_ride'))
     OR
     (b.service_type='express'
       AND pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))='motorcycle'
       AND private.timovo_service_area_dispatch_approved(b.city,b.state,'motorcycle_parcel'))
   )
   AND EXISTS (SELECT 1 FROM public.service_cities sc
    WHERE sc.country='Nigeria' AND sc.is_active=true
     AND pg_catalog.lower(sc.state)=pg_catalog.lower(b.state)
     AND pg_catalog.lower(sc.city)=pg_catalog.lower(b.city))
   AND public.driver_has_current_license(d.id)
   AND EXISTS (SELECT 1 FROM public.vehicles v WHERE v.driver_id=d.id
    AND v.vehicle_type=CASE
      WHEN b.service_type='ride' THEN 'car'
      WHEN b.service_type='express' THEN 'motorcycle'
      ELSE NULL END
    AND v.verification_status='approved' AND public.vehicle_has_current_documents(v.id))
   AND NOT EXISTS (SELECT 1 FROM public.bookings active_trip
    WHERE active_trip.driver_id=d.id AND active_trip.status IN ('accepted','arrived','in_progress'))
   AND d.id<>b.customer_id
   AND NOT EXISTS (SELECT 1 FROM public.notifications n
    WHERE n.user_id=d.id AND n.booking_id=b.id
     AND n.notification_type IN ('driver_new_booking_request','driver_scheduled_booking_request'))
 ),
 inserted AS (
  INSERT INTO public.notifications(user_id,booking_id,notification_type,title,body)
  SELECT user_id,booking_id,notification_type,title,body
  FROM eligible_notifications
  ON CONFLICT DO NOTHING
  RETURNING 1
 )
 SELECT count(*)::integer INTO v_inserted FROM inserted;
 RETURN v_inserted;
END;
$function$;

-- Use the stable job name rather than a deployment-specific numeric ID.
-- cron.schedule upserts an existing job with the same name.
SELECT cron.schedule(
  'timovo-scheduled-booking-driver-notifications',
  '* * * * *',
  'select private.notify_drivers_of_scheduled_bookings_entering_dispatch_window();'
);

COMMIT;
