alter table public.bookings add column if not exists state text;
alter table public.drivers add column if not exists operating_state text;
alter table public.drivers add column if not exists operating_city text;

insert into public.service_cities(city,state,country,is_active)
select v.city,v.state,'Nigeria',false
from (values
('Umuahia','Abia'),('Yola','Adamawa'),('Uyo','Akwa Ibom'),('Awka','Anambra'),
('Bauchi','Bauchi'),('Yenagoa','Bayelsa'),('Makurdi','Benue'),('Borno','Maiduguri'),
('Calabar','Cross River'),('Asaba','Delta'),('Abakaliki','Ebonyi'),('Benin City','Edo'),
('Ado-Ekiti','Ekiti'),('Enugu','Enugu'),('Gombe','Gombe'),('Owerri','Imo'),
('Dutse','Jigawa'),('Kaduna','Kaduna'),('Kano','Kano'),('Katsina','Katsina'),
('Birnin Kebbi','Kebbi'),('Lokoja','Kogi'),('Ilorin','Kwara'),('Lafia','Nasarawa'),
('Minna','Niger'),('Abeokuta','Ogun'),('Akure','Ondo'),('Osogbo','Osun'),
('Jos','Plateau'),('Port Harcourt','Rivers'),('Sokoto','Sokoto'),('Jalingo','Taraba'),
('Damaturu','Yobe'),('Gusau','Zamfara'),('Abuja','Federal Capital Territory')
) as v(city,state)
where not exists (
 select 1 from public.service_cities s
 where lower(s.city)=lower(v.city) and lower(s.state)=lower(v.state) and s.country='Nigeria'
);

create or replace function public.driver_set_service_area(p_state text,p_city text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_user_id uuid := auth.uid();
 v_state text := nullif(trim(p_state),'');
 v_city text := nullif(trim(p_city),'');
 v_result jsonb;
begin
 if v_user_id is null then raise exception 'You must be signed in.'; end if;
 if v_state is null or v_city is null then raise exception 'Choose your operating state and city.'; end if;
 if not exists (
   select 1 from public.service_cities s
   where lower(s.state)=lower(v_state) and lower(s.city)=lower(v_city) and s.country='Nigeria'
 ) then raise exception 'Choose a valid Nigerian service location.'; end if;
 update public.drivers
 set operating_state=v_state, operating_city=v_city, is_available=false
 where id=v_user_id
 returning jsonb_build_object('operating_state',operating_state,'operating_city',operating_city,'is_available',is_available)
 into v_result;
 if v_result is null then raise exception 'Driver application not found.'; end if;
 return v_result;
end;
$function$;

revoke all on function public.driver_set_service_area(text,text) from public, anon;
grant execute on function public.driver_set_service_area(text,text) to authenticated;

create or replace function public.driver_set_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_user_id uuid := auth.uid();
 v_available boolean;
begin
 if v_user_id is null then raise exception 'You must be signed in.'; end if;

 if p_available and not exists (
   select 1
   from public.drivers d
   join public.vehicles v on v.driver_id=d.id
   join public.service_cities s
     on lower(s.state)=lower(d.operating_state)
    and lower(s.city)=lower(d.operating_city)
    and s.country='Nigeria'
    and s.is_active=true
   where d.id=v_user_id
     and d.verification_status='approved'
     and d.vehicle_arrangement in ('own_vehicle','partner_vehicle','rented_leased')
 ) then
   raise exception 'Your service area must be active, your driver account approved, and a vehicle registered before going online.';
 end if;

 perform set_config('timovo.driver_availability','on',true);
 update public.drivers set is_available=p_available
 where id=v_user_id and verification_status='approved'
 returning is_available into v_available;
 if not found then raise exception 'Only approved drivers can change availability.'; end if;
 return jsonb_build_object('is_available',v_available);
end;
$function$;

revoke all on function public.driver_set_availability(boolean) from public, anon;
grant execute on function public.driver_set_availability(boolean) to authenticated;

-- Public city directory remains readable; inactive locations are visible for planning but not dispatch.
drop policy if exists "Public can view service cities" on public.service_cities;
create policy "Public can view service cities"
on public.service_cities for select to anon, authenticated using (true);


