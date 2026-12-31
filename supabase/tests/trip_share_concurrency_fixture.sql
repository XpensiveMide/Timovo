\set ON_ERROR_STOP on
-- Isolated disposable fixture for the real trip-share creation RPC.
DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE SCHEMA IF NOT EXISTS private;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;

CREATE TABLE public.bookings(
  id uuid PRIMARY KEY,
  customer_id uuid NOT NULL,
  driver_id uuid,
  pickup text,
  destination text,
  city text,
  state text,
  status text NOT NULL,
  service_type text,
  vehicle_type text,
  scheduled_at timestamptz
);
CREATE TABLE public.driver_locations(
  booking_id uuid NOT NULL,
  latitude double precision,
  longitude double precision,
  accuracy_m double precision,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO auth.users(id) VALUES ('11111111-1111-4111-8111-111111111111');
INSERT INTO public.bookings(id,customer_id,driver_id,pickup,destination,city,state,status,service_type,vehicle_type)
SELECT
  md5('timovo-trip-share-booking-'||g)::uuid,
  '11111111-1111-4111-8111-111111111111',
  '22222222-2222-4222-8222-222222222222',
  'Pickup','Destination','Ado-Ekiti','Ekiti','accepted','ride','car'
FROM generate_series(1,21) g;

GRANT USAGE ON SCHEMA auth TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated;
