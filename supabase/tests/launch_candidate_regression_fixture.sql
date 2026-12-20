CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT nullif(current_setting('request.jwt.claim.sub', true),'')::uuid
$$;
DO $$ BEGIN CREATE ROLE anon NOLOGIN; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE ROLE authenticated NOLOGIN; EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE public.admin_users(user_id uuid primary key);
CREATE TABLE public.service_cities(country text,state text,city text,is_active boolean);
CREATE TABLE public.drivers(
 id uuid primary key, verification_status text, is_available boolean,
 operating_state text,operating_city text,vehicle_arrangement text,
 partner_vehicle_owner_name text,partner_vehicle_owner_phone text,
 partner_vehicle_permission boolean,rental_provider text,rental_agreement_reference text
);
CREATE TABLE public.driver_presence(driver_id uuid,updated_at timestamptz,latitude double precision,longitude double precision);
CREATE TABLE public.vehicles(id uuid primary key,driver_id uuid,vehicle_type text,verification_status text);
CREATE TABLE public.bookings(
 id uuid primary key default gen_random_uuid(),customer_id uuid,state text,city text,
 vehicle_type text,status text,driver_id uuid,scheduled_at timestamptz
);
CREATE TABLE public.notifications(user_id uuid,booking_id uuid,notification_type text,title text,body text);
CREATE TABLE public.support_cases(
 id uuid primary key default gen_random_uuid(),user_id uuid,booking_id uuid,
 category text,subject text,priority text,case_number bigserial
);
-- Deliberately reproduce the pre-hotfix constraint: partnership is NOT yet allowed.
ALTER TABLE public.support_cases ADD CONSTRAINT support_cases_category_check
 CHECK(category IN ('trip','payment','account','driver','safety','other'));
CREATE TABLE public.support_case_messages(case_id uuid,sender_id uuid,body text);

CREATE OR REPLACE FUNCTION public.driver_has_current_license(uuid) RETURNS boolean
LANGUAGE sql STABLE AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(uuid) RETURNS boolean
LANGUAGE sql STABLE AS $$ SELECT true $$;
