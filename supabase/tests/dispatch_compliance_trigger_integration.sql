\set ON_ERROR_STOP on
-- Disposable-only test of the actual dispatch triggers, not hosted compliance data.
BEGIN;
DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname='anon') THEN
    EXECUTE 'CREATE ROLE anon NOLOGIN';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname='authenticated') THEN
    EXECUTE 'CREATE ROLE authenticated NOLOGIN';
  END IF;
END
$roles$;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE public.service_cities(id uuid PRIMARY KEY,country text,city text,state text,is_active boolean);
CREATE TABLE public.bookings(id uuid PRIMARY KEY,driver_id uuid,vehicle_id uuid,status text,service_type text,vehicle_type text,city text,state text,customer_id uuid,scheduled_at timestamptz);
CREATE TABLE public.driver_offers(id uuid PRIMARY KEY,booking_id uuid REFERENCES public.bookings(id));
CREATE TABLE public.drivers(
  id uuid PRIMARY KEY,
  is_available boolean NOT NULL DEFAULT false,
  operating_state text,
  operating_city text,
  verification_status text NOT NULL DEFAULT 'approved'
);
CREATE TABLE public.vehicles(
  id uuid PRIMARY KEY,
  driver_id uuid NOT NULL REFERENCES public.drivers(id),
  verification_status text NOT NULL,
  vehicle_type text NOT NULL
);
CREATE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $function$ SELECT true $function$;
CREATE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $function$ SELECT true $function$;
CREATE TABLE public.driver_presence(driver_id uuid,updated_at timestamptz,latitude double precision,longitude double precision);
-- Mirror the hosted driver-offline cleanup trigger used by production.
CREATE FUNCTION public.clear_driver_presence_when_unavailable()
RETURNS trigger LANGUAGE plpgsql AS $function$
BEGIN
  IF NEW.is_available IS DISTINCT FROM true
     OR NEW.verification_status IS DISTINCT FROM 'approved' THEN
    DELETE FROM public.driver_presence WHERE driver_id=NEW.id;
  END IF;
  RETURN NEW;
END
$function$;
CREATE TRIGGER trg_clear_driver_presence_when_unavailable
AFTER UPDATE OF is_available,verification_status ON public.drivers
FOR EACH ROW
WHEN (OLD.is_available IS DISTINCT FROM NEW.is_available
   OR OLD.verification_status IS DISTINCT FROM NEW.verification_status)
EXECUTE FUNCTION public.clear_driver_presence_when_unavailable();
CREATE TABLE public.notifications(user_id uuid,booking_id uuid,notification_type text,title text,body text);
CREATE FUNCTION public.test_fail_one_driver_notification()
RETURNS trigger LANGUAGE plpgsql AS $function$
BEGIN
  IF NEW.booking_id='20000000-0000-4000-8000-000000000013' THEN
    RAISE EXCEPTION 'Simulated notification persistence outage';
  END IF;
  RETURN NEW;
END
$function$;
CREATE TRIGGER test_fail_one_driver_notification
BEFORE INSERT ON public.notifications
FOR EACH ROW EXECUTE FUNCTION public.test_fail_one_driver_notification();
-- Controlled fixture lets the test revoke and restore a city's evidence.
CREATE TABLE public.service_area_compliance(service_city_id uuid REFERENCES public.service_cities(id),service_mode text NOT NULL,ready boolean NOT NULL DEFAULT false,PRIMARY KEY(service_city_id,service_mode));
CREATE FUNCTION private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
RETURNS jsonb LANGUAGE sql STABLE AS $function$
  SELECT jsonb_build_object('ready',coalesce((SELECT ready FROM public.service_area_compliance WHERE service_city_id=p_city_id AND service_mode=p_service_mode),false))
$function$;
INSERT INTO public.service_cities VALUES ('10000000-0000-4000-8000-000000000001','Nigeria','Ado Ekiti','Ekiti',true);
INSERT INTO public.bookings(id,driver_id,vehicle_id,status,service_type,vehicle_type,city,state,customer_id,scheduled_at) VALUES ('20000000-0000-4000-8000-000000000001',null,null,'pending','ride','car','Ado Ekiti','Ekiti','60000000-0000-4000-8000-000000000001',null);
\ir ../migrations/20261223050128_enforce_city_service_compliance_at_dispatch.sql
\ir ../migrations/20261230160000_gate_driver_online_status_on_service_compliance.sql
\ir ../migrations/20261231001000_gate_new_booking_notifications_on_service_compliance.sql
\ir ../migrations/20261231002000_offline_drivers_when_service_compliance_is_revoked.sql
CREATE TRIGGER test_notify_dispatch_ready_drivers_of_new_booking AFTER INSERT ON public.bookings FOR EACH ROW EXECUTE FUNCTION public.notify_dispatch_ready_drivers_of_new_booking();
INSERT INTO public.drivers(id,is_available,operating_state,operating_city)
VALUES ('40000000-0000-4000-8000-000000000011',false,'Ekiti','Ado Ekiti');
INSERT INTO public.vehicles(id,driver_id,verification_status,vehicle_type)
VALUES ('50000000-0000-4000-8000-000000000011',
        '40000000-0000-4000-8000-000000000011','approved','car');

DO $test$
BEGIN
  IF private.timovo_service_area_dispatch_approved('Ado Ekiti','Ekiti','car_ride') IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'Unverified city incorrectly approved';
  END IF;
  BEGIN
    INSERT INTO public.driver_offers VALUES ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001');
    RAISE EXCEPTION 'Unverified city allowed an offer';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'TIMOVO has not approved this service%' THEN RAISE; END IF;
  END;
  BEGIN
    UPDATE public.bookings SET driver_id='40000000-0000-4000-8000-000000000001',status='accepted'
    WHERE id='20000000-0000-4000-8000-000000000001';
    RAISE EXCEPTION 'Unverified city allowed assignment';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'TIMOVO cannot assign a driver here yet%' THEN RAISE; END IF;
  END;
  IF EXISTS(SELECT 1 FROM public.driver_offers) OR EXISTS(SELECT 1 FROM public.bookings WHERE driver_id IS NOT NULL) THEN
    RAISE EXCEPTION 'Blocked dispatch left persistent state';
  END IF;
END
$test$;

-- New-booking notifications must also remain silent while the service is unapproved.
INSERT INTO public.driver_presence(driver_id,updated_at,latitude,longitude)
VALUES ('40000000-0000-4000-8000-000000000011',now(),6.6,4.9);
INSERT INTO public.bookings(id,status,service_type,vehicle_type,city,state,customer_id)
VALUES ('20000000-0000-4000-8000-000000000011','pending','ride','car','Ado Ekiti','Ekiti',
        '60000000-0000-4000-8000-000000000011');
DO $notification_denied$
BEGIN
  IF EXISTS (SELECT 1 FROM public.notifications WHERE booking_id='20000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Unapproved service generated a driver dispatch notification';
  END IF;
END
$notification_denied$;

-- Driver availability must be denied before the matching city/service evidence exists.
DO $driver_online_denied$
BEGIN
  BEGIN
    UPDATE public.drivers SET is_available=true
    WHERE id='40000000-0000-4000-8000-000000000011';
    RAISE EXCEPTION 'Driver went online without city/service compliance';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Driver went online without city/service compliance' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'You cannot go online until your operating city%' THEN RAISE; END IF;
  END;
  IF (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Denied online transition changed driver availability';
  END IF;
END
$driver_online_denied$;

-- The same city may lose approval after assignment. The final trip-start
-- transition must recheck evidence and fail closed until it is restored.
INSERT INTO public.service_area_compliance(service_city_id,service_mode,ready)
VALUES ('10000000-0000-4000-8000-000000000001','car_ride',true);
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000011';

-- An already-assigned trip must retain live location while compliance changes.
INSERT INTO public.drivers(id,is_available,operating_state,operating_city)
VALUES ('40000000-0000-4000-8000-000000000014',false,'Ekiti','Ado Ekiti');
INSERT INTO public.vehicles(id,driver_id,verification_status,vehicle_type)
VALUES ('50000000-0000-4000-8000-000000000014',
        '40000000-0000-4000-8000-000000000014','approved','car');
INSERT INTO public.driver_presence(driver_id,updated_at,latitude,longitude)
VALUES ('40000000-0000-4000-8000-000000000014',now(),6.6,4.9);
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000014';
INSERT INTO public.bookings(id,driver_id,status,service_type,vehicle_type,city,state,customer_id)
VALUES ('20000000-0000-4000-8000-000000000014',
        '40000000-0000-4000-8000-000000000014','in_progress','ride','car','Ado Ekiti','Ekiti',
        '60000000-0000-4000-8000-000000000014');
DO $driver_online_allowed$
BEGIN
  IF NOT (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Driver could not go online after matching car-ride compliance was approved';
  END IF;
END
$driver_online_allowed$;

-- Revoking car-ride evidence immediately takes an already-online car driver offline.
UPDATE public.service_area_compliance SET ready=false
WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
DO $car_driver_offline_after_revocation$
BEGIN
  IF (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Driver remained online after car-ride compliance was revoked';
  END IF;
END
$car_driver_offline_after_revocation$;
DO $active_trip_presence_preserved$
BEGIN
  IF NOT (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000014') THEN
    RAISE EXCEPTION 'Compliance revocation interrupted an active-trip driver availability state';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_presence WHERE driver_id='40000000-0000-4000-8000-000000000014') THEN
    RAISE EXCEPTION 'Compliance revocation cleared live location during an active trip';
  END IF;
END
$active_trip_presence_preserved$;
UPDATE public.service_area_compliance SET ready=true
WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000011';
-- Going back online requires a fresh presence heartbeat after offline cleanup.
INSERT INTO public.driver_presence(driver_id,updated_at,latitude,longitude)
VALUES ('40000000-0000-4000-8000-000000000011',now(),6.6,4.9);

INSERT INTO public.bookings(id,status,service_type,vehicle_type,city,state,customer_id)
VALUES ('20000000-0000-4000-8000-000000000012','pending','ride','car','Ado Ekiti','Ekiti',
        '60000000-0000-4000-8000-000000000012');
DO $notification_allowed$
BEGIN
  IF (SELECT count(*) FROM public.notifications WHERE booking_id='20000000-0000-4000-8000-000000000012'
      AND notification_type='driver_new_booking_request') <> 1 THEN
    RAISE EXCEPTION 'Approved service did not notify the eligible nearby driver';
  END IF;
END
$notification_allowed$;

-- Notification storage failure must not roll back a valid passenger booking.
INSERT INTO public.bookings(id,status,service_type,vehicle_type,city,state,customer_id)
VALUES ('20000000-0000-4000-8000-000000000013','pending','ride','car','Ado Ekiti','Ekiti',
        '60000000-0000-4000-8000-000000000013');
DO $booking_survives_notification_failure$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000013') THEN
    RAISE EXCEPTION 'Notification failure incorrectly prevented passenger booking creation';
  END IF;
  IF EXISTS (SELECT 1 FROM public.notifications WHERE booking_id='20000000-0000-4000-8000-000000000013') THEN
    RAISE EXCEPTION 'Failed notification unexpectedly persisted';
  END IF;
END
$booking_survives_notification_failure$;

INSERT INTO public.bookings(id,driver_id,vehicle_id,status,service_type,vehicle_type,city,state)
VALUES ('20000000-0000-4000-8000-000000000002',
        '40000000-0000-4000-8000-000000000001',
        '50000000-0000-4000-8000-000000000001',
        'arrived','ride','car','Ado Ekiti','Ekiti');
\ir ../migrations/20261229200000_require_current_service_area_compliance_before_trip_start.sql
UPDATE public.service_area_compliance SET ready=false
WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
DO $trip_start_compliance$
BEGIN
  BEGIN
    UPDATE public.bookings SET status='in_progress'
    WHERE id='20000000-0000-4000-8000-000000000002';
    RAISE EXCEPTION 'Trip started after city/service approval was revoked';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Trip started after city/service approval was revoked' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'TIMOVO service approval for this city is no longer current%' THEN RAISE; END IF;
  END;
  IF (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000002') <> 'arrived' THEN
    RAISE EXCEPTION 'Blocked trip-start transition changed the booking state';
  END IF;
END
$trip_start_compliance$;
UPDATE public.service_area_compliance SET ready=true
WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
UPDATE public.bookings SET status='in_progress'
WHERE id='20000000-0000-4000-8000-000000000002';
DO $trip_start_allowed$
BEGIN
  IF (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000002') <> 'in_progress' THEN
    RAISE EXCEPTION 'Trip did not start after service approval was restored';
  END IF;
END
$trip_start_allowed$;

-- Car-ride approval must not silently authorize motorcycle parcel operations.
INSERT INTO public.bookings(id,driver_id,vehicle_id,status,service_type,vehicle_type,city,state)
VALUES ('20000000-0000-4000-8000-000000000003',
        '40000000-0000-4000-8000-000000000001',
        '50000000-0000-4000-8000-000000000001',
        'arrived','express','motorcycle','Ado Ekiti','Ekiti');
DO $parcel_mode_denied$
BEGIN
  BEGIN
    UPDATE public.bookings SET status='in_progress'
    WHERE id='20000000-0000-4000-8000-000000000003';
    RAISE EXCEPTION 'Car-ride approval incorrectly authorized motorcycle parcel trip';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Car-ride approval incorrectly authorized motorcycle parcel trip' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'TIMOVO service approval for this city is no longer current%' THEN RAISE; END IF;
  END;
END
$parcel_mode_denied$;
INSERT INTO public.drivers(id,is_available,operating_state,operating_city)
VALUES ('40000000-0000-4000-8000-000000000013',false,'Ekiti','Ado Ekiti');
INSERT INTO public.vehicles(id,driver_id,verification_status,vehicle_type)
VALUES ('50000000-0000-4000-8000-000000000013',
        '40000000-0000-4000-8000-000000000013','approved','motorcycle');
DO $motorcycle_online_requires_own_mode$
BEGIN
  BEGIN
    UPDATE public.drivers SET is_available=true
    WHERE id='40000000-0000-4000-8000-000000000013';
    RAISE EXCEPTION 'Car-ride approval incorrectly allowed motorcycle driver online';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='Car-ride approval incorrectly allowed motorcycle driver online' THEN RAISE; END IF;
    IF SQLERRM NOT LIKE 'You cannot go online until your operating city%' THEN RAISE; END IF;
  END;
END
$motorcycle_online_requires_own_mode$;

INSERT INTO public.service_area_compliance(service_city_id,service_mode,ready)
VALUES ('10000000-0000-4000-8000-000000000001','motorcycle_parcel',true);
UPDATE public.bookings SET status='in_progress'
WHERE id='20000000-0000-4000-8000-000000000003';
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000013';
DO $motorcycle_online_allowed$
BEGIN
  IF NOT (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000013') THEN
    RAISE EXCEPTION 'Motorcycle driver could not go online after motorcycle-parcel approval';
  END IF;
END
$motorcycle_online_allowed$;

-- Moving compliance evidence must reconcile both the old and new city.
INSERT INTO public.service_cities(id,country,city,state,is_active)
VALUES ('10000000-0000-4000-8000-000000000002','Nigeria','Ibadan','Oyo',true);
UPDATE public.drivers SET operating_city='Ibadan',operating_state='Oyo'
WHERE id='40000000-0000-4000-8000-000000000011';
DO $driver_city_change_offlines_driver$
BEGIN
  IF (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Driver remained online after moving to a city without car-ride approval';
  END IF;
END
$driver_city_change_offlines_driver$;
UPDATE public.drivers SET operating_city='Ado Ekiti',operating_state='Ekiti'
WHERE id='40000000-0000-4000-8000-000000000011';
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000011';
UPDATE public.service_area_compliance
SET service_city_id='10000000-0000-4000-8000-000000000002'
WHERE service_city_id='10000000-0000-4000-8000-000000000001'
  AND service_mode='motorcycle_parcel';
DO $reassigned_compliance_offlines_old_city$
BEGIN
  IF (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000013') THEN
    RAISE EXCEPTION 'Motorcycle driver remained online in the old city after its approval moved';
  END IF;
  IF NOT (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000011') THEN
    RAISE EXCEPTION 'Car driver was taken offline despite retaining independent car-ride approval';
  END IF;
END
$reassigned_compliance_offlines_old_city$;
UPDATE public.service_area_compliance
SET service_city_id='10000000-0000-4000-8000-000000000001'
WHERE service_city_id='10000000-0000-4000-8000-000000000002'
  AND service_mode='motorcycle_parcel';
UPDATE public.drivers SET is_available=true
WHERE id='40000000-0000-4000-8000-000000000013';


DO $parcel_mode_allowed$
BEGIN
  IF (SELECT status FROM public.bookings WHERE id='20000000-0000-4000-8000-000000000003') <> 'in_progress' THEN
    RAISE EXCEPTION 'Motorcycle parcel trip did not start after its own approval was added';
  END IF;
END
$parcel_mode_allowed$;

-- Revocation must not strand a trip already in progress.
UPDATE public.service_area_compliance SET ready=false;
UPDATE public.service_cities SET is_active=false
WHERE id='10000000-0000-4000-8000-000000000001';
DO $city_deactivation_offlines_drivers$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.drivers d
    WHERE d.is_available IS TRUE
      AND NOT EXISTS (SELECT 1 FROM public.bookings b WHERE b.driver_id=d.id AND b.status IN ('accepted','arrived','in_progress'))
  ) THEN
    RAISE EXCEPTION 'A driver without an active trip remained online after city deactivation';
  END IF;
  IF NOT (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000014') THEN
    RAISE EXCEPTION 'City deactivation interrupted an active-trip driver';
  END IF;
END
$city_deactivation_offlines_drivers$;
UPDATE public.bookings SET status='completed'
WHERE id IN ('20000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000014');
DO $active_trip_offline_after_completion$
BEGIN
  IF (SELECT is_available FROM public.drivers WHERE id='40000000-0000-4000-8000-000000000014') THEN
    RAISE EXCEPTION 'Driver remained online after active trip ended in an unapproved city';
  END IF;
  IF EXISTS (SELECT 1 FROM public.driver_presence WHERE driver_id='40000000-0000-4000-8000-000000000014') THEN
    RAISE EXCEPTION 'Driver presence was not cleared after trip completion and compliance revocation';
  END IF;
END
$active_trip_offline_after_completion$;
DO $completion_after_revocation$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.bookings
    WHERE id IN ('20000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000003')
      AND status <> 'completed'
  ) THEN RAISE EXCEPTION 'Revocation stranded an already-started trip'; END IF;
END
$completion_after_revocation$;

-- Unsupported service/vehicle combinations cannot bypass the final start gate.
INSERT INTO public.bookings(id,driver_id,vehicle_id,status,service_type,vehicle_type,city,state)
VALUES ('20000000-0000-4000-8000-000000000004',
        '40000000-0000-4000-8000-000000000001',
        '50000000-0000-4000-8000-000000000001',
        'arrived','ride','motorcycle','Ado Ekiti','Ekiti');
DO $unsupported_mode$
BEGIN
  BEGIN
    UPDATE public.bookings SET status='in_progress'
    WHERE id='20000000-0000-4000-8000-000000000004';
    RAISE EXCEPTION 'Unsupported combination started';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'This TIMOVO service and vehicle combination is not enabled for trip start%' THEN RAISE; END IF;
  END;
END
$unsupported_mode$;

ROLLBACK;
