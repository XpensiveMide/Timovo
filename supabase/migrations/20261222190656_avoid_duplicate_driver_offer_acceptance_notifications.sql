CREATE OR REPLACE FUNCTION public.notify_booking_status_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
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
  -- The accepted driver already receives the more specific driver_offer_accepted
  -- event from the offer trigger. Avoid sending a second generic acceptance alert.
  if new.driver_id is not null and new.status <> 'accepted' then
    insert into public.notifications(user_id,booking_id,notification_type,title,body)
    values(new.driver_id,new.id,'trip_'||new.status,
      case when new.status='cancelled' then 'Booking cancelled' else 'Trip status updated' end,
      case when new.status='cancelled' then v_body else 'The trip status is now '||replace(new.status,'_',' ')||'.' end);
  end if;
  return new;
end;
$function$;