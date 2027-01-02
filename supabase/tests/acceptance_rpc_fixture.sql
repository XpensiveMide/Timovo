-- Minimal disposable schema for executing the real passenger acceptance RPC.
-- CI applies the production migration after this fixture; no hosted Supabase data is used.
\set ON_ERROR_STOP on
DO $roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
END
$roles$;

CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE SCHEMA IF NOT EXISTS storage;
CREATE TABLE IF NOT EXISTS storage.objects(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),bucket_id text,name text);
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid NOT NULL);
CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE SET search_path=''
AS $jwt$ SELECT jsonb_build_object('session_id',nullif(current_setting('request.jwt.claim.session_id',true),'')) $jwt$;
CREATE OR REPLACE FUNCTION private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=''
AS $compliance$ SELECT jsonb_build_object('ready',coalesce(nullif(current_setting('test.service_area_ready',true),''),'true')='true','service_mode',p_service_mode) $compliance$;
CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
GRANT USAGE ON SCHEMA auth TO authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated;

CREATE TABLE public.admin_users(user_id uuid PRIMARY KEY);
CREATE TABLE public.service_cities(id uuid PRIMARY KEY,city text NOT NULL,state text NOT NULL,country text NOT NULL,is_active boolean NOT NULL);
CREATE TABLE public.drivers(
 id uuid PRIMARY KEY,verification_status text NOT NULL,is_available boolean NOT NULL,
 operating_state text NOT NULL,operating_city text NOT NULL,licence_current boolean NOT NULL DEFAULT true
);
CREATE TABLE public.driver_presence(
 driver_id uuid PRIMARY KEY REFERENCES public.drivers(id),updated_at timestamptz NOT NULL,
 latitude numeric NOT NULL,longitude numeric NOT NULL
);
CREATE TABLE public.vehicles(
 id uuid PRIMARY KEY,driver_id uuid NOT NULL REFERENCES public.drivers(id),
 vehicle_type text NOT NULL,verification_status text NOT NULL,documents_current boolean NOT NULL DEFAULT true
);
CREATE TABLE public.bookings(
 id uuid PRIMARY KEY,customer_id uuid NOT NULL,driver_id uuid,vehicle_id uuid,
 status text NOT NULL,state text NOT NULL,city text NOT NULL,vehicle_type text NOT NULL,service_type text NOT NULL DEFAULT 'ride',
 scheduled_at timestamptz,agreed_fare numeric
);
CREATE TABLE public.driver_offers(
 id uuid PRIMARY KEY,booking_id uuid NOT NULL REFERENCES public.bookings(id),
 driver_id uuid NOT NULL REFERENCES public.drivers(id),vehicle_id uuid,
 offered_fare numeric NOT NULL,status text NOT NULL DEFAULT 'pending'
);
CREATE TABLE public.notifications(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,user_id uuid NOT NULL,booking_id uuid NOT NULL,
 notification_type text NOT NULL,title text NOT NULL,body text NOT NULL
);

CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce((SELECT d.licence_current FROM public.drivers d WHERE d.id=p_driver_id),false) $$;
CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=''
AS $$ SELECT coalesce((SELECT v.documents_current FROM public.vehicles v WHERE v.id=p_vehicle_id),false) $$;

CREATE OR REPLACE FUNCTION public.timovo_protect_accepted_booking_assignment()
RETURNS trigger LANGUAGE plpgsql SET search_path=''
AS $$
BEGIN
 IF OLD.status='pending' AND OLD.driver_id IS NULL AND NEW.status='accepted'
    AND NEW.driver_id IS NOT NULL AND NEW.vehicle_id IS NOT NULL
    AND NEW.agreed_fare IS NOT NULL AND NEW.agreed_fare>0
    AND current_setting('timovo.accept_offer',true)='on' THEN
   RETURN NEW;
 END IF;
 IF OLD.driver_id IS NOT NULL AND (
   NEW.driver_id IS DISTINCT FROM OLD.driver_id OR NEW.vehicle_id IS DISTINCT FROM OLD.vehicle_id
   OR NEW.agreed_fare IS DISTINCT FROM OLD.agreed_fare) THEN
   RAISE EXCEPTION 'The assigned driver, vehicle and accepted fare are locked for this booking';
 END IF;
 RETURN NEW;
END;
$$;
CREATE TRIGGER protect_accepted_booking_assignment_trigger
BEFORE UPDATE OF driver_id,vehicle_id,agreed_fare ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.timovo_protect_accepted_booking_assignment();

INSERT INTO public.service_cities VALUES
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','Igbara-Odo','Ekiti','Nigeria',true);
INSERT INTO auth.sessions(id,user_id) VALUES
 ('99999999-9999-4999-8999-999999999999','90000000-0000-4000-8000-000000000001'),
 ('88888888-8888-4888-8888-888888888888','90000000-0000-4000-8000-000000000002');

INSERT INTO public.drivers(id,verification_status,is_available,operating_state,operating_city,licence_current) VALUES
 ('11111111-1111-4111-8111-111111111111','approved',true,'Ekiti','Igbara-Odo',true),
 ('22222222-2222-4222-8222-222222222222','approved',true,'Ekiti','Igbara-Odo',true),
 ('33333333-3333-4333-8333-333333333333','approved',true,'Ekiti','Igbara-Odo',true),
 ('44444444-4444-4444-8444-444444444444','approved',false,'Ekiti','Igbara-Odo',true),
 ('55555555-5555-4555-8555-555555555555','approved',true,'Ekiti','Igbara-Odo',true),
 ('66666666-6666-4666-8666-666666666666','approved',true,'Ekiti','Igbara-Odo',true),
 ('77777777-7777-4777-8777-777777777777','approved',true,'Ekiti','Igbara-Odo',true);
INSERT INTO public.driver_presence VALUES
 ('11111111-1111-4111-8111-111111111111',now(),6.1,7.7),
 ('22222222-2222-4222-8222-222222222222',now(),6.1,7.7),
 ('33333333-3333-4333-8333-333333333333',now(),6.1,7.7),
 ('44444444-4444-4444-8444-444444444444',now(),6.1,7.7),
 ('55555555-5555-4555-8555-555555555555',now(),6.1,7.7),
 ('66666666-6666-4666-8666-666666666666',now(),6.1,7.7),
 ('77777777-7777-4777-8777-777777777777',now(),6.1,7.7);
INSERT INTO public.vehicles(id,driver_id,vehicle_type,verification_status,documents_current) VALUES
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','11111111-1111-4111-8111-111111111111','car','approved',true),
 ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','22222222-2222-4222-8222-222222222222','car','approved',true),
 ('cccccccc-cccc-4ccc-8ccc-cccccccccccc','33333333-3333-4333-8333-333333333333','motorcycle','approved',true),
 ('dddddddd-dddd-4ddd-8ddd-dddddddddddd','44444444-4444-4444-8444-444444444444','car','approved',true),
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1','55555555-5555-4555-8555-555555555555','car','approved',true),
 ('ffffffff-ffff-4fff-8fff-fffffffffff1','66666666-6666-4666-8666-666666666666','car','approved',true),
 ('77777777-7777-4777-8777-777777777778','77777777-7777-4777-8777-777777777777','car','approved',true);

INSERT INTO public.bookings(id,customer_id,status,state,city,vehicle_type) VALUES
 ('10000000-0000-4000-8000-000000000001','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000002','90000000-0000-4000-8000-000000000002','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000003','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000004','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000005','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000006','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000007','90000000-0000-4000-8000-000000000001','pending','Ekiti','Igbara-Odo','car'),
 ('10000000-0000-4000-8000-000000000008','90000000-0000-4000-8000-000000000002','pending','Ekiti','Igbara-Odo','car');

INSERT INTO public.driver_offers(id,booking_id,driver_id,vehicle_id,offered_fare,status) VALUES
 ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',2750,'pending'),
 ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','22222222-2222-4222-8222-222222222222','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',3100,'pending'),
 ('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000002','33333333-3333-4333-8333-333333333333','cccccccc-cccc-4ccc-8ccc-cccccccccccc',2200,'pending'),
 ('20000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000003','33333333-3333-4333-8333-333333333333','cccccccc-cccc-4ccc-8ccc-cccccccccccc',2200,'pending'),
 ('20000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000004','44444444-4444-4444-8444-444444444444','dddddddd-dddd-4ddd-8ddd-dddddddddddd',2400,'pending'),
 ('20000000-0000-4000-8000-000000000006','10000000-0000-4000-8000-000000000005','55555555-5555-4555-8555-555555555555','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1',2500,'pending'),
 ('20000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000006','55555555-5555-4555-8555-555555555555','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1',2600,'pending'),
 ('20000000-0000-4000-8000-000000000008','10000000-0000-4000-8000-000000000006','66666666-6666-4666-8666-666666666666','ffffffff-ffff-4fff-8fff-fffffffffff1',2650,'pending'),
 ('20000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000007','77777777-7777-4777-8777-777777777777','77777777-7777-4777-8777-777777777778',2700,'pending'),
 ('20000000-0000-4000-8000-000000000010','10000000-0000-4000-8000-000000000008','77777777-7777-4777-8777-777777777777','77777777-7777-4777-8777-777777777778',2800,'pending');

-- Simulate a location update that has gone stale beyond the RPC's 90-second limit.
UPDATE public.driver_presence SET updated_at=now()-interval '91 seconds'
WHERE driver_id='55555555-5555-4555-8555-555555555555';
