-- Disposable PostgreSQL fixture for the real TIMOVO pickup-PIN migration.
-- This schema is intentionally isolated from hosted production.
\set ON_ERROR_STOP on
DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role NOLOGIN; END IF;
END
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid
LANGUAGE sql STABLE
SET search_path=''
AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub', true),'')::uuid
$$;
GRANT USAGE ON SCHEMA auth TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated;

CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.drivers(
  id uuid PRIMARY KEY,
  verification_status text NOT NULL,
  licence_current boolean NOT NULL DEFAULT true
);
CREATE TABLE public.vehicles(
  id uuid PRIMARY KEY,
  driver_id uuid NOT NULL REFERENCES public.drivers(id),
  verification_status text NOT NULL,
  documents_current boolean NOT NULL DEFAULT true
);
CREATE TABLE public.bookings(
  id uuid PRIMARY KEY,
  customer_id uuid NOT NULL,
  driver_id uuid,
  vehicle_id uuid,
  status text NOT NULL,
  driver_arrived_at timestamptz,
  trip_started_at timestamptz,
  trip_completed_at timestamptz
);

CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce((SELECT d.licence_current FROM public.drivers d WHERE d.id=p_driver_id),false) $$;

CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce((SELECT v.documents_current FROM public.vehicles v WHERE v.id=p_vehicle_id),false) $$;

GRANT SELECT, INSERT, UPDATE ON public.bookings TO authenticated;
GRANT SELECT ON public.drivers, public.vehicles, public.admin_users TO authenticated;
