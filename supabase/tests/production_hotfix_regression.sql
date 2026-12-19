\set ON_ERROR_STOP on
CREATE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking
BEFORE INSERT ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.notify_dispatch_ready_drivers_of_new_booking();
INSERT INTO public.service_cities VALUES ('Nigeria','Ekiti','Ado-Ekiti',true);
INSERT INTO public.drivers(id,verification_status,is_available,operating_state,operating_city)
VALUES ('11111111-1111-4111-8111-111111111111','approved',true,'Ekiti','Ado-Ekiti');
INSERT INTO public.driver_presence VALUES ('11111111-1111-4111-8111-111111111111',now(),7.6,5.2);
INSERT INTO public.vehicles(id,driver_id,vehicle_type,verification_status) VALUES
 ('22222222-2222-4222-8222-222222222222','11111111-1111-4111-8111-111111111111','motorcycle','approved'),
 ('22222222-2222-4222-8222-222222222223','11111111-1111-4111-8111-111111111111','car','approved');
INSERT INTO public.bookings(customer_id,state,city,vehicle_type,status)
VALUES ('33333333-3333-4333-8333-333333333333','Ekiti','Ado-Ekiti','Motorcycle','pending');
DO $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.notifications WHERE notification_type='driver_new_booking_request') THEN
  RAISE EXCEPTION 'Immediate dispatch did not notify canonical motorcycle driver for Motorcycle label';
 END IF;
END $$;
-- Exercise the scheduled-dispatch worker independently. The immediate-booking
-- trigger intentionally also notifies bookings inside its 30-minute window.
ALTER TABLE public.bookings DISABLE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking;
INSERT INTO public.bookings(customer_id,state,city,vehicle_type,status,scheduled_at)
VALUES ('33333333-3333-4333-8333-333333333333','Ekiti','Ado-Ekiti','Economy car','pending',now()+interval '10 minutes');
ALTER TABLE public.bookings ENABLE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking;
DO $$
DECLARE n integer;
BEGIN
 n:=private.notify_drivers_of_scheduled_bookings_entering_dispatch_window();
 IF n <> 1 THEN RAISE EXCEPTION 'Expected one scheduled dispatch notification, got %',n; END IF;
END $$;
SELECT set_config('request.jwt.claim.sub','44444444-4444-4444-8444-444444444444',false);
SELECT public.customer_open_support_case(NULL,'partnership','Fleet partnership','I would like to discuss a fleet partnership.');
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
DO $$
BEGIN
 BEGIN
  PERFORM public.driver_save_vehicle_access_details(NULL,NULL,NULL,false,NULL,NULL);
  RAISE EXCEPTION 'Expected blank vehicle arrangement to be rejected';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM='Expected blank vehicle arrangement to be rejected' THEN RAISE; END IF;
 END;
END $$;
