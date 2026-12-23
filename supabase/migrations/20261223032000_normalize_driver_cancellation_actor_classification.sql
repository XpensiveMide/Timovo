update public.driver_cancellation_reviews set cancelled_by_role='unknown' where cancelled_by_role is null;
alter table public.driver_cancellation_reviews alter column cancelled_by_role set default 'unknown',alter column cancelled_by_role set not null;
alter table public.driver_cancellation_reviews drop constraint if exists driver_cancellation_reviews_cancelled_by_role_check;
alter table public.driver_cancellation_reviews add constraint driver_cancellation_reviews_cancelled_by_role_check check (cancelled_by_role in ('driver','passenger','admin_or_system','unknown'));
