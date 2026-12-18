-- Enforce the 30-minute immediate-booking deadline inside both write RPCs.
-- The one-minute cleanup cron remains useful for housekeeping, but is no longer
-- the security boundary for whether a driver may offer or a passenger may accept.

do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  v_def := pg_catalog.pg_get_functiondef('public.driver_submit_fare_offer(uuid,numeric,numeric,uuid)'::regprocedure);
  v_old := $old$  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer accepting offers';
  end if;

  if v_booking.scheduled_at is not null$old$;
  v_new := $new$  if not found or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'This booking is no longer accepting offers';
  end if;

  if v_booking.scheduled_at is null
     and v_booking.created_at <= pg_catalog.now() - interval '30 minutes' then
    raise exception 'This immediate booking has expired';
  end if;

  if v_booking.scheduled_at is not null$new$;
  if pg_catalog.strpos(v_def,v_old)=0 then
    raise exception 'Could not locate driver offer expiry guard insertion point';
  end if;
  v_def := pg_catalog.replace(v_def,v_old,v_new);
  v_old := $scheduled$if v_booking.scheduled_at is not null
     and (v_booking.scheduled_at < pg_catalog.now()
       or v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') then$scheduled$;
  v_new := $scheduled$if v_booking.scheduled_at is not null
     and (v_booking.scheduled_at <= pg_catalog.now()
       or v_booking.scheduled_at > pg_catalog.now() + interval '30 minutes') then$scheduled$;
  if pg_catalog.strpos(v_def,v_old)=0 then
    raise exception 'Could not align scheduled offer submission with the pickup-time expiry boundary';
  end if;
  v_def := pg_catalog.replace(v_def,v_old,v_new);
  execute v_def;

  v_def := pg_catalog.pg_get_functiondef('public.customer_accept_driver_offer(uuid)'::regprocedure);
  v_old := $old$  if not found or v_booking.customer_id is distinct from v_customer_id
    or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
  end if;

  if v_booking.scheduled_at is not null and v_booking.scheduled_at < pg_catalog.now() then$old$;
  v_new := $new$  if not found or v_booking.customer_id is distinct from v_customer_id
    or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
  end if;

  if v_booking.scheduled_at is null
     and v_booking.created_at <= pg_catalog.now() - interval '30 minutes' then
    raise exception 'This immediate booking has expired';
  end if;

  if v_booking.scheduled_at is not null and v_booking.scheduled_at <= pg_catalog.now() then$new$;
  if pg_catalog.strpos(v_def,v_old)=0 then
    raise exception 'Could not locate passenger acceptance expiry guard insertion point';
  end if;
  v_def := pg_catalog.replace(v_def,v_old,v_new);
  execute v_def;
end;
$migration$;
