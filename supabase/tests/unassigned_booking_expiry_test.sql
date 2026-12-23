INSERT INTO public.bookings(id,status,driver_id,scheduled_at,created_at) VALUES
 ('20000000-0000-4000-8000-000000000001','pending',NULL,NULL,now()-interval '31 minutes'),
 ('20000000-0000-4000-8000-000000000002','pending',NULL,now()-interval '1 minute',now()-interval '1 day'),
 ('20000000-0000-4000-8000-000000000003','pending',NULL,now()+interval '10 minutes',now()-interval '1 day'),
 ('20000000-0000-4000-8000-000000000004','pending','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',now()-interval '1 minute',now()-interval '1 day'),
 ('20000000-0000-4000-8000-000000000005','accepted',NULL,now()-interval '1 minute',now()-interval '1 day'),
 ('20000000-0000-4000-8000-000000000006','pending',NULL,NULL,now()-interval '29 minutes');

INSERT INTO public.driver_offers(id,booking_id,driver_id,status) VALUES
 ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','cccccccc-cccc-4ccc-8ccc-cccccccccccc','pending'),
 ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','dddddddd-dddd-4ddd-8ddd-dddddddddddd','pending');

DO $$
DECLARE v_expired integer;
BEGIN
  v_expired := private.expire_unassigned_pending_bookings();
  IF v_expired <> 2 THEN
    RAISE EXCEPTION 'expected exactly two expired unassigned bookings, got %',v_expired;
  END IF;

  IF (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000001') <> 'cancelled'
     OR (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000002') <> 'cancelled' THEN
    RAISE EXCEPTION 'overdue immediate and scheduled bookings must expire';
  END IF;

  IF (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000003') <> 'pending'
     OR (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000004') <> 'pending'
     OR (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000005') <> 'accepted'
     OR (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000006') <> 'pending' THEN
    RAISE EXCEPTION 'future, assigned, accepted, or not-yet-expired bookings must remain unchanged';
  END IF;

  IF EXISTS (SELECT 1 FROM public.driver_offers WHERE status='pending') THEN
    RAISE EXCEPTION 'pending offers for expired bookings must be closed';
  END IF;
  IF (SELECT count(*) FROM public.notifications WHERE notification_type='driver_offer_closed') <> 2 THEN
    RAISE EXCEPTION 'each affected driver must receive an offer-closed notification';
  END IF;
  IF private.expire_unassigned_pending_bookings() <> 0 THEN
    RAISE EXCEPTION 'repeated expiry run must be idempotent';
  END IF;
  IF (SELECT count(*) FROM public.notifications WHERE notification_type='driver_offer_closed') <> 2 THEN
    RAISE EXCEPTION 'repeated expiry run must not duplicate notifications';
  END IF;
END $$;

SELECT 'unassigned booking expiry tests passed' AS result;
