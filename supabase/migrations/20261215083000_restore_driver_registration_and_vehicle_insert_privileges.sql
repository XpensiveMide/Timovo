-- Restore direct INSERT privileges used by the driver application and
-- registered-vehicle forms. Existing RLS policies limit driver registration
-- to the user's own pending, unavailable record and vehicle creation to that
-- registered driver's own vehicle. BEFORE INSERT triggers enforce safe
-- pending verification state and prevent user-supplied approval metadata.
GRANT INSERT ON TABLE public.drivers TO authenticated;
GRANT INSERT ON TABLE public.vehicles TO authenticated;
