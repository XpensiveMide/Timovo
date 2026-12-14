-- Restore the table privileges required by the driver's direct upsert flow.
-- RLS remains enabled; existing INSERT/UPDATE policies restrict rows to the
-- authenticated driver's own records. A SECURITY DEFINER trigger additionally
-- requires an approved driver, an active trip assigned to that driver, and
-- enforces a minimum interval between location writes.
GRANT INSERT, UPDATE ON TABLE public.driver_locations TO authenticated;
