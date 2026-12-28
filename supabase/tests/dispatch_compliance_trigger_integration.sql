\set ON_ERROR_STOP on
-- Disposable-only test of the actual dispatch triggers, not hosted compliance data.
BEGIN;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE public.service_cities(id uuid PRIMARY KEY,country text,city text,state text,is_active boolean);
CREATE TABLE public.bookings(id uuid PRIMARY KEY,driver_id uuid,vehicle_id uuid,status text,service_type text,vehicle_type text,city text,state text);
CREATE TABLE public.driver_offers(id uuid PRIMARY KEY,booking_id uuid REFERENCES public.bookings(id));
-- Controlled fixture: no city has verified evidence.
CREATE FUNCTION private.timovo_service_area_compliance_snapshot(uuid,text)
RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT '{"ready":false}'::jsonb $$;
INSERT INTO public.service_cities VALUES ('10000000-0000-4000-8000-000000000001','Nigeria','Ado Ekiti','Ekiti',true);
INSERT INTO public.bookings VALUES ('20000000-0000-4000-8000-000000000001',null,null,'pending','ride','car','Ado Ekiti','Ekiti');
\ir ../migrations/20261223050128_enforce_city_service_compliance_at_dispatch.sql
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
ROLLBACK;
