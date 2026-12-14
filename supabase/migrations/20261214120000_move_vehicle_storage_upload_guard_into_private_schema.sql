CREATE OR REPLACE FUNCTION private.timovo_storage_can_upload_own_vehicle_document(p_name text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND split_part(coalesce(p_name, ''), '/', 1) = auth.uid()::text
    AND EXISTS (
      SELECT 1
      FROM public.vehicles v
      JOIN public.drivers d ON d.id = v.driver_id
      WHERE v.id::text = split_part(coalesce(p_name, ''), '/', 2)
        AND v.driver_id = auth.uid()
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.admin_users a WHERE a.user_id = auth.uid()
    );
$function$;

REVOKE ALL ON FUNCTION private.timovo_storage_can_upload_own_vehicle_document(text) FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.timovo_storage_can_upload_own_vehicle_document(text) TO authenticated;

DROP POLICY IF EXISTS "Registered non-admin drivers upload own vehicle documents" ON storage.objects;
CREATE POLICY "Registered non-admin drivers upload own vehicle documents"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'vehicle-documents'
  AND private.timovo_storage_can_upload_own_vehicle_document(name)
);

DROP FUNCTION IF EXISTS public.timovo_storage_can_upload_own_vehicle_document(text);