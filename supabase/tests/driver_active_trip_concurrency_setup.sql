\\set ON_ERROR_STOP on
-- Minimal disposable representation of the production bookings columns used
-- by the exact one-active-trip partial unique index migration.
CREATE TABLE public.bookings (
  id uuid PRIMARY KEY,
  driver_id uuid,
  status text NOT NULL
);
INSERT INTO public.bookings(id,driver_id,status)
VALUES ('20000000-0000-4000-8000-000000000001',NULL,'pending'),
       ('20000000-0000-4000-8000-000000000002',NULL,'pending');
