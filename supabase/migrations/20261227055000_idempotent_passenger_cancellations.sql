-- Make passenger cancellation safe to retry after a network timeout.
create or replace function public.customer_cancel_pending_booking(
  p_booking_id uuid,
  p_reason text default 'Customer cancelled before driver assignment'
) returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_customer_id uuid:=auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text:=pg_catalog.btrim(coalesce(p_reason,''));
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
  end if;
  if v_customer_id is null
    or not exists(select 1 from public.profiles p where p.id=v_customer_id and p.role='customer')
    or exists(select 1 from public.admin_users a where a.user_id=v_customer_id)
    or exists(select 1 from public.drivers d where d.id=v_customer_id) then
    raise exception 'Only signed-in passenger accounts can cancel a booking' using errcode='42501';
  end if;
  if pg_catalog.char_length(v_reason)<5 or pg_catalog.char_length(v_reason)>300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;

  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id then
    raise exception 'This booking does not belong to your account';
  end if;
  if v_booking.status='cancelled' and v_booking.cancelled_by=v_customer_id then
    return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled','already_cancelled',true);
  end if;
  if v_booking.status<>'pending' or v_booking.driver_id is not null then
    raise exception 'Only unassigned pending bookings can be cancelled here';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings
  set status='cancelled',cancelled_at=pg_catalog.now(),
      cancelled_by=v_customer_id,cancellation_reason=v_reason
  where id=p_booking_id;

  with rejected as (
    update public.driver_offers
    set status='rejected'
    where booking_id=p_booking_id and status='pending'
    returning driver_id
  )
  insert into public.notifications(user_id,booking_id,notification_type,title,body)
  select distinct r.driver_id,p_booking_id,'driver_offer_closed',
    'Fare offer closed',
    'The passenger cancelled this booking. Your fare offer is no longer active.'
  from rejected r
  where r.driver_id is not null
    and not exists(
      select 1 from public.notifications n
      where n.user_id=r.driver_id and n.booking_id=p_booking_id
        and n.notification_type='driver_offer_closed'
    );

  return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled','already_cancelled',false);
end;
$function$;
revoke all on function public.customer_cancel_pending_booking(uuid,text) from public,anon;
grant execute on function public.customer_cancel_pending_booking(uuid,text) to authenticated;

create or replace function public.customer_cancel_assigned_booking(
  p_booking_id uuid,
  p_reason text
) returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_customer_id uuid:=auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text:=pg_catalog.btrim(coalesce(p_reason,''));
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
  end if;
  if v_customer_id is null
    or not exists(select 1 from public.profiles p where p.id=v_customer_id and p.role='customer')
    or exists(select 1 from public.admin_users a where a.user_id=v_customer_id)
    or exists(select 1 from public.drivers d where d.id=v_customer_id) then
    raise exception 'Only signed-in passenger accounts can cancel a booking' using errcode='42501';
  end if;
  if pg_catalog.char_length(v_reason)<5 or pg_catalog.char_length(v_reason)>300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;

  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id then
    raise exception 'This booking does not belong to your account';
  end if;
  if v_booking.status='cancelled' and v_booking.cancelled_by=v_customer_id then
    return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled','already_cancelled',true);
  end if;
  if v_booking.driver_id is null or v_booking.status not in ('accepted','arrived') then
    raise exception 'Only an assigned trip that has not started can be cancelled here';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings
  set status='cancelled',cancelled_at=pg_catalog.now(),
      cancelled_by=v_customer_id,cancellation_reason=v_reason
  where id=p_booking_id;

  update public.driver_offers set status='rejected'
  where booking_id=p_booking_id and status='pending';

  return pg_catalog.jsonb_build_object('booking_id',p_booking_id,'status','cancelled','already_cancelled',false);
end;
$function$;
revoke all on function public.customer_cancel_assigned_booking(uuid,text) from public,anon;
grant execute on function public.customer_cancel_assigned_booking(uuid,text) to authenticated;
