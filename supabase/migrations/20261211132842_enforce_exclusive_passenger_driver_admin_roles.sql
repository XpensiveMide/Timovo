
-- Passenger accounts are the default role. Once an account is registered as a
-- driver or is allow-listed as an administrator, it cannot create passenger bookings.
DROP POLICY IF EXISTS "Customers create their own pending bookings" ON public.bookings;
CREATE POLICY "Passenger accounts create their own pending bookings"
ON public.bookings
FOR INSERT
TO authenticated
WITH CHECK (
  customer_id = (SELECT auth.uid())
  AND status = 'pending'
  AND driver_id IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid())
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())
  )
);

-- An administrator account is reserved for administration and cannot self-register as a driver.
DROP POLICY IF EXISTS "Users can request driver registration" ON public.drivers;
CREATE POLICY "Non-admin users can request driver registration"
ON public.drivers
FOR INSERT
TO authenticated
WITH CHECK (
  id = (SELECT auth.uid())
  AND verification_status = 'pending'
  AND is_available = false
  AND NOT EXISTS (
    SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid())
  )
);

-- Only an existing, approved, online driver account can create driver offers.
DROP POLICY IF EXISTS "Drivers create offers" ON public.driver_offers;
CREATE POLICY "Approved drivers create offers"
ON public.driver_offers
FOR INSERT
TO authenticated
WITH CHECK (
  driver_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.drivers d
    WHERE d.id = (SELECT auth.uid())
      AND d.verification_status = 'approved'
      AND d.is_available = true
  )
);
