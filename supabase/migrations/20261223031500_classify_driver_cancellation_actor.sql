alter table public.driver_cancellation_reviews
 add column if not exists cancelled_by_role text not null default 'unknown'
 check (cancelled_by_role in ('driver','passenger','admin_or_system','unknown'));
create or replace function public.record_driver_cancellation_review()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare v_actor_role text;
begin
 if new.status='cancelled' and old.status is distinct from 'cancelled' and old.driver_id is not null then
  v_actor_role:=case when new.cancelled_by is null then 'unknown' when new.cancelled_by=old.driver_id then 'driver' when new.cancelled_by=old.customer_id then 'passenger' else 'admin_or_system' end;
  insert into public.driver_cancellation_reviews(booking_id,driver_id,cancelled_by,cancelled_by_role,cancellation_reason,trip_status_before_cancel,driver_was_assigned)
  values(new.id,old.driver_id,new.cancelled_by,v_actor_role,coalesce(nullif(pg_catalog.btrim(new.cancellation_reason),''),'No reason recorded'),old.status,true)
  on conflict (booking_id) do nothing;
 end if;
 return new;
end;$function$;
revoke all on function public.record_driver_cancellation_review() from public,anon,authenticated;
