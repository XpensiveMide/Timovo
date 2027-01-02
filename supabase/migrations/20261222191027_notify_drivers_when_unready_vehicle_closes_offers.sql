create or replace function public.withdraw_offers_for_unready_vehicle()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_vehicle_id uuid := new.vehicle_id;
begin
  if public.vehicle_has_current_documents(v_vehicle_id) then
    return new;
  end if;

  with withdrawn as (
    update public.driver_offers o
       set status = 'rejected',
           negotiation_status = case
             when o.negotiation_status in ('countered','driver_countered')
               then 'rejected'
             else o.negotiation_status
           end,
           counter_response_at = pg_catalog.now()
     where o.vehicle_id = v_vehicle_id
       and o.status = 'pending'
       and exists (
         select 1
         from public.bookings b
         where b.id = o.booking_id
           and b.status = 'pending'
           and b.driver_id is null
       )
    returning o.booking_id, o.driver_id
  ),
  recipients as (
    select distinct b.customer_id as user_id, b.id as booking_id,
      'vehicle_document_offer_withdrawn'::text as notification_type,
      'Driver offer withdrawn'::text as title,
      'The vehicle selected for this offer needs document review or renewal. You can continue reviewing other available offers.'::text as body
    from withdrawn w
    join public.bookings b on b.id = w.booking_id
    where b.customer_id is not null

    union

    select distinct w.driver_id, w.booking_id,
      'driver_offer_closed'::text,
      'Fare offer closed'::text,
      'Your fare offer was withdrawn because the vehicle no longer has all required current approved documents. Upload current documents and wait for approval before offering again.'::text
    from withdrawn w
    where w.driver_id is not null
  )
  insert into public.notifications(user_id, booking_id, notification_type, title, body)
  select r.user_id, r.booking_id, r.notification_type, r.title, r.body
  from recipients r
  where not exists (
    select 1
    from public.notifications n
    where n.user_id = r.user_id
      and n.booking_id = r.booking_id
      and n.notification_type = r.notification_type
  )
  on conflict do nothing;

  return new;
end;
$function$;