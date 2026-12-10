CREATE POLICY "Available approved drivers view pending bookings"
ON public.bookings
FOR SELECT
TO authenticated
USING (
  status = 'pending'
  AND EXISTS (
    SELECT 1
    FROM public.drivers d
    WHERE d.id = (SELECT auth.uid())
      AND d.verification_status = 'approved'
      AND d.is_available = true
  )
);

