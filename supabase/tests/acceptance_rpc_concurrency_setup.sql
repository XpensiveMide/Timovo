\\set ON_ERROR_STOP on
UPDATE public.driver_presence SET updated_at=now() WHERE driver_id='55555555-5555-4555-8555-555555555555';

-- Hold the first accepted booking row briefly so the second RPC must wait on
-- the real SELECT ... FOR UPDATE lock in customer_accept_driver_offer.
CREATE OR REPLACE FUNCTION public.test_pause_acceptance_race()
RETURNS trigger LANGUAGE plpgsql SET search_path=''
AS $$
BEGIN
 IF OLD.status='pending' AND NEW.status='accepted' THEN PERFORM pg_sleep(1.5); END IF;
 RETURN NEW;
END;
$$;
CREATE TRIGGER test_pause_acceptance_race_trigger
BEFORE UPDATE OF status ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.test_pause_acceptance_race();
