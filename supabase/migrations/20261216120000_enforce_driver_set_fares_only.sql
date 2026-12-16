-- TIMOVO strict driver-set fare policy.
-- Driver quotes are final offers; passengers may accept or decline only.
-- Keep legacy negotiation columns/functions for compatibility, but make them inert.

begin;

create or replace function public.timovo_enforce_driver_set_fares_only()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  new.negotiation_enabled := false;
  new.negotiation_status := 'none';
  new.passenger_counter_fare := null;
  new.driver_counter_fare := null;
  new.countered_at := null;
  new.counter_response_at := null;
  return new;
end;
$function$;

revoke all on function public.timovo_enforce_driver_set_fares_only()
  from public, anon, authenticated, service_role;

drop trigger if exists timovo_driver_set_fares_only on public.driver_offers;
create trigger timovo_driver_set_fares_only
before insert or update of negotiation_enabled, negotiation_status,
  passenger_counter_fare, driver_counter_fare, countered_at, counter_response_at
on public.driver_offers
for each row
execute function public.timovo_enforce_driver_set_fares_only();

-- Clear any legacy counteroffer state. The current production offer table
-- was checked before this migration and contains no offer rows.
update public.driver_offers
set negotiation_enabled = false,
    negotiation_status = 'none',
    passenger_counter_fare = null,
    driver_counter_fare = null,
    countered_at = null,
    counter_response_at = null
where negotiation_enabled is distinct from false
   or negotiation_status is distinct from 'none'
   or passenger_counter_fare is not null
   or driver_counter_fare is not null
   or countered_at is not null
   or counter_response_at is not null;

-- Disable direct RPC access as well as removing the controls from the app.
revoke all on function public.customer_counter_driver_offer(uuid, numeric)
  from public, anon, authenticated, service_role;
revoke all on function public.driver_counter_customer_offer(uuid, numeric)
  from public, anon, authenticated, service_role;
revoke all on function public.driver_respond_to_counteroffer(uuid, boolean)
  from public, anon, authenticated, service_role;
revoke all on function public.customer_decline_driver_counteroffer(uuid)
  from public, anon, authenticated, service_role;

comment on function public.timovo_enforce_driver_set_fares_only() is
  'Forces driver_offers to use the original driver-submitted fare only; legacy counteroffer fields remain inert.';

commit;