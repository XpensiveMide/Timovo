alter table public.driver_cancellation_reviews alter column cancelled_by drop not null;
alter table public.driver_cancellation_reviews
 add column if not exists cancelled_by_role text
 check (cancelled_by_role in ('passenger','driver','unknown'));

create or replace function public.record_driver_cancellation_review()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare v_role text;
begin
 if new.status='cancelled' and old.status is distinct from 'cancelled' and old.driver_id is not null then
  v_role:=case
    when new.cancelled_by=old.customer_id then 'passenger'
    when new.cancelled_by=old.driver_id then 'driver'
    else 'unknown'
  end;
  insert into public.driver_cancellation_reviews(
   booking_id,driver_id,cancelled_by,cancelled_by_role,cancellation_reason,trip_status_before_cancel,driver_was_assigned
  ) values (
   new.id,old.driver_id,new.cancelled_by,v_role,
   coalesce(nullif(pg_catalog.btrim(new.cancellation_reason),''),'No reason recorded'),
   old.status,true
  ) on conflict (booking_id) do nothing;
 end if;
 return new;
end;
$function$;
revoke all on function public.record_driver_cancellation_review() from public,anon,authenticated;
