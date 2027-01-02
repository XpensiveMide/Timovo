-- Withdraw unassigned pending fare offers when a city/service loses
-- compliance approval. Accepted/in-progress bookings are deliberately untouched.

create or replace function private.withdraw_offers_for_unready_service_area()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_city_id uuid;
  v_city text;
  v_state text;
  v_mode text;
  v_ready boolean;
begin
  if tg_table_name = 'service_area_compliance' then
    v_city_id := new.service_city_id;
    v_mode := new.service_mode;
  else
    v_city_id := new.id;
    v_mode := null;
  end if;

  select c.city,c.state
    into v_city,v_state
  from public.service_cities c
  where c.id = v_city_id;

  if not found then
    return new;
  end if;

  if tg_table_name = 'service_cities' then
    if new.is_active is true then
      return new;
    end if;
  elsif tg_table_name = 'service_area_compliance' then
    v_ready := private.timovo_service_area_dispatch_approved(v_city,v_state,v_mode);
    if v_ready then
      return new;
    end if;
  end if;

  update public.driver_offers o
     set status = 'rejected',
         negotiation_status = case
           when o.negotiation_status in ('countered','driver_countered')
             then 'rejected'
           else o.negotiation_status
         end,
         counter_response_at = pg_catalog.now()
   where o.status = 'pending'
     and exists (
       select 1
       from public.bookings b
       where b.id = o.booking_id
         and b.status = 'pending'
         and b.driver_id is null
         and lower(btrim(b.city)) = lower(btrim(v_city))
         and lower(btrim(b.state)) = lower(btrim(v_state))
         and (
           (v_mode = 'car_ride' and lower(btrim(b.vehicle_type)) in
             ('car','economy car','comfort car','executive car'))
           or
           (v_mode = 'motorcycle_parcel' and lower(btrim(b.vehicle_type)) = 'motorcycle')
           or
           (v_mode is null and lower(btrim(b.vehicle_type)) in
             ('car','economy car','comfort car','executive car','motorcycle'))
         )
     );

  return new;
end;
$function$;

drop trigger if exists withdraw_offers_when_service_compliance_changes
  on public.service_area_compliance;
create trigger withdraw_offers_when_service_compliance_changes
after insert or update of checks,notes on public.service_area_compliance
for each row
execute function private.withdraw_offers_for_unready_service_area();

drop trigger if exists withdraw_offers_when_service_city_deactivated
  on public.service_cities;
create trigger withdraw_offers_when_service_city_deactivated
after update of is_active on public.service_cities
for each row
when (old.is_active is distinct from new.is_active and new.is_active is false)
execute function private.withdraw_offers_for_unready_service_area();
