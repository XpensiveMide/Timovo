-- Isolated integration test for passenger, driver, offer, vehicle and MFA-admin row visibility.
\set ON_ERROR_STOP on
BEGIN;

DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END;
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb)
$$;

CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.service_cities(
  id uuid PRIMARY KEY, state text NOT NULL, city text NOT NULL,
  country text NOT NULL, is_active boolean NOT NULL
);
CREATE TABLE public.drivers(
  id uuid PRIMARY KEY, verification_status text NOT NULL,
  is_available boolean NOT NULL, operating_state text NOT NULL,
  operating_city text NOT NULL, vehicle_arrangement text NOT NULL
);
CREATE TABLE public.vehicles(
  id uuid PRIMARY KEY, driver_id uuid NOT NULL,
  verification_status text NOT NULL
);
CREATE TABLE public.bookings(
  id uuid PRIMARY KEY, customer_id uuid NOT NULL, driver_id uuid,
  status text NOT NULL, scheduled_at timestamptz,
  state text NOT NULL, city text NOT NULL
);
CREATE TABLE public.driver_offers(
  id uuid PRIMARY KEY, booking_id uuid NOT NULL, driver_id uuid NOT NULL,
  vehicle_id uuid, status text NOT NULL
);
CREATE OR REPLACE FUNCTION public.driver_has_current_license(uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT true $$;

ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_cities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.driver_offers ENABLE ROW LEVEL SECURITY;

-- Table grants expose SELECT only; the migration below supplies the sole
-- permissive visibility policies, so the test cannot bypass them with a fixture policy.
GRANT USAGE ON SCHEMA public,auth,private TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid(),auth.jwt() TO authenticated;
GRANT SELECT ON public.vehicles,public.bookings,public.driver_offers TO authenticated;

INSERT INTO public.service_cities VALUES
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Ekiti','Ado-Ekiti','Nigeria',true);
INSERT INTO public.drivers VALUES
 ('11111111-1111-4111-8111-111111111111','approved',true,'Ekiti','Ado-Ekiti','own_vehicle'),
 ('22222222-2222-4222-8222-222222222222','approved',true,'Ekiti','Ado-Ekiti','own_vehicle'),
 ('33333333-3333-4333-8333-333333333333','pending',true,'Ekiti','Ado-Ekiti','own_vehicle');
INSERT INTO public.vehicles VALUES
 ('aaaaaaaa-1111-4111-8111-111111111111','11111111-1111-4111-8111-111111111111','approved'),
 ('bbbbbbbb-1111-4111-8111-111111111111','22222222-2222-4222-8222-222222222222','approved');
INSERT INTO public.bookings VALUES
 ('10000000-0000-4000-8000-000000000001','aaaaaaaa-0000-4000-8000-000000000001',null,'pending',null,'Ekiti','Ado-Ekiti'),
 ('10000000-0000-4000-8000-000000000002','bbbbbbbb-0000-4000-8000-000000000002','11111111-1111-4111-8111-111111111111','accepted',null,'Ekiti','Ado-Ekiti'),
 ('10000000-0000-4000-8000-000000000003','cccccccc-0000-4000-8000-000000000003',null,'pending',null,'Lagos','Ikeja');
INSERT INTO public.driver_offers VALUES
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','aaaaaaaa-1111-4111-8111-111111111111','pending'),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','22222222-2222-4222-8222-222222222222','bbbbbbbb-1111-4111-8111-111111111111','pending');
INSERT INTO public.admin_users VALUES ('dddddddd-dddd-4ddd-8ddd-dddddddddddd');

\ir ../migrations/20261215000000_break_circular_booking_vehicle_offer_rls.sql

-- Passenger sees own booking and offer/vehicle associated with own pending request,
-- but cannot enumerate another passenger's booking or unrelated driver records.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','aaaaaaaa-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $passenger$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.bookings;
 IF n<>1 THEN RAISE EXCEPTION 'Passenger should see only their own booking; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_offers;
 IF n<>1 THEN RAISE EXCEPTION 'Passenger should see only offers for their booking; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.vehicles;
 IF n<>1 THEN RAISE EXCEPTION 'Passenger should see only the vehicle offered on their booking; saw %',n; END IF;
END
$passenger$;
RESET ROLE;

-- Unrelated passenger must not see another account's booking, offers or vehicles.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $unrelated$
BEGIN
 IF EXISTS(SELECT 1 FROM public.bookings) THEN RAISE EXCEPTION 'Unrelated passenger read bookings'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_offers) THEN RAISE EXCEPTION 'Unrelated passenger read driver offers'; END IF;
 IF EXISTS(SELECT 1 FROM public.vehicles) THEN RAISE EXCEPTION 'Unrelated passenger read vehicles'; END IF;
END
$unrelated$;
RESET ROLE;

-- Assigned driver sees their assigned booking and own offer, not the other driver's offer.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $driver$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.bookings;
 IF n<>2 THEN RAISE EXCEPTION 'Driver should see assigned booking plus eligible local pending booking; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_offers;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only their own offer; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.vehicles;
 IF n<>1 THEN RAISE EXCEPTION 'Driver should see only their own vehicle; saw %',n; END IF;
END
$driver$;
RESET ROLE;

-- Unverified local driver cannot see pending dispatch requests.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $unverified$
BEGIN
 IF EXISTS(SELECT 1 FROM public.bookings WHERE status='pending') THEN
  RAISE EXCEPTION 'Unverified driver saw a pending dispatch request';
 END IF;
END
$unverified$;
RESET ROLE;

-- Admin visibility requires both admin membership and aal2.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',true);
SELECT set_config('request.jwt.claims','{"aal":"aal1"}',true);
DO $admin_low$
BEGIN
 IF EXISTS(SELECT 1 FROM public.bookings) THEN RAISE EXCEPTION 'Admin without MFA read bookings'; END IF;
 IF EXISTS(SELECT 1 FROM public.driver_offers) THEN RAISE EXCEPTION 'Admin without MFA read driver offers'; END IF;
 IF EXISTS(SELECT 1 FROM public.vehicles) THEN RAISE EXCEPTION 'Admin without MFA read vehicles'; END IF;
END
$admin_low$;
SELECT set_config('request.jwt.claims','{"aal":"aal2"}',true);
DO $admin_mfa$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.bookings;
 IF n<>3 THEN RAISE EXCEPTION 'MFA admin should see all fixture bookings; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.driver_offers;
 IF n<>2 THEN RAISE EXCEPTION 'MFA admin should see all fixture driver offers; saw %',n; END IF;
 SELECT count(*) INTO n FROM public.vehicles;
 IF n<>2 THEN RAISE EXCEPTION 'MFA admin should see all fixture vehicles; saw %',n; END IF;
END
$admin_mfa$;
RESET ROLE;

ROLLBACK;
