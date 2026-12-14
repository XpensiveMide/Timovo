-- Break circular RLS dependencies among bookings, vehicles and driver_offers.
-- The private SECURITY DEFINER helpers perform narrowly scoped visibility
-- checks with a fixed empty search_path. Each helper returns only whether the
-- caller may see the requested row; it does not expose row contents.
-- Anonymous users cannot execute these helpers. Authenticated callers must
-- satisfy passenger/driver ownership, eligible dispatch, or admin MFA rules.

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
                )
            )
          )
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.timovo_can_view_vehicle(p_vehicle_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.vehicles v
      WHERE v.id = p_vehicle_id
        AND (
          v.driver_id = auth.uid()
          OR (
            EXISTS (
              SELECT 1 FROM public.admin_users a
              WHERE a.user_id = auth.uid()
            )
            AND COALESCE(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
          )
          OR EXISTS (
            SELECT 1
            FROM public.driver_offers o
            JOIN public.bookings b ON b.id = o.booking_id
            WHERE o.vehicle_id = v.id
              AND o.status = 'pending'
              AND b.customer_id = auth.uid()
              AND b.status = 'pending'
          )
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.timovo_can_view_driver_offer(p_offer_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.driver_offers o
      JOIN public.bookings b ON b.id = o.booking_id
      WHERE o.id = p_offer_id
        AND (
          o.driver_id = auth.uid()
          OR b.customer_id = auth.uid()
          OR (
            EXISTS (
              SELECT 1 FROM public.admin_users a
              WHERE a.user_id = auth.uid()
            )
            AND COALESCE(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
          )
        )
    );
$function$;

REVOKE ALL ON FUNCTION private.timovo_can_view_booking(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.timovo_can_view_vehicle(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.timovo_can_view_driver_offer(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.timovo_can_view_booking(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.timovo_can_view_vehicle(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.timovo_can_view_driver_offer(uuid) TO authenticated;

DROP POLICY IF EXISTS authenticated_select_combined ON public.bookings;
CREATE POLICY authenticated_select_combined
ON public.bookings
FOR SELECT
TO authenticated
USING (private.timovo_can_view_booking(id));

DROP POLICY IF EXISTS authenticated_select_combined ON public.vehicles;
CREATE POLICY authenticated_select_combined
ON public.vehicles
FOR SELECT
TO authenticated
USING (private.timovo_can_view_vehicle(id));

DROP POLICY IF EXISTS authenticated_select_combined ON public.driver_offers;
CREATE POLICY authenticated_select_combined
ON public.driver_offers
FOR SELECT
TO authenticated
USING (private.timovo_can_view_driver_offer(id));
