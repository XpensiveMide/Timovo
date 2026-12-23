-- Seed one booking in each reminder window plus excluded booking types.
INSERT INTO public.bookings(id,customer_id,driver_id,status,scheduled_at) VALUES
 ('10000000-0000-4000-8000-000000000001','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','accepted',now()+interval '24 hours'),
 ('10000000-0000-4000-8000-000000000002','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','arrived',now()+interval '1 hour'),
 ('10000000-0000-4000-8000-000000000003','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','accepted',now()+interval '15 minutes'),
 ('10000000-0000-4000-8000-000000000004','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','pending',now()+interval '15 minutes'),
 ('10000000-0000-4000-8000-000000000005','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',NULL,'accepted',now()+interval '15 minutes'),
 ('10000000-0000-4000-8000-000000000006','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','accepted',NULL);

DO $$
DECLARE v_inserted integer;
BEGIN
  IF (SELECT schedule FROM cron.job WHERE jobname='timovo-scheduled-trip-participant-reminders') <> '* * * * *' THEN
    RAISE EXCEPTION 'scheduled reminder cron is not configured for every minute';
  END IF;

  v_inserted := private.notify_scheduled_booking_participants();
  IF v_inserted <> 6 THEN
    RAISE EXCEPTION 'expected six passenger/driver reminders, inserted %',v_inserted;
  END IF;
  IF (SELECT count(*) FROM public.notifications) <> 6 THEN
    RAISE EXCEPTION 'expected six persisted reminder notifications';
  END IF;
  IF (SELECT count(*) FROM public.notifications WHERE user_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') <> 3 THEN
    RAISE EXCEPTION 'each scheduled passenger must receive three reminders';
  END IF;
  IF (SELECT count(*) FROM public.notifications WHERE user_id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb') <> 3 THEN
    RAISE EXCEPTION 'each assigned driver must receive three reminders';
  END IF;
  IF private.notify_scheduled_booking_participants() <> 0 THEN
    RAISE EXCEPTION 'repeated scheduler run must not duplicate reminders';
  END IF;
  IF (SELECT count(*) FROM public.notifications) <> 6 THEN
    RAISE EXCEPTION 'duplicate notifications were persisted';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.notifications
    WHERE booking_id IN (
      '10000000-0000-4000-8000-000000000004',
      '10000000-0000-4000-8000-000000000005',
      '10000000-0000-4000-8000-000000000006'
    )
  ) THEN
    RAISE EXCEPTION 'pending, unassigned or unscheduled booking received a reminder';
  END IF;
END $$;

SELECT 'scheduled participant reminder tests passed' AS result;
