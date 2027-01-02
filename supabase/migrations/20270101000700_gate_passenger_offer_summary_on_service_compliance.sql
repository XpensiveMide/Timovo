CREATE OR REPLACE FUNCTION public.customer_get_driver_offer_summary(p_booking_id uuid,p_driver_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_result jsonb;
BEGIN
 IF NOT private.timovo_session_is_active() THEN
  RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE='42501';
 END IF;
 IF EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
    OR EXISTS(SELECT 1 FROM public.drivers d WHERE d.id=(SELECT auth.uid())) THEN
  RAISE EXCEPTION 'Only passenger accounts can use this action' USING ERRCODE='42501';
 END IF;
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

 IF NOT EXISTS(
  SELECT 1 FROM public.bookings b
  JOIN public.driver_offers o ON o.booking_id=b.id
  JOIN public.drivers d ON d.id=o.driver_id
  JOIN public.vehicles v ON v.id=o.vehicle_id AND v.driver_id=d.id
  WHERE b.id=p_booking_id AND b.customer_id=(SELECT auth.uid())
    AND b.status='pending' AND b.driver_id IS NULL
    AND (b.scheduled_at IS NULL OR b.scheduled_at>pg_catalog.now())
    AND (b.scheduled_at IS NULL OR b.scheduled_at<=pg_catalog.now()+interval '30 minutes')
    AND o.driver_id=p_driver_id AND o.status='pending'
    AND d.verification_status='approved' AND v.verification_status='approved'
    AND public.driver_has_current_license(d.id)
    AND public.vehicle_has_current_documents(v.id)
    AND (
      (b.service_type='ride'
       AND CASE pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
         WHEN 'car' THEN 'car' WHEN 'economy car' THEN 'car'
         WHEN 'comfort car' THEN 'car' WHEN 'executive car' THEN 'car' ELSE NULL END='car'
       AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type))='car'
       AND private.timovo_service_area_dispatch_approved(b.city,b.state,'car_ride'))
      OR
      (b.service_type='express'
       AND pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))='motorcycle'
       AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type))='motorcycle'
       AND private.timovo_service_area_dispatch_approved(b.city,b.state,'motorcycle_parcel'))
    )
 ) THEN RAISE EXCEPTION 'Driver offer is not available for this booking'; END IF;

 SELECT jsonb_build_object(
  'full_name',coalesce(nullif(pg_catalog.trim(p.full_name),''),'TIMOVO driver'),
  'avatar_url',p.avatar_url,
  'verified_driver',(d.verification_status='approved'
    AND public.driver_has_current_license(d.id)
    AND EXISTS(
      SELECT 1 FROM public.driver_offers co
      JOIN public.vehicles v ON v.id=co.vehicle_id AND v.driver_id=d.id
       AND v.verification_status='approved' AND public.vehicle_has_current_documents(v.id)
      WHERE co.booking_id=p_booking_id AND co.driver_id=d.id AND co.status='pending')),
  'dispatch_ready',(d.verification_status='approved' AND d.is_available IS TRUE
    AND d.vehicle_arrangement = ANY (ARRAY['own_vehicle','partner_vehicle','rented_leased']::text[])
    AND public.driver_has_current_license(d.id)
    AND EXISTS(
      SELECT 1 FROM public.driver_offers co
      JOIN public.vehicles v ON v.id=co.vehicle_id AND v.driver_id=d.id
       AND v.verification_status='approved' AND public.vehicle_has_current_documents(v.id)
      WHERE co.booking_id=p_booking_id AND co.driver_id=d.id AND co.status='pending'
       AND ((b.service_type='ride' AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type))='car'
             AND private.timovo_service_area_dispatch_approved(b.city,b.state,'car_ride'))
         OR (b.service_type='express' AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type))='motorcycle'
             AND private.timovo_service_area_dispatch_approved(b.city,b.state,'motorcycle_parcel'))))
    AND EXISTS(SELECT 1 FROM public.driver_presence presence WHERE presence.driver_id=d.id
      AND presence.updated_at>=pg_catalog.now()-interval '90 seconds'
      AND presence.latitude BETWEEN -90 AND 90 AND presence.longitude BETWEEN -180 AND 180)
    AND NOT EXISTS(SELECT 1 FROM public.bookings active_trip WHERE active_trip.driver_id=d.id
      AND active_trip.status IN ('accepted','arrived','in_progress'))
    AND pg_catalog.lower(d.operating_state)=pg_catalog.lower(b.state)
    AND pg_catalog.lower(d.operating_city)=pg_catalog.lower(b.city)
    AND EXISTS(SELECT 1 FROM public.service_cities sa
      WHERE pg_catalog.lower(sa.state)=pg_catalog.lower(b.state)
       AND pg_catalog.lower(sa.city)=pg_catalog.lower(b.city)
       AND sa.country='Nigeria' AND sa.is_active=true)),
  'rating_average',coalesce(r.rating_average,0),'rating_count',coalesce(r.rating_count,0))
 INTO v_result
 FROM public.drivers d JOIN public.bookings b ON b.id=p_booking_id
 LEFT JOIN public.profiles p ON p.id=d.id
 LEFT JOIN LATERAL(SELECT round(avg(tr.rating)::numeric,2) rating_average,
   count(*)::integer rating_count FROM public.trip_reviews tr WHERE tr.reviewee_id=d.id) r ON true
 WHERE d.id=p_driver_id;
 RETURN v_result;
END;
$function$;
REVOKE ALL ON FUNCTION public.customer_get_driver_offer_summary(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_get_driver_offer_summary(uuid,uuid) TO authenticated;
