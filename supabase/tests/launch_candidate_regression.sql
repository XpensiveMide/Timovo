\set ON_ERROR_STOP on

-- Dispatch fixture: one eligible motorcycle/car driver, one unavailable driver.
INSERT INTO public.service_cities VALUES ('Nigeria','Ekiti','Ado-Ekiti',true);
INSERT INTO public.drivers(id,verification_status,is_available,operating_state,operating_city)
VALUES
 ('11111111-1111-4111-8111-111111111111','approved',true,'Ekiti','Ado-Ekiti'),
 ('11111111-1111-4111-8111-111111111112','approved',false,'Ekiti','Ado-Ekiti');
INSERT INTO public.driver_presence VALUES
 ('11111111-1111-4111-8111-111111111111',now(),7.6,5.2),
 ('11111111-1111-4111-8111-111111111112',now(),7.6,5.2);
INSERT INTO public.vehicles(id,driver_id,vehicle_type,verification_status) VALUES
 ('22222222-2222-4222-8222-222222222222','11111111-1111-4111-8111-111111111111','motorcycle','approved'),
 ('22222222-2222-4222-8222-222222222223','11111111-1111-4111-8111-111111111111','car','approved'),
 ('22222222-2222-4222-8222-222222222224','11111111-1111-4111-8111-111111111112','motorcycle','approved');

CREATE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking
BEFORE INSERT ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.notify_dispatch_ready_drivers_of_new_booking();

INSERT INTO public.bookings(customer_id,state,city,vehicle_type,status)
VALUES ('33333333-3333-4333-8333-333333333333','Ekiti','Ado-Ekiti','Motorcycle','pending');

DO $$
DECLARE v_booking uuid;
BEGIN
 SELECT id INTO v_booking FROM public.bookings WHERE vehicle_type='Motorcycle' AND scheduled_at IS NULL LIMIT 1;
 IF (SELECT count(*) FROM public.notifications
     WHERE booking_id=v_booking AND notification_type='driver_new_booking_request') <> 1 THEN
   RAISE EXCEPTION 'Immediate dispatch must notify exactly one eligible driver';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.notifications
     WHERE booking_id=v_booking AND user_id='11111111-1111-4111-8111-111111111111'
       AND notification_type='driver_new_booking_request') THEN
   RAISE EXCEPTION 'Immediate dispatch notified the wrong driver or category';
 END IF;
 IF EXISTS (SELECT 1 FROM public.notifications
     WHERE booking_id=v_booking AND user_id='11111111-1111-4111-8111-111111111112') THEN
   RAISE EXCEPTION 'Unavailable driver received an immediate dispatch notification';
 END IF;
END $$;

-- Test the scheduled worker independently from the immediate insert trigger.
ALTER TABLE public.bookings DISABLE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking;
INSERT INTO public.bookings(customer_id,state,city,vehicle_type,status,scheduled_at)
VALUES ('33333333-3333-4333-8333-333333333333','Ekiti','Ado-Ekiti','Economy car','pending',now()+interval '10 minutes');
ALTER TABLE public.bookings ENABLE TRIGGER trg_notify_dispatch_ready_drivers_of_new_booking;
DO $$
DECLARE v_count integer; v_booking uuid;
BEGIN
 SELECT id INTO v_booking FROM public.bookings WHERE vehicle_type='Economy car';
 v_count:=private.notify_drivers_of_scheduled_bookings_entering_dispatch_window();
 IF v_count <> 1 THEN RAISE EXCEPTION 'Expected one eligible scheduled notification, got %',v_count; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.notifications
     WHERE booking_id=v_booking AND user_id='11111111-1111-4111-8111-111111111111'
       AND notification_type='driver_scheduled_booking_request') THEN
   RAISE EXCEPTION 'Scheduled dispatch did not notify the correct driver/category';
 END IF;
 IF EXISTS (SELECT 1 FROM public.notifications
     WHERE booking_id=v_booking AND user_id='11111111-1111-4111-8111-111111111112') THEN
   RAISE EXCEPTION 'Unavailable driver received a scheduled notification';
 END IF;
END $$;

-- Partnership must be rejected by the old constraint and accepted after migration.
DO $$
BEGIN
 BEGIN
   INSERT INTO public.support_cases(user_id,category,subject,priority)
   VALUES ('44444444-4444-4444-8444-444444444444','partnership','Before migration','normal');
   RAISE EXCEPTION 'Pre-migration partnership category unexpectedly succeeded';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
END $$;

INSERT INTO public.admin_users(user_id) VALUES ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
SELECT set_config('request.jwt.claim.sub','44444444-4444-4444-8444-444444444444',false);
SELECT public.customer_open_support_case(NULL,'partnership','Fleet partnership','I would like to discuss a fleet partnership.');
DO $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.support_cases WHERE category='partnership'
     AND user_id='44444444-4444-4444-8444-444444444444') THEN
   RAISE EXCEPTION 'Partnership support case was not persisted';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.support_case_messages m
     JOIN public.support_cases c ON c.id=m.case_id
     WHERE c.category='partnership' AND m.sender_id=c.user_id) THEN
   RAISE EXCEPTION 'Partnership opening message was not persisted';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.notifications
     WHERE user_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' AND notification_type='new_support_case') THEN
   RAISE EXCEPTION 'Admin support notification was not created';
 END IF;
END $$;

-- Vehicle arrangement: valid choices save; blank, anonymous and admin calls reject.
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
DO $$
DECLARE v jsonb;
BEGIN
 v:=public.driver_save_vehicle_access_details('own_vehicle');
 IF v->>'vehicle_arrangement' <> 'own_vehicle' THEN RAISE EXCEPTION 'own_vehicle did not persist'; END IF;
 v:=public.driver_save_vehicle_access_details('no_vehicle');
 IF v->>'vehicle_arrangement' <> 'no_vehicle' THEN RAISE EXCEPTION 'no_vehicle did not persist'; END IF;
 v:=public.driver_save_vehicle_access_details('partner_vehicle','Partner Owner','08012345678',true);
 IF v->>'vehicle_arrangement' <> 'partner_vehicle' OR v->>'partner_vehicle_permission' <> 'true'
   THEN RAISE EXCEPTION 'partner_vehicle details did not persist'; END IF;
 v:=public.driver_save_vehicle_access_details('rented_leased',NULL,NULL,false,'Rental Provider','AG-123');
 IF v->>'vehicle_arrangement' <> 'rented_leased' OR v->>'rental_provider' <> 'Rental Provider'
   THEN RAISE EXCEPTION 'rented_leased details did not persist'; END IF;
 BEGIN
   PERFORM public.driver_save_vehicle_access_details('   ');
   RAISE EXCEPTION 'Blank arrangement unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
   IF SQLERRM='Blank arrangement unexpectedly succeeded' THEN RAISE; END IF;
 END;
END $$;

SELECT set_config('request.jwt.claim.sub','',false);
DO $$
BEGIN
 BEGIN
   PERFORM public.driver_save_vehicle_access_details('own_vehicle');
   RAISE EXCEPTION 'Anonymous arrangement call unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
   IF SQLERRM='Anonymous arrangement call unexpectedly succeeded' THEN RAISE; END IF;
 END;
END $$;

SELECT set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',false);
DO $$
BEGIN
 BEGIN
   PERFORM public.driver_save_vehicle_access_details('own_vehicle');
   RAISE EXCEPTION 'Administrator arrangement call unexpectedly succeeded';
 EXCEPTION WHEN raise_exception THEN
   IF SQLERRM='Administrator arrangement call unexpectedly succeeded' THEN RAISE; END IF;
 END;
END $$;

SELECT 'TIMOVO candidate regression suite passed' AS result;
