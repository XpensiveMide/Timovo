DROP POLICY IF EXISTS authenticated_select_combined ON public.bookings;

CREATE POLICY authenticated_select_combined
ON public.bookings
FOR SELECT
TO authenticated
USING (
  (
    EXISTS (
      SELECT 1
      FROM public.admin_users a
      WHERE a.user_id = (SELECT auth.uid())
    )
    AND COALESCE((SELECT auth.jwt())->>'aal','aal1') = 'aal2'
  )
  OR customer_id = (SELECT auth.uid())
  OR driver_id = (SELECT auth.uid())
  OR (
    status = 'pending'
    AND (
      scheduled_at IS NULL
      OR (
        scheduled_at >= now()
        AND scheduled_at <= now() + interval '30 minutes'
      )
    )
    AND EXISTS (
      SELECT 1
      FROM public.drivers d
      JOIN public.service_cities s
        ON lower(s.state) = lower(d.operating_state)
       AND lower(s.city) = lower(d.operating_city)
       AND s.country = 'Nigeria'
       AND s.is_active = true
      WHERE d.id = (SELECT auth.uid())
        AND d.verification_status = 'approved'
        AND d.is_available = true
        AND public.driver_has_current_license(d.id)
        AND d.vehicle_arrangement IN ('own_vehicle','partner_vehicle','rented_leased')
        AND lower(d.operating_state) = lower(bookings.state)
        AND lower(d.operating_city) = lower(bookings.city)
        AND EXISTS (
          SELECT 1
          FROM public.vehicles v
          WHERE v.driver_id = d.id
            AND v.verification_status = 'approved'
            AND public.vehicle_has_current_documents(v.id)
        )
    )
  )
);
