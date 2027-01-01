DROP POLICY IF EXISTS "Drivers submit own verification documents" ON public.driver_verification_documents;
DROP POLICY IF EXISTS "Registered non-admin drivers submit own verification documents" ON public.driver_verification_documents;
CREATE POLICY "Registered non-admin drivers submit own verification documents"
ON public.driver_verification_documents
FOR INSERT TO authenticated
WITH CHECK (
  driver_id = (SELECT auth.uid())
  AND review_status = 'pending'
  AND reviewed_at IS NULL
  AND reviewed_by IS NULL
  AND review_note IS NULL
  AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid()))
  AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "Drivers add own vehicles" ON public.vehicles;
DROP POLICY IF EXISTS "Registered non-admin drivers add own vehicles" ON public.vehicles;
CREATE POLICY "Registered non-admin drivers add own vehicles"
ON public.vehicles
FOR INSERT TO authenticated
WITH CHECK (
  driver_id = (SELECT auth.uid())
  AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid()))
  AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "Drivers submit own vehicle documents" ON public.vehicle_verification_documents;
DROP POLICY IF EXISTS "Registered non-admin drivers submit own vehicle documents" ON public.vehicle_verification_documents;
CREATE POLICY "Registered non-admin drivers submit own vehicle documents"
ON public.vehicle_verification_documents
FOR INSERT TO authenticated
WITH CHECK (
  driver_id = (SELECT auth.uid())
  AND review_status = 'pending'
  AND reviewed_at IS NULL
  AND reviewed_by IS NULL
  AND review_note IS NULL
  AND EXISTS (
    SELECT 1 FROM public.drivers d
    JOIN public.vehicles v ON v.driver_id = d.id
    WHERE d.id = (SELECT auth.uid())
      AND v.id = vehicle_verification_documents.vehicle_id
  )
  AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "Drivers upload own documents" ON storage.objects;
DROP POLICY IF EXISTS "Registered non-admin drivers upload own documents" ON storage.objects;
CREATE POLICY "Registered non-admin drivers upload own documents"
ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'driver-documents'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  AND EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = (SELECT auth.uid()))
  AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "Drivers upload own vehicle documents" ON storage.objects;
DROP POLICY IF EXISTS "Registered non-admin drivers upload own vehicle documents" ON storage.objects;
CREATE POLICY "Registered non-admin drivers upload own vehicle documents"
ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'vehicle-documents'
  AND split_part(name, '/', 1) = (SELECT auth.uid())::text
  AND EXISTS (
    SELECT 1 FROM public.vehicles v
    JOIN public.drivers d ON d.id = v.driver_id
    WHERE v.id::text = split_part(name, '/', 2)
      AND v.driver_id = (SELECT auth.uid())
  )
  AND NOT EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = (SELECT auth.uid()))
);