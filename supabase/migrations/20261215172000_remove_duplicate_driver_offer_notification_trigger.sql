-- Keep one authoritative trigger for driver-offer notifications.
-- The transactional dispatch trigger covers new offers, counteroffers,
-- declines and acceptance. The legacy negotiation trigger duplicates several
-- of those events and can send passengers/drivers two notifications.
drop trigger if exists trg_notify_driver_offer_changes on public.driver_offers;
drop trigger if exists trg_notify_new_driver_offer on public.driver_offers;

do $$
declare
  v_count integer;
begin
  select count(*)
    into v_count
  from pg_catalog.pg_trigger
  where tgrelid = 'public.driver_offers'::regclass
    and not tgisinternal
    and tgname in (
      'trg_notify_dispatch_offer_events',
      'trg_notify_driver_offer_changes',
      'trg_notify_new_driver_offer'
    );

  if v_count <> 1
     or not exists (
       select 1
       from pg_catalog.pg_trigger
       where tgrelid = 'public.driver_offers'::regclass
         and not tgisinternal
         and tgname = 'trg_notify_dispatch_offer_events'
     ) then
    raise exception 'Expected exactly one authoritative driver-offer notification trigger';
  end if;
end
$$;
