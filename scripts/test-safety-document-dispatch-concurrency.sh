#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
db=timovo_document_race_test
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA private;
DO $$ BEGIN CREATE ROLE anon NOLOGIN; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
DO $$ BEGIN CREATE ROLE authenticated NOLOGIN; EXCEPTION WHEN duplicate_object THEN NULL; END $$;
CREATE TABLE public.drivers(id uuid primary key);
CREATE TABLE public.bookings(id uuid primary key,driver_id uuid,vehicle_id uuid,status text);
CREATE TABLE public.driver_verification_documents(id uuid primary key,driver_id uuid,document_type text,review_status text);
CREATE TABLE public.vehicle_verification_documents(id uuid primary key,driver_id uuid,vehicle_id uuid,document_type text,review_status text);
INSERT INTO public.drivers VALUES ('00000000-0000-0000-0000-000000000001');
SQL
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 -f supabase/migrations/20261229200000_serialize_safety_document_submission_with_dispatch.sql
# Submission wins: acceptance must see pending evidence after obtaining driver lock.
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 <<'SQL' &
BEGIN;
INSERT INTO public.driver_verification_documents VALUES ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','drivers_license','pending');
SELECT pg_sleep(4);
COMMIT;
SQL
pid=$!
sleep 1
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SELECT id FROM public.drivers WHERE id='00000000-0000-0000-0000-000000000001' FOR UPDATE;
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM public.driver_verification_documents WHERE review_status='pending') THEN
 RAISE EXCEPTION 'Dispatch did not see committed pending licence';
 END IF;
END $$;
ROLLBACK;
SQL
wait "$pid"
# Dispatch wins: replacement waits and then fails because trip is assigned.
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 <<'SQL' &
BEGIN;
SELECT id FROM public.drivers WHERE id='00000000-0000-0000-0000-000000000001' FOR UPDATE;
INSERT INTO public.bookings VALUES ('20000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','accepted');
SELECT pg_sleep(4);
COMMIT;
SQL
pid=$!
sleep 1
if psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 -c "INSERT INTO public.vehicle_verification_documents VALUES ('40000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','insurance','pending')" > /tmp/timovo_document_race.log 2>&1; then
 echo "Unsafe replacement unexpectedly succeeded"; exit 1
fi
wait "$pid"
grep -q 'assigned trip' /tmp/timovo_document_race.log
psql -h localhost -U postgres -d "$db" -v ON_ERROR_STOP=1 <<'SQL'
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM public.vehicle_verification_documents) THEN
 RAISE EXCEPTION 'Unsafe replacement persisted';
 END IF;
END $$;
UPDATE public.bookings SET status='completed';
INSERT INTO public.vehicle_verification_documents VALUES ('40000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','insurance','pending');
SQL
echo "Document submission and dispatch lock serialization passed"
