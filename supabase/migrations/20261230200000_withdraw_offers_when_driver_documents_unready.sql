-- Revoke stale pending driver offers when the driver's latest identity
-- or licence document is no longer current/approved. Never interrupt trips
-- already accepted or underway.

create or replace function private.withdraw_offers_for_unready_driver_documents()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_driver_id uuid := new.driver_id;
begin
  if public.driver_has_current_license(v_driver_id) then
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
     where o.driver_id = v_driver_id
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
    select distinct b.customer_id as user_id, w.booking_id,
      'driver_document_offer_withdrawn'::text as notification_type,
      'Driver offer withdrawn'::text as title,
      'This driver needs to renew or receive approval for required identity or licence documents. You can continue reviewing other available offers.'::text as body
    from withdrawn w
    join public.bookings b on b.id = w.booking_id
    where b.customer_id is not null

    union

    select distinct w.driver_id, w.booking_id,
      'driver_offer_closed'::text,
      'Fare offer closed'::text,
      'Your fare offer was withdrawn because your latest identity or driving licence documents are not currently approved and valid. Update the documents and wait for approval before offering again.'::text
    from withdrawn w
    where w.driver_id is not null
  )
  insert into public.notifications(user_id,booking_id,notification_type,title,body)
  select r.user_id,r.booking_id,r.notification_type,r.title,r.body
  from recipients r
  where not exists (
    select 1 from public.notifications n
    where n.user_id=r.user_id
      and n.booking_id=r.booking_id
      and n.notification_type=r.notification_type
  )
  on conflict do nothing;

  if not exists (
    select 1 from public.bookings b
    where b.driver_id = v_driver_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    perform pg_catalog.set_config('timovo.driver_availability','on',true);
    update public.drivers
       set is_available = false
     where id = v_driver_id
       and is_available is true;
  end if;

  return new;
end;
$function$;

drop trigger if exists trg_withdraw_offers_for_unready_driver_documents
  on public.driver_verification_documents;

create trigger trg_withdraw_offers_for_unready_driver_documents
after insert or update of review_status,valid_until
on public.driver_verification_documents
for each row
execute function private.withdraw_offers_for_unready_driver_documents();
