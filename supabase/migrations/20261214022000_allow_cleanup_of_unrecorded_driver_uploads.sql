-- Permit a driver to remove only an upload that failed before its document row was recorded.
-- Existing recorded documents remain protected by their normal review-state rules.
CREATE POLICY "Drivers delete own unrecorded driver document uploads"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'driver-documents'
  AND split_part(name, '/', 1) = (SELECT auth.uid())::text
  AND EXISTS (
    SELECT 1 FROM public.drivers d
    WHERE d.id = (SELECT auth.uid())
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.driver_verification_documents doc
    WHERE doc.object_path = objects.name
      AND doc.driver_id = (SELECT auth.uid())
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
);

CREATE POLICY "Drivers delete own unrecorded vehicle document uploads"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'vehicle-documents'
  AND split_part(name, '/', 1) = (SELECT auth.uid())::text
  AND EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id::text = split_part(objects.name, '/', 2)
      AND v.driver_id = (SELECT auth.uid())
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.vehicle_verification_documents doc
    WHERE doc.object_path = objects.name
      AND doc.driver_id = (SELECT auth.uid())
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
);
