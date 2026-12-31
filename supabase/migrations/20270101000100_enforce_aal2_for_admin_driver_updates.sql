-- Restrictive guard for the permissive-policy OR composition on public.drivers.
-- A separate permissive policy containing an AAL2 condition cannot constrain
-- another permissive admin policy. This policy intersects every UPDATE path.
DROP POLICY IF EXISTS timovo_require_aal2_for_admin_driver_updates ON public.drivers;

CREATE POLICY timovo_require_aal2_for_admin_driver_updates
ON public.drivers
AS RESTRICTIVE
FOR UPDATE
TO authenticated
USING (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR (
    COALESCE((SELECT auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    AND private.timovo_session_is_active()
  )
)
WITH CHECK (
  NOT EXISTS (
    SELECT 1 FROM public.admin_users a
    WHERE a.user_id = (SELECT auth.uid())
  )
  OR (
    COALESCE((SELECT auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    AND private.timovo_session_is_active()
  )
);
