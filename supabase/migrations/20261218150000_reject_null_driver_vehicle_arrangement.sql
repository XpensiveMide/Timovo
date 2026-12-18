-- Reject NULL/blank vehicle arrangement values before the allow-list comparison.
-- This preserves the existing ownership, permission, validation and offline safeguards.
begin;
create or replace function public.driver_save_vehicle_access_details(
  p_arrangement text,
  p_partner_owner_name text default null,
  p_partner_owner_phone text default null,
  p_partner_vehicle_permission boolean default false,
  p_rental_provider text default null,
  p_rental_agreement_reference text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_user_id uuid := auth.uid();
  v_arrangement text := nullif(btrim(p_arrangement), '');
  v_owner_name text := nullif(btrim(p_partner_owner_name), '');
  v_owner_phone text := nullif(btrim(p_partner_owner_phone), '');
  v_rental_provider text := nullif(btrim(p_rental_provider), '');
  v_rental_reference text := nullif(btrim(p_rental_agreement_reference), '');
  v_result jsonb;
begin
  if v_user_id is null then
    raise exception 'You must be signed in.';
  end if;

  if exists (select 1 from public.admin_users a where a.user_id = v_user_id) then
    raise exception 'Administrator accounts cannot edit driver vehicle arrangements.';
  end if;

  if v_arrangement is null or v_arrangement not in ('own_vehicle','partner_vehicle','rented_leased','no_vehicle') then
    raise exception 'Choose a valid vehicle arrangement.';
  end if;

  if v_arrangement = 'partner_vehicle' then
    if v_owner_name is null or length(v_owner_name) < 2 or length(v_owner_name) > 100 then
      raise exception 'Enter the partner vehicle owner’s full name.';
    end if;
    if v_owner_phone is null or length(v_owner_phone) < 7 or length(v_owner_phone) > 25
       or v_owner_phone !~ '^[+0-9() -]+$' then
      raise exception 'Enter a valid partner vehicle owner contact number.';
    end if;
    if p_partner_vehicle_permission is distinct from true then
      raise exception 'Confirm that you have the vehicle owner’s permission before saving.';
    end if;
  end if;

  if v_arrangement = 'rented_leased' then
    if v_rental_provider is null or length(v_rental_provider) < 2 or length(v_rental_provider) > 120 then
      raise exception 'Enter the rental or leasing provider name.';
    end if;
    if v_rental_reference is not null and length(v_rental_reference) > 100 then
      raise exception 'The rental agreement reference is too long.';
    end if;
  end if;

  perform set_config('timovo.driver_availability','on',true);

  update public.drivers
     set vehicle_arrangement = v_arrangement,
         partner_vehicle_owner_name = case when v_arrangement = 'partner_vehicle' then v_owner_name else null end,
         partner_vehicle_owner_phone = case when v_arrangement = 'partner_vehicle' then v_owner_phone else null end,
         partner_vehicle_permission = case when v_arrangement = 'partner_vehicle' then true else null end,
         rental_provider = case when v_arrangement = 'rented_leased' then v_rental_provider else null end,
         rental_agreement_reference = case when v_arrangement = 'rented_leased' then v_rental_reference else null end,
         is_available = false
   where id = v_user_id
   returning jsonb_build_object(
     'vehicle_arrangement', vehicle_arrangement,
     'partner_vehicle_owner_name', partner_vehicle_owner_name,
     'partner_vehicle_owner_phone', partner_vehicle_owner_phone,
     'partner_vehicle_permission', partner_vehicle_permission,
     'rental_provider', rental_provider,
     'rental_agreement_reference', rental_agreement_reference,
     'is_available', is_available
   ) into v_result;

  if v_result is null then
    raise exception 'Driver application not found.';
  end if;

  return v_result;
end;
$function$;

revoke all on function public.driver_save_vehicle_access_details(text,text,text,boolean,text,text) from public, anon;
grant execute on function public.driver_save_vehicle_access_details(text,text,text,boolean,text,text) to authenticated;
commit;
