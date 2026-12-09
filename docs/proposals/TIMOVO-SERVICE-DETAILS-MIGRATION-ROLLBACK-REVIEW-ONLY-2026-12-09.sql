-- REVIEW-ONLY ROLLBACK. ISOLATED ENVIRONMENT ONLY.
-- Destructive: drops service-detail data created by the forward proposal.
-- Does not alter existing bookings, offers, payments, profiles or other tables.

BEGIN;

REVOKE ALL ON FUNCTION public.create_customer_booking_with_details(
  text,text,text,text,text,text,text,jsonb,uuid
) FROM PUBLIC, anon, authenticated, service_role;

DROP FUNCTION IF EXISTS public.create_customer_booking_with_details(
  text,text,text,text,text,text,text,jsonb,uuid
);

DROP TRIGGER IF EXISTS guard_booking_recipient_contact_trigger
  ON public.booking_service_recipient_contacts;
DROP TRIGGER IF EXISTS guard_booking_service_details_trigger
  ON public.booking_service_details;

DROP FUNCTION IF EXISTS public.guard_booking_recipient_contact();
DROP FUNCTION IF EXISTS public.guard_booking_service_details();

DROP TABLE IF EXISTS timovo_private.booking_creation_idempotency;
DROP SCHEMA IF EXISTS timovo_private;
DROP TABLE IF EXISTS public.booking_service_recipient_contacts;
DROP TABLE IF EXISTS public.booking_service_details;

COMMIT;
