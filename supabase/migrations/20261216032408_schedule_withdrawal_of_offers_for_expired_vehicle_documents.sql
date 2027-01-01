
create or replace function private.withdraw_offers_for_expired_vehicle_documents()
returns integer
language plpgsql
security definer
set search_path to 'pg_catalog', 'public', 'private'
as $function$
declare
  v_count integer := 0;
begin
  with withdrawn as (
    update public.driver_offers o
       set status = 'rejected',
           negotiation_status = case
             when o.negotiation_status in ('countered','driver_countered')
               then 'rejected'
             else o.negotiation_status
           end,
           counter_response_at = pg_catalog.now()
     where o.status = 'pending'
       and o.vehicle_id is not null
       and exists (
         select 1
         from public.bookings b
         where b.id = o.booking_id
           and b.status = 'pending'
           and b.driver_id is null
       )
       and not public.vehicle_has_current_documents(o.vehicle_id)
    returning o.booking_id
  ),
  notified as (
    insert into public.notifications
      (user_id, booking_id, notification_type, title, body)
    select distinct b.customer_id, b.id,
      'vehicle_document_offer_withdrawn',
      'Driver offer withdrawn',
      'The selected vehicle no longer has all required current approved documents. You can continue reviewing other available offers.'
    from withdrawn w
    join public.bookings b on b.id = w.booking_id
    where b.customer_id is not null
    returning id
  )
  select count(*) into v_count from withdrawn;

  return v_count;
end;
$function$;

revoke all on function private.withdraw_offers_for_expired_vehicle_documents() from public, anon, authenticated;

do $schedule$
begin
  if not exists (
    select 1 from cron.job
    where jobname = 'timovo-withdraw-offers-for-expired-vehicle-documents'
  ) then
    perform cron.schedule(
      'timovo-withdraw-offers-for-expired-vehicle-documents',
      '*/5 * * * *',
      'select private.withdraw_offers_for_expired_vehicle_documents();'
    );
  end if;
end;
$schedule$;
