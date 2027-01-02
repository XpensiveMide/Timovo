\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA IF NOT EXISTS auth;
CREATE SCHEMA IF NOT EXISTS private;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE AS $$
  SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
CREATE OR REPLACE FUNCTION private.timovo_session_is_active() RETURNS boolean
LANGUAGE sql STABLE AS $$
  SELECT coalesce(nullif(current_setting('timovo.session_active',true),''),'false')::boolean
$$;

CREATE TABLE public.drivers(id uuid PRIMARY KEY,verification_status text NOT NULL);
CREATE TABLE public.vehicles(
 id uuid PRIMARY KEY,driver_id uuid NOT NULL,vehicle_type text NOT NULL,
 verification_status text NOT NULL
);
CREATE TABLE public.bookings(
 id uuid PRIMARY KEY,driver_id uuid NOT NULL,service_type text NOT NULL,
 vehicle_type text NOT NULL,vehicle_id uuid,city text NOT NULL,state text NOT NULL
);
CREATE TABLE private.parcel_delivery_state(
 booking_id uuid PRIMARY KEY,delivery_status text NOT NULL,
 delivery_pin text NOT NULL,pin_attempts integer NOT NULL DEFAULT 0,
 picked_up_at timestamptz,in_transit_at timestamptz,delivered_at timestamptz,
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE private.parcel_delivery_events(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 booking_id uuid NOT NULL,actor_id uuid NOT NULL,event_type text NOT NULL
);
CREATE TABLE public.parcel_test_readiness(
 driver_license_ok boolean NOT NULL,
 vehicle_docs_ok boolean NOT NULL,
 eligible_vehicle_id uuid,
 service_area_ok boolean NOT NULL
);
INSERT INTO public.parcel_test_readiness VALUES(false,false,NULL,false);

CREATE OR REPLACE FUNCTION public.driver_has_current_license(p_driver_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce((SELECT driver_license_ok FROM public.parcel_test_readiness),false)
$$;
CREATE OR REPLACE FUNCTION public.vehicle_has_current_documents(p_vehicle_id uuid)
RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce((SELECT vehicle_docs_ok AND eligible_vehicle_id=p_vehicle_id FROM public.parcel_test_readiness),false)
$$;
CREATE OR REPLACE FUNCTION private.timovo_service_area_dispatch_approved(
 p_city text,p_state text,p_service_mode text
) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce((SELECT service_area_ok FROM public.parcel_test_readiness),false)
   AND p_service_mode='motorcycle_parcel'
$$;

INSERT INTO public.drivers VALUES
 ('11111111-1111-4111-8111-111111111111','approved');
INSERT INTO public.vehicles VALUES
 ('22222222-2222-4222-8222-222222222222',
  '11111111-1111-4111-8111-111111111111','Motorcycle','approved');
INSERT INTO public.vehicles VALUES
 ('44444444-4444-4444-8444-444444444444',
  '11111111-1111-4111-8111-111111111111','Motorcycle','approved');
INSERT INTO public.bookings VALUES
 ('33333333-3333-4333-8333-333333333333',
  '11111111-1111-4111-8111-111111111111','express' ,'Motorcycle',
 '22222222-2222-4222-8222-222222222222','Ado-Ekiti','Ekiti');
INSERT INTO private.parcel_delivery_state(
 booking_id,delivery_status,delivery_pin,pin_attempts
) VALUES (
 '33333333-3333-4333-8333-333333333333','rider_assigned','123456',0
);

\ir ../migrations/20261231003000_revalidate_parcel_rider_before_pickup.sql

SELECT set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
SELECT set_config('timovo.session_active','true',true);

DO $missing_license$
BEGIN
 BEGIN
  PERFORM public.driver_update_parcel_delivery(
   '33333333-3333-4333-8333-333333333333','picked_up',NULL
  );
  RAISE EXCEPTION 'Pickup accepted without a current driver licence';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Pickup accepted without a current driver licence' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%current driver licence%' THEN RAISE; END IF;
 END;
END
$missing_license$;

UPDATE public.parcel_test_readiness SET driver_license_ok=true;
DO $missing_vehicle_docs$
BEGIN
 BEGIN
  PERFORM public.driver_update_parcel_delivery(
   '33333333-3333-4333-8333-333333333333','picked_up',NULL
  );
  RAISE EXCEPTION 'Pickup accepted without current motorcycle documents';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Pickup accepted without current motorcycle documents' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%current registration, insurance%' THEN RAISE; END IF;
 END;
END
$missing_vehicle_docs$;

UPDATE public.parcel_test_readiness SET vehicle_docs_ok=true,eligible_vehicle_id='44444444-4444-4444-8444-444444444444';
DO $wrong_vehicle$
BEGIN
 BEGIN
  PERFORM public.driver_update_parcel_delivery(
   '33333333-3333-4333-8333-333333333333','picked_up',NULL
  );
  RAISE EXCEPTION 'Pickup accepted using another motorcycle documents';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Pickup accepted using another motorcycle documents' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%current registration, insurance%' THEN RAISE; END IF;
 END;
END
$wrong_vehicle$;
UPDATE public.parcel_test_readiness SET eligible_vehicle_id='22222222-2222-4222-8222-222222222222';
DO $missing_service_approval$
BEGIN
 BEGIN
  PERFORM public.driver_update_parcel_delivery(
   '33333333-3333-4333-8333-333333333333','picked_up',NULL
  );
  RAISE EXCEPTION 'Pickup accepted without city motorcycle-parcel approval';
 EXCEPTION WHEN OTHERS THEN
  IF SQLERRM='Pickup accepted without city motorcycle-parcel approval' THEN RAISE; END IF;
  IF SQLERRM NOT LIKE '%approval for this city is no longer current%' THEN RAISE; END IF;
 END;
END
$missing_service_approval$;

UPDATE public.parcel_test_readiness SET service_area_ok=true;
DO $pickup_ok$
DECLARE v jsonb;
BEGIN
 v:=public.driver_update_parcel_delivery(
  '33333333-3333-4333-8333-333333333333','picked_up',NULL
 );
 IF v->>'ok'<>'true' OR v->>'status'<>'picked_up' THEN
  RAISE EXCEPTION 'Eligible rider could not collect parcel: %',v;
 END IF;
END
$pickup_ok$;

-- If credentials or approval are revoked after collection, do not strand
-- the parcel: preserve in-transit and recipient-PIN completion.
UPDATE public.parcel_test_readiness
SET driver_license_ok=false,vehicle_docs_ok=false,service_area_ok=false;
DO $finish_delivery$
DECLARE v jsonb;
BEGIN
 v:=public.driver_update_parcel_delivery(
  '33333333-3333-4333-8333-333333333333','in_transit',NULL
 );
 IF v->>'ok'<>'true' OR v->>'status'<>'in_transit' THEN
  RAISE EXCEPTION 'In-transit delivery was stranded after credential change: %',v;
 END IF;
 v:=public.driver_update_parcel_delivery(
  '33333333-3333-4333-8333-333333333333','delivered','123456'
 );
 IF v->>'ok'<>'true' OR v->>'status'<>'delivered' THEN
  RAISE EXCEPTION 'Recipient handover could not be completed: %',v;
 END IF;
END
$finish_delivery$;

-- Five failed PIN attempts remain locked and do not mark the parcel delivered.
UPDATE private.parcel_delivery_state
SET delivery_status='in_transit',delivery_pin='123456',pin_attempts=5
WHERE booking_id='33333333-3333-4333-8333-333333333333';
DO $pin_lock$
DECLARE v jsonb;
BEGIN
 v:=public.driver_update_parcel_delivery(
  '33333333-3333-4333-8333-333333333333','delivered','123456'
 );
 IF v->>'code'<>'PIN_LOCKED' OR v->>'attemptsRemaining'<>'0' THEN
  RAISE EXCEPTION 'Five-attempt recipient PIN lock was not preserved: %',v;
 END IF;
 IF (SELECT delivery_status FROM private.parcel_delivery_state
     WHERE booking_id='33333333-3333-4333-8333-333333333333')<>'in_transit' THEN
  RAISE EXCEPTION 'PIN lock unexpectedly marked parcel delivered';
 END IF;
END
$pin_lock$;
ROLLBACK;
