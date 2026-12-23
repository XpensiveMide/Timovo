alter table public.driver_cancellation_reviews alter column cancelled_by drop not null;
create or replace function public.record_driver_cancellation_review()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
 if new.status='cancelled' and old.status is distinct from 'cancelled' and old.driver_id is not null then
  insert into public.driver_cancellation_reviews(booking_id,driver_id,cancelled_by,cancellation_reason,trip_status_before_cancel,driver_was_assigned)
  values(new.id,old.driver_id,new.cancelled_by,coalesce(nullif(pg_catalog.btrim(new.cancellation_reason),''),'No reason recorded'),old.status,true)
  on conflict (booking_id) do nothing;
 end if;
 return new;
end;$function$;
revoke all on function public.record_driver_cancellation_review() from public,anon,authenticated;
