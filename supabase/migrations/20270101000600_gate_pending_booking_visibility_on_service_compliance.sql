-- Close the pending-booking RLS visibility gap: a driver must not be able
-- to read pending requests in a city/service mode that has not been cleared.
-- The offer INSERT trigger and assignment checks remain separate final guards.

CREATE OR REPLACE FUNCTION private.timovo_can_view_booking(p_booking_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.bookings b
      WHERE b.id = p_booking_id
        AND (
          b.customer_id = auth.uid()
          OR b.driver_id = auth.uid()
          OR (
            EXISTS (
              SELECT 1 FROM public.admin_users a
              WHERE a.user_id = auth.uid()
            )
            AND COALESCE(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
          )
          OR (
            b.status = 'pending'
            AND (
              b.scheduled_at IS NULL
              OR (
                b.scheduled_at >= pg_catalog.now()
                AND b.scheduled_at <= pg_catalog.now() + interval '30 minutes'
              )
            )
            AND EXISTS (
              SELECT 1
              FROM public.drivers d
              JOIN public.service_cities s
                ON pg_catalog.lower(s.state) = pg_catalog.lower(d.operating_state)
               AND pg_catalog.lower(s.city) = pg_catalog.lower(d.operating_city)
               AND s.country = 'Nigeria'
               AND s.is_active = true
              WHERE d.id = auth.uid()
                AND d.verification_status = 'approved'
                AND d.is_available = true
                AND public.driver_has_current_license(d.id)
                AND d.vehicle_arrangement = ANY (
                  ARRAY['own_vehicle','partner_vehicle','rented_leased']::text[]
                )
                AND pg_catalog.lower(d.operating_state) = pg_catalog.lower(b.state)
                AND pg_catalog.lower(d.operating_city) = pg_catalog.lower(b.city)
                AND EXISTS (
                  SELECT 1
                  FROM public.vehicles v
                  WHERE v.driver_id = d.id
                    AND v.verification_status = 'approved'
                    AND public.vehicle_has_current_documents(v.id)
                    AND (
                      (
                        b.service_type = 'ride'
                        AND CASE pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
                          WHEN 'car' THEN 'car'
                          WHEN 'economy car' THEN 'car'
                          WHEN 'comfort car' THEN 'car'
                          WHEN 'executive car' THEN 'car'
                          ELSE NULL
                        END = 'car'
                        AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type)) = 'car'
                      )
                      OR
                      (
                        b.service_type = 'express'
                        AND pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,''))) = 'motorcycle'
                        AND pg_catalog.lower(pg_catalog.btrim(v.vehicle_type)) = 'motorcycle'
                      )
                    )
                )
                AND (
                  (
                    b.service_type = 'ride'
                    AND CASE pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,'')))
                      WHEN 'car' THEN 'car'
                      WHEN 'economy car' THEN 'car'
                      WHEN 'comfort car' THEN 'car'
                      WHEN 'executive car' THEN 'car'
                      ELSE NULL
                    END = 'car'
                    AND private.timovo_service_area_dispatch_approved(
                      b.city, b.state, 'car_ride'
                    )
                  )
                  OR
                  (
                    b.service_type = 'express'
                    AND pg_catalog.lower(pg_catalog.btrim(coalesce(b.vehicle_type,''))) = 'motorcycle'
                    AND private.timovo_service_area_dispatch_approved(
                      b.city, b.state, 'motorcycle_parcel'
                    )
                  )
                )
            )
          )
        )
    );
$function$;

COMMENT ON FUNCTION private.timovo_can_view_booking(uuid) IS
  'Booking RLS visibility. Pending requests are visible to drivers only when identity, licence, exact service vehicle, active city and city/service compliance all pass.';
