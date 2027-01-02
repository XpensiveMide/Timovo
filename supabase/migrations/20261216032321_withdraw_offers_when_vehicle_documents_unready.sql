
create or replace function public.withdraw_offers_for_unready_vehicle()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_vehicle_id uuid := new.vehicle_id;
begin
  -- A newly submitted replacement is pending, and a rejected latest document
  -- makes this vehicle ineligible. Only withdraw offers if the vehicle as a
  -- whole no longer has its required current approved documents.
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
  )
  insert into public.notifications
    (user_id, booking_id, notification_type, title, body)
  select distinct b.customer_id, b.id, 'vehicle_document_offer_withdrawn',
    'Driver offer withdrawn',
    'The vehicle selected for this offer needs document review or renewal. You can continue reviewing other available offers.'
  from withdrawn w
  join public.bookings b on b.id = w.booking_id
  where b.customer_id is not null;

  return new;
end;
$function$;

drop trigger if exists trg_withdraw_offers_for_unready_vehicle
  on public.vehicle_verification_documents;

create trigger trg_withdraw_offers_for_unready_vehicle
after insert or update of review_status
on public.vehicle_verification_documents
for each row
execute function public.withdraw_offers_for_unready_vehicle();

revoke all on function public.withdraw_offers_for_unready_vehicle() from public, anon, authenticated;
