\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE public.service_cities(
 id uuid PRIMARY KEY, city text NOT NULL, state text NOT NULL,
 country text NOT NULL, is_active boolean NOT NULL
);
CREATE TABLE public.service_area_compliance(
 service_city_id uuid NOT NULL REFERENCES public.service_cities(id),
 service_mode text NOT NULL, checks jsonb NOT NULL, notes text NOT NULL DEFAULT '',
 PRIMARY KEY(service_city_id,service_mode)
);
CREATE TABLE public.drivers(id uuid PRIMARY KEY,is_available boolean NOT NULL);
CREATE TABLE public.bookings(
 id uuid PRIMARY KEY, driver_id uuid, customer_id uuid, status text NOT NULL,
 city text NOT NULL,state text NOT NULL,vehicle_type text NOT NULL
);
CREATE TABLE public.driver_offers(
 id uuid PRIMARY KEY,booking_id uuid NOT NULL,driver_id uuid NOT NULL,
 status text NOT NULL,negotiation_status text,counter_response_at timestamptz
);
CREATE TABLE public.driver_verification_documents(
 id uuid PRIMARY KEY,driver_id uuid NOT NULL,review_status text NOT NULL,
 valid_until date,submitted_at timestamptz NOT NULL
);
CREATE TABLE public.notifications(
 user_id uuid,booking_id uuid,notification_type text,title text,body text
);

CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce((
   SELECT review_status='approved'
     AND valid_until >= (now() AT TIME ZONE 'Africa/Lagos')::date
   FROM public.driver_verification_documents
   WHERE driver_id=p_driver_id
   ORDER BY submitted_at DESC,id DESC LIMIT 1
 ),false)
$$;
CREATE OR REPLACE FUNCTION private.timovo_service_area_dispatch_approved(
 p_city text,p_state text,p_mode text
) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce((
   SELECT bool_and(coalesce(check_item.value->>'status','')='approved')
   FROM public.service_area_compliance c
   CROSS JOIN LATERAL jsonb_each(c.checks) check_item
   JOIN public.service_cities s ON s.id=c.service_city_id
   WHERE lower(s.city)=lower(p_city) AND lower(s.state)=lower(p_state)
     AND s.country='Nigeria' AND s.is_active
     AND c.service_mode=p_mode
 ),false)
$$;

INSERT INTO public.service_cities VALUES
 ('10000000-0000-4000-8000-000000000001','Ado-Ekiti','Ekiti','Nigeria',true);
INSERT INTO public.drivers VALUES
 ('20000000-0000-4000-8000-000000000001',true),
 ('20000000-0000-4000-8000-000000000002',true),
 ('20000000-0000-4000-8000-000000000003',true);
INSERT INTO public.driver_verification_documents VALUES
 ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','approved',current_date+90,now()),
 ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','approved',current_date+90,now()),
 ('30000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000003','approved',current_date+90,now());

INSERT INTO public.bookings(id,driver_id,status,city,state,vehicle_type) VALUES
 ('40000000-0000-4000-8000-000000000001',null,'pending','Ado-Ekiti','Ekiti','car'),
 ('40000000-0000-4000-8000-000000000002',null,'pending','Ado-Ekiti','Ekiti','car'),
 ('40000000-0000-4000-8000-000000000003',null,'pending','Ado-Ekiti','Ekiti','car'),
 ('40000000-0000-4000-8000-000000000004',null,'pending','Ado-Ekiti','Ekiti','car');
INSERT INTO public.driver_offers VALUES
 ('50000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','pending','open',null),
 ('50000000-0000-4000-8000-000000000002','40000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','pending','open',null),
 ('50000000-0000-4000-8000-000000000003','40000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000002','pending','open',null),
 ('50000000-0000-4000-8000-000000000004','40000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000003','pending','open',null);

\ir ../migrations/20261230190000_withdraw_offers_when_service_readiness_is_lost.sql
\ir ../migrations/20261230200000_withdraw_offers_when_driver_documents_unready.sql

-- Loss of required city/service-mode approval withdraws only unassigned pending offers.
INSERT INTO public.service_area_compliance VALUES(
 '10000000-0000-4000-8000-000000000001','car_ride',
 '{"insurance":{"status":"approved"},"operating_authority":{"status":"approved"}}','test'
);
UPDATE public.service_area_compliance
SET checks='{"insurance":{"status":"rejected"},"operating_authority":{"status":"approved"}}'
WHERE service_city_id='10000000-0000-4000-8000-000000000001' AND service_mode='car_ride';
DO $$ BEGIN
 IF (SELECT status FROM public.driver_offers WHERE id='50000000-0000-4000-8000-000000000001') <> 'rejected' THEN
  RAISE EXCEPTION 'Loss of service-mode approval did not withdraw pending offer';
 END IF;
END $$;

-- City deactivation withdraws offers for that city across service modes.
UPDATE public.driver_offers SET status='pending' WHERE id='50000000-0000-4000-8000-000000000002';
UPDATE public.service_cities SET is_active=false
WHERE id='10000000-0000-4000-8000-000000000001';
DO $$ BEGIN
 IF (SELECT status FROM public.driver_offers WHERE id='50000000-0000-4000-8000-000000000002') <> 'rejected' THEN
  RAISE EXCEPTION 'City deactivation did not withdraw pending offer';
 END IF;
END $$;
UPDATE public.service_cities SET is_active=true
WHERE id='10000000-0000-4000-8000-000000000001';

-- A newer pending licence upload supersedes approval and withdraws outstanding offers.
-- Use a fresh booking so earlier city-withdrawal notifications cannot satisfy this test.
INSERT INTO public.bookings(id,driver_id,customer_id,status,city,state,vehicle_type) VALUES
 ('40000000-0000-4000-8000-000000000006',null,'60000000-0000-4000-8000-000000000001','pending','Ado-Ekiti','Ekiti','car');
INSERT INTO public.driver_offers VALUES
 ('50000000-0000-4000-8000-000000000006','40000000-0000-4000-8000-000000000006','20000000-0000-4000-8000-000000000002','pending','open',null);
INSERT INTO public.driver_verification_documents VALUES(
 '30000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000002',
 'pending',current_date+90,now()+interval '1 second'
);
DO $$ BEGIN
 IF (SELECT status FROM public.driver_offers WHERE id='50000000-0000-4000-8000-000000000006') <> 'rejected' THEN
  RAISE EXCEPTION 'Superseded licence approval did not withdraw pending offer';
 END IF;
 IF (SELECT is_available FROM public.drivers WHERE id='20000000-0000-4000-8000-000000000002') THEN
  RAISE EXCEPTION 'Driver with unapproved latest licence remained online';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.notifications WHERE user_id='20000000-0000-4000-8000-000000000002' AND booking_id='40000000-0000-4000-8000-000000000006' AND notification_type='driver_offer_closed') THEN
  RAISE EXCEPTION 'Driver did not receive document-withdrawal notification';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.notifications WHERE user_id='60000000-0000-4000-8000-000000000001' AND booking_id='40000000-0000-4000-8000-000000000006' AND notification_type='driver_document_offer_withdrawn') THEN
  RAISE EXCEPTION 'Passenger did not receive document-withdrawal notification';
 END IF;
END $$;

-- Expiring the latest licence also withdraws the driver's pending offer.
UPDATE public.driver_verification_documents
SET valid_until=current_date-1,submitted_at=now()+interval '2 seconds'
WHERE id='30000000-0000-4000-8000-000000000003';
DO $$ BEGIN
 IF (SELECT status FROM public.driver_offers WHERE id='50000000-0000-4000-8000-000000000004') <> 'rejected' THEN
  RAISE EXCEPTION 'Expired latest licence did not withdraw pending offer';
 END IF;
 IF (SELECT is_available FROM public.drivers WHERE id='20000000-0000-4000-8000-000000000003') THEN
  RAISE EXCEPTION 'Driver with expired latest licence remained online';
 END IF;
END $$;

-- Assigned or active trips are never cancelled by the pending-offer withdrawal trigger.
INSERT INTO public.bookings(id,driver_id,status,city,state,vehicle_type) VALUES
 ('40000000-0000-4000-8000-000000000005','20000000-0000-4000-8000-000000000002','accepted','Ado-Ekiti','Ekiti','car');
UPDATE public.drivers SET is_available=true WHERE id='20000000-0000-4000-8000-000000000002';
INSERT INTO public.driver_offers VALUES
 ('50000000-0000-4000-8000-000000000005','40000000-0000-4000-8000-000000000005','20000000-0000-4000-8000-000000000002','pending','open',null);
INSERT INTO public.driver_verification_documents VALUES(
 '30000000-0000-4000-8000-000000000005','20000000-0000-4000-8000-000000000002',
 'rejected',current_date-1,now()+interval '3 seconds'
);
DO $$ BEGIN
 IF (SELECT status FROM public.bookings WHERE id='40000000-0000-4000-8000-000000000005') <> 'accepted' THEN
  RAISE EXCEPTION 'Document trigger interrupted an already accepted trip';
 END IF;
 IF (SELECT status FROM public.driver_offers WHERE id='50000000-0000-4000-8000-000000000005') <> 'pending' THEN
  RAISE EXCEPTION 'Document trigger withdrew an offer attached to an accepted trip';
 END IF;
 IF NOT (SELECT is_available FROM public.drivers WHERE id='20000000-0000-4000-8000-000000000002') THEN
  RAISE EXCEPTION 'Document trigger took an active-trip driver offline';
 END IF;
END $$;

SELECT 'service-area and driver-document offer-withdrawal integration tests passed' AS result;
ROLLBACK;
