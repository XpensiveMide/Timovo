create schema if not exists private;
create table public.service_cities(
 id uuid primary key,city text not null,state text not null,country text not null,is_active boolean not null
);
insert into public.service_cities(id,city,state,country,is_active) values
 ('00000000-0000-4000-8000-000000000001','Ado-Ekiti','Ekiti','Nigeria',true),
 ('00000000-0000-4000-8000-000000000002','Akure','Ondo','Nigeria',true),
 ('00000000-0000-4000-8000-000000000003','Abuja','Federal Capital Territory','Nigeria',false),
 ('00000000-0000-4000-8000-000000000004','Lagos','Lagos','Nigeria',true);
create or replace function private.timovo_service_area_compliance_snapshot(p_city_id uuid,p_service_mode text)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object(
  'ready',coalesce((select c.city<>'Lagos' from public.service_cities c where c.id=p_city_id),false),
  'missing_checks',case when coalesce((select c.city<>'Lagos' from public.service_cities c where c.id=p_city_id),false) then '[]'::jsonb else '["insurance_liability"]'::jsonb end
 );
$$;
create or replace function private.timovo_pilot_driver_vehicle_setup_ready(p_city text,p_state text,p_service_mode text)
returns boolean language sql stable set search_path='' as $$
 select p_city in ('Ado-Ekiti','Abuja');
$$;
create or replace function public.admin_get_launch_readiness()
returns jsonb language plpgsql security definer set search_path='' as $function$
declare v_markets jsonb;
begin
 with target(city,state) as (
  values ('Ado-Ekiti'::text,'Ekiti'::text),('Akure'::text,'Ondo'::text),
   ('Abuja'::text,'Federal Capital Territory'::text),('Lagos'::text,'Lagos'::text)
 ), city_rows as (
  select t.city,t.state,c.id,c.is_active from target t
  left join public.service_cities c on lower(c.city)=lower(t.city)
   and lower(c.state)=lower(t.state) and c.country='Nigeria'
 )
 select coalesce(jsonb_agg(jsonb_build_object(
  'city',c.city,'state',c.state,'is_active',coalesce(c.is_active,false),
  'car_ride_ready',coalesce((private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->>'ready')::boolean,false),
  'car_ride_missing_checks',coalesce(private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->'missing_checks','[]'::jsonb),
  'motorcycle_parcel_ready',coalesce((private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->>'ready')::boolean,false),
  'motorcycle_parcel_missing_checks',coalesce(private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->'missing_checks','[]'::jsonb)
 ) order by case c.city when 'Ado-Ekiti' then 1 when 'Akure' then 2 when 'Abuja' then 3 else 4 end),'[]'::jsonb)
 into v_markets from city_rows c;
 return jsonb_build_object('markets',v_markets);
end;
$function$;

\ir ../migrations/20261228190000_per_market_operational_readiness_detail.sql

do $test$
declare
 v_result jsonb;
 v_markets jsonb;
begin
 v_result:=public.admin_get_launch_readiness();
 v_markets:=v_result->'markets';
 if jsonb_array_length(v_markets)<>4 then raise exception 'Expected four market rows'; end if;
 if (v_markets->0->>'car_ride_operational_data_ready')::boolean is distinct from true then
  raise exception 'Ado-Ekiti should pass its active, compliance and driver/vehicle readiness fixture';
 end if;
 if (v_markets->1->>'car_ride_operational_data_ready')::boolean is distinct from false then
  raise exception 'Akure must remain not ready without its own driver/vehicle/FairFare/payout setup';
 end if;
 if (v_markets->2->>'car_ride_operational_data_ready')::boolean is distinct from false then
  raise exception 'Abuja must remain not ready while its directory entry is inactive';
 end if;
 if (v_markets->3->>'car_ride_operational_data_ready')::boolean is distinct from false then
  raise exception 'Lagos must remain not ready while its compliance evidence is incomplete';
 end if;
 if (v_markets->0->>'motorcycle_parcel_operational_data_ready')::boolean is distinct from true then
  raise exception 'Ado-Ekiti motorcycle parcel data gate should be independently represented';
 end if;
 if (v_markets->1->>'motorcycle_parcel_driver_vehicle_ready')::boolean is distinct from false then
  raise exception 'Motorcycle readiness must be evaluated per city and service mode';
 end if;
end
$test$;

-- A driver/vehicle setup in Abuja must not satisfy the Ado-Ekiti parcel pilot.
create or replace function private.timovo_pilot_driver_vehicle_setup_ready(p_city text,p_state text,p_service_mode text)
returns boolean language sql stable set search_path='' as $$
 select p_city='Abuja';
$$;
create or replace function public.admin_get_launch_readiness()
returns jsonb language plpgsql security definer set search_path='' as $function$
declare
 v_parcel_pilot_ready boolean:=true;
begin
  return jsonb_build_object('pilot_motorcycle_parcel_ready',v_parcel_pilot_ready);
end;
$function$;

\ir ../migrations/20261228193000_scope_motorcycle_pilot_readiness_to_first_market.sql

do $test$
declare v_result jsonb;
begin
 if private.timovo_pilot_driver_vehicle_setup_ready('Abuja','Federal Capital Territory','motorcycle_parcel') is distinct from true then
  raise exception 'Fixture must contain motorcycle driver/vehicle readiness in Abuja';
 end if;
 v_result:=public.admin_get_launch_readiness();
 if (v_result->>'pilot_motorcycle_parcel_ready')::boolean is distinct from false then
  raise exception 'Ado-Ekiti motorcycle pilot must remain not ready when the only ready driver/vehicle is in Abuja';
 end if;
end
$test$;
