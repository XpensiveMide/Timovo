alter table public.bookings
  add column if not exists cancelled_at timestamptz,
  add column if not exists cancelled_by uuid references auth.users(id) on delete set null,
  add column if not exists cancellation_reason text;

create or replace function public.notify_booking_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_title text;
  v_body text;
  v_reason text;
begin
  if new.status is not distinct from old.status then return new; end if;
  if new.status='accepted' then
    v_title:='Driver assigned';
    v_body:='A driver has been assigned to your TIMOVO booking.';
  elsif new.status='arrived' then
    v_title:='Driver arrived';
    v_body:='Your driver has marked arrival at the pickup point.';
  elsif new.status='in_progress' then
    v_title:='Trip started';
    v_body:='Your TIMOVO journey is now in progress.';
  elsif new.status='completed' then
    v_title:='Trip completed';
    v_body:='Your TIMOVO journey has been marked as completed.';
  elsif new.status='cancelled' then
    v_title:='Booking cancelled';
    v_reason := coalesce(nullif(pg_catalog.btrim(new.cancellation_reason),''),'No reason provided');
    v_body := 'This booking was cancelled. Reason: ' || v_reason;
  else
    return new;
  end if;
  insert into public.notifications(user_id,booking_id,notification_type,title,body)
  values(new.customer_id,new.id,'booking_'||new.status,v_title,v_body);
  if new.driver_id is not null then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values(new.driver_id,new.id,'trip_'||new.status,
      case when new.status='cancelled' then 'Booking cancelled' else 'Trip status updated' end,
      case when new.status='cancelled' then v_body else 'The trip status is now '||replace(new.status,'_',' ')||'.' end);
  end if;
  return new;
end;
$function$;

create or replace function public.customer_cancel_pending_booking(
  p_booking_id uuid,
  p_reason text default 'Customer cancelled before driver assignment'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
  if v_customer_id is null then raise exception 'Sign in to cancel this booking'; end if;
  if pg_catalog.char_length(v_reason) < 5 or pg_catalog.char_length(v_reason) > 300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id then
    raise exception 'This booking does not belong to your account';
  end if;
  if v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'Only unassigned pending bookings can be cancelled here';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings
    set status='cancelled', cancelled_at=pg_catalog.now(),
        cancelled_by=v_customer_id, cancellation_reason=v_reason
    where id=p_booking_id;
  update public.driver_offers set status='rejected'
    where booking_id=p_booking_id and status='pending';
  return jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
end;
$function$;

create or replace function public.customer_cancel_assigned_booking(
  p_booking_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
  if v_user_id is null then raise exception 'Sign in to cancel this booking'; end if;
  if pg_catalog.char_length(v_reason) < 5 or pg_catalog.char_length(v_reason) > 300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_user_id then
    raise exception 'This booking does not belong to your account';
  end if;
  if v_booking.driver_id is null or v_booking.status not in ('accepted','arrived') then
    raise exception 'Only an assigned trip that has not started can be cancelled here';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings
    set status='cancelled', cancelled_at=pg_catalog.now(),
        cancelled_by=v_user_id, cancellation_reason=v_reason
    where id=p_booking_id;
  update public.driver_offers set status='rejected'
    where booking_id=p_booking_id and status='pending';
  return jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
end;
$function$;

create or replace function public.driver_cancel_assigned_booking(
  p_booking_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reason text := pg_catalog.btrim(coalesce(p_reason,''));
begin
  if v_user_id is null then raise exception 'Sign in to cancel this booking'; end if;
  if pg_catalog.char_length(v_reason) < 5 or pg_catalog.char_length(v_reason) > 300 then
    raise exception 'Please provide a cancellation reason between 5 and 300 characters';
  end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.driver_id is distinct from v_user_id then
    raise exception 'This trip is not assigned to your driver account';
  end if;
  if v_booking.status not in ('accepted','arrived') then
    raise exception 'Drivers can cancel only before the trip starts';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings
    set status='cancelled', cancelled_at=pg_catalog.now(),
        cancelled_by=v_user_id, cancellation_reason=v_reason
    where id=p_booking_id;
  update public.driver_offers set status='rejected'
    where booking_id=p_booking_id and status='pending';
  return jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
end;
$function$;

revoke all on function public.customer_cancel_pending_booking(uuid,text) from public, anon;
revoke all on function public.customer_cancel_assigned_booking(uuid,text) from public, anon;
revoke all on function public.driver_cancel_assigned_booking(uuid,text) from public, anon;
grant execute on function public.customer_cancel_pending_booking(uuid,text) to authenticated;
grant execute on function public.customer_cancel_assigned_booking(uuid,text) to authenticated;
grant execute on function public.driver_cancel_assigned_booking(uuid,text) to authenticated;

