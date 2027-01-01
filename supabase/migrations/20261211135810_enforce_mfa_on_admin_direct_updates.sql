
CREATE POLICY "Require MFA for administrator driver updates"
ON public.drivers
AS RESTRICTIVE
FOR UPDATE
TO authenticated
USING (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR COALESCE((SELECT auth.jwt())->>'aal', 'aal1') = 'aal2'
)
WITH CHECK (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR COALESCE((SELECT auth.jwt())->>'aal', 'aal1') = 'aal2'
);

CREATE POLICY "Require MFA for administrator document updates"
ON public.driver_verification_documents
AS RESTRICTIVE
FOR UPDATE
TO authenticated
USING (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR COALESCE((SELECT auth.jwt())->>'aal', 'aal1') = 'aal2'
)
WITH CHECK (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR COALESCE((SELECT auth.jwt())->>'aal', 'aal1') = 'aal2'
);
