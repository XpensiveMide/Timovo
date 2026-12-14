-- Restore the direct INSERT privileges used by driver document submission.
-- Existing RLS INSERT policies limit submissions to the signed-in driver's
-- own driver/vehicle records, pending review state, and non-admin accounts.
-- BEFORE INSERT triggers independently validate ownership, expiry fields and
-- force review metadata into its safe pending state.
GRANT INSERT ON TABLE public.driver_verification_documents TO authenticated;
GRANT INSERT ON TABLE public.vehicle_verification_documents TO authenticated;
