
DROP POLICY IF EXISTS "Users can verify their own admin membership" ON public.admin_users;
DROP POLICY IF EXISTS "Admins view recruitment followups" ON public.driver_recruitment_followups;
DROP POLICY IF EXISTS "Admins view all driver verification documents" ON public.driver_verification_documents;
DROP POLICY IF EXISTS "Admins view trip reviews" ON public.trip_reviews;
DROP POLICY IF EXISTS "Admins view safety reports" ON public.trip_safety_reports;
DROP POLICY IF EXISTS "Admins view all vehicle documents" ON public.vehicle_verification_documents;
DROP POLICY IF EXISTS "Admins view all registered vehicles" ON public.vehicles;
