-- Enforce server-side trip chat limits; do not rely on the browser's maxlength alone.
create index if not exists trip_messages_sender_created_at_idx
  on public.trip_messages(sender_id,created_at desc);
create index if not exists trip_messages_booking_sender_created_at_idx
  on public.trip_messages(booking_id,sender_id,created_at desc);

create or replace function private.timovo_enforce_trip_message_limits()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user uuid:=auth.uid();
  v_global_count integer;
  v_booking_count integer;
begin
  if v_user is null or not private.timovo_session_is_active() or new.sender_id is distinct from v_user then
    raise exception 'An active trip participant must send this message from their own account' using errcode='42501';
  end if;
  if nullif(btrim(new.body),'') is null or char_length(btrim(new.body))>1000 then
    raise exception 'Trip messages must contain 1 to 1000 characters';
  end if;
  if not exists(
    select 1 from public.bookings b
    where b.id=new.booking_id
      and (b.customer_id=v_user or b.driver_id=v_user)
      and b.driver_id is not null
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Only the assigned passenger and driver can message during an active trip' using errcode='42501';
  end if;

  -- Serialize sends from the same account so concurrent requests cannot bypass limits.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text,0));
  new.body:=btrim(new.body);
  new.created_at:=now();

  select count(*)::integer into v_global_count
  from public.trip_messages m
  where m.sender_id=v_user
    and m.created_at>now()-interval '1 minute'
    and m.created_at<=now();
  if v_global_count>=30 then
    raise exception 'Message limit reached. Wait a minute before sending more trip messages.';
  end if;

  select count(*)::integer into v_booking_count
  from public.trip_messages m
  where m.sender_id=v_user and m.booking_id=new.booking_id
    and m.created_at>now()-interval '1 minute'
    and m.created_at<=now();
  if v_booking_count>=10 then
    raise exception 'Trip message limit reached. Wait before sending another message.';
  end if;
  return new;
end;
$function$;
revoke all on function private.timovo_enforce_trip_message_limits() from public,anon,authenticated,service_role;
drop trigger if exists trip_messages_enforce_send_limits on public.trip_messages;
create trigger trip_messages_enforce_send_limits
before insert on public.trip_messages
for each row execute function private.timovo_enforce_trip_message_limits();
