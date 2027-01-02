\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE public.service_cities(
 id uuid primary key, city text not null, state text not null,
 country text not null, is_active boolean not null
);
CREATE TABLE public.drivers(
 id uuid primary key, is_available boolean not null default false,
 operating_city text not null, operating_state text not null
);
CREATE TABLE public.vehicles(
 id uuid primary key, driver_id uuid not null,
 vehicle_type text not null, verification_status text not null
);
CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION private.timovo_service_area_dispatch_approved(
 p_city text,p_state text,p_service_mode text
) RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT lower(btrim(p_city))='ado-ekiti'
    AND lower(btrim(p_state))='ekiti'
    AND p_service_mode='car_ride'
$$;
INSERT INTO public.service_cities VALUES
 ('10000000-0000-4000-8000-000000000001','Ado-Ekiti','Ekiti','Nigeria',true),
 ('10000000-0000-4000-8000-000000000002','Lagos','Lagos','Nigeria',true);
INSERT INTO public.drivers VALUES
 ('20000000-0000-4000-8000-000000000001',true,'Ado-Ekiti','Ekiti');
INSERT INTO public.vehicles VALUES
 ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','car','approved');

\ir ../migrations/20270101001100_revalidate_online_driver_when_operating_area_changes.sql

DO $test$
DECLARE v_blocked boolean;
BEGIN
 v_blocked:=false;
 BEGIN
  UPDATE public.drivers SET operating_city='Lagos',operating_state='Lagos'
  WHERE id='20000000-0000-4000-8000-000000000001';
 EXCEPTION WHEN raise_exception THEN
  v_blocked:=true;
 END;
 IF NOT v_blocked THEN
  RAISE EXCEPTION 'An online driver must not move into an uncleared city';
 END IF;

 -- An offline driver may change their operating area, but cannot then go online there.
 UPDATE public.drivers SET is_available=false,operating_city='Lagos',operating_state='Lagos'
 WHERE id='20000000-0000-4000-8000-000000000001';
 v_blocked:=false;
 BEGIN
  UPDATE public.drivers SET is_available=true
  WHERE id='20000000-0000-4000-8000-000000000001';
 EXCEPTION WHEN raise_exception THEN
  v_blocked:=true;
 END;
 IF NOT v_blocked THEN
  RAISE EXCEPTION 'An offline driver must not activate in an uncleared city';
 END IF;

 -- Returning to the approved city permits online activation.
 UPDATE public.drivers SET operating_city='Ado-Ekiti',operating_state='Ekiti'
 WHERE id='20000000-0000-4000-8000-000000000001';
 UPDATE public.drivers SET is_available=true
 WHERE id='20000000-0000-4000-8000-000000000001';
 IF NOT (SELECT is_available FROM public.drivers
         WHERE id='20000000-0000-4000-8000-000000000001') THEN
  RAISE EXCEPTION 'A driver with an approved city and vehicle should be allowed online';
 END IF;
END
$test$;
ROLLBACK;
