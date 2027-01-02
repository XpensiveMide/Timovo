DO $migration$
DECLARE
  p record;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, qual
    FROM pg_policies
    WHERE schemaname = 'public'
      AND cmd = 'SELECT'
      AND tablename <> 'drivers'
      AND (policyname LIKE 'Admins can view all %' OR policyname LIKE 'Admins view %')
      AND qual IS NOT NULL
  LOOP
    EXECUTE format(
      'ALTER POLICY %I ON %I.%I USING ((%s) AND (coalesce(auth.jwt()->>''aal'',''aal1'') = ''aal2''))',
      p.policyname, p.schemaname, p.tablename, p.qual
    );
  END LOOP;
END;
$migration$;

ALTER POLICY "Admins and drivers view permitted driver records"
ON public.drivers
USING (
  id = (SELECT auth.uid())
  OR (
    EXISTS (
      SELECT 1 FROM public.admin_users a
      WHERE a.user_id = (SELECT auth.uid())
    )
    AND coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
  )
);

ALTER POLICY "Admins can view all drivers"
ON public.drivers
USING (
  EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  AND coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
);

ALTER POLICY "Admins can view driver documents"
ON storage.objects
USING (
  bucket_id = 'driver-documents'
  AND EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  AND coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
);

ALTER POLICY "Drivers view own vehicle documents storage"
ON storage.objects
USING (
  bucket_id = 'vehicle-documents'
  AND (
    split_part(name, '/', 1) = (SELECT auth.uid())::text
    OR (
      EXISTS (
        SELECT 1 FROM public.admin_users a
        WHERE a.user_id = (SELECT auth.uid())
      )
      AND coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
    )
  )
);