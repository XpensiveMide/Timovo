-- TIMOVO uses one final fare submitted by the driver.
-- Legacy negotiation columns/functions remain for compatibility, but no
-- authenticated client may invoke passenger/driver counteroffer RPCs.

begin;

revoke all on function public.customer_counter_driver_offer(uuid, numeric)
  from public, anon, authenticated, service_role;
revoke all on function public.driver_counter_customer_offer(uuid, numeric)
  from public, anon, authenticated, service_role;
revoke all on function public.driver_respond_to_counteroffer(uuid, boolean)
  from public, anon, authenticated, service_role;
revoke all on function public.customer_decline_driver_counteroffer(uuid)
  from public, anon, authenticated, service_role;

comment on function public.customer_counter_driver_offer(uuid, numeric) is
  'Legacy compatibility RPC disabled: passengers accept or decline the driver-set fare and cannot counteroffer.';
comment on function public.driver_counter_customer_offer(uuid, numeric) is
  'Legacy compatibility RPC disabled: drivers submit one final fare.';
comment on function public.driver_respond_to_counteroffer(uuid, boolean) is
  'Legacy compatibility RPC disabled: no passenger counteroffers are supported.';
comment on function public.customer_decline_driver_counteroffer(uuid) is
  'Legacy compatibility RPC disabled: no driver counteroffers are supported.';

commit;
