-- Store proof-of-access details for partner and rental vehicle arrangements.
-- Drivers can only change their own arrangement; every save keeps them offline.

CREATE OR REPLACE FUNCTION public.driver_save_vehicle_access_details(
  p_arrangement text,
  p_partner_owner_name text DEFAULT NULL,
  p_partner_owner_phone text DEFAULT NULL,
  p_partner_vehicle_permission boolean DEFAULT false,
  p_rental_provider text DEFAULT NULL,
  p_rental_agreement_reference text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_arrangement text := nullif(btrim(p_arrangement), '');
  v_owner_name text := nullif(btrim(p_partner_owner_name), '');
  v_owner_phone text := nullif(btrim(p_partner_owner_phone), '');
  v_rental_provider text := nullif(btrim(p_rental_provider), '');
  v_rental_reference text := nullif(btrim(p_rental_agreement_reference), '');
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'You must be signed in.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user_id) THEN
    RAISE EXCEPTION 'Administrator accounts cannot edit driver vehicle arrangements.';
  END IF;

  IF v_arrangement NOT IN ('own_vehicle','partner_vehicle','rented_leased','no_vehicle') THEN
    RAISE EXCEPTION 'Choose a valid vehicle arrangement.';
  END IF;

  IF v_arrangement = 'partner_vehicle' THEN
    IF v_owner_name IS NULL OR length(v_owner_name) < 2 OR length(v_owner_name) > 100 THEN
      RAISE EXCEPTION 'Enter the partner vehicle owner’s full name.';
    END IF;
    IF v_owner_phone IS NULL OR length(v_owner_phone) < 7 OR length(v_owner_phone) > 25
       OR v_owner_phone !~ '^[+0-9() -]+$' THEN
      RAISE EXCEPTION 'Enter a valid partner vehicle owner contact number.';
    END IF;
    IF p_partner_vehicle_permission IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Confirm that you have the vehicle owner’s permission before saving.';
    END IF;
  END IF;

  IF v_arrangement = 'rented_leased' THEN
    IF v_rental_provider IS NULL OR length(v_rental_provider) < 2 OR length(v_rental_provider) > 120 THEN
      RAISE EXCEPTION 'Enter the rental or leasing provider name.';
    END IF;
    IF v_rental_reference IS NOT NULL AND length(v_rental_reference) > 100 THEN
      RAISE EXCEPTION 'The rental agreement reference is too long.';
    END IF;
  END IF;

  PERFORM set_config('timovo.driver_availability','on',true);

  UPDATE public.drivers
     SET vehicle_arrangement = v_arrangement,
         partner_vehicle_owner_name = CASE WHEN v_arrangement = 'partner_vehicle' THEN v_owner_name ELSE NULL END,
         partner_vehicle_owner_phone = CASE WHEN v_arrangement = 'partner_vehicle' THEN v_owner_phone ELSE NULL END,
         partner_vehicle_permission = CASE WHEN v_arrangement = 'partner_vehicle' THEN true ELSE NULL END,
         rental_provider = CASE WHEN v_arrangement = 'rented_leased' THEN v_rental_provider ELSE NULL END,
         rental_agreement_reference = CASE WHEN v_arrangement = 'rented_leased' THEN v_rental_reference ELSE NULL END,
         is_available = false
   WHERE id = v_user_id
   RETURNING jsonb_build_object(
     'vehicle_arrangement', vehicle_arrangement,
     'partner_vehicle_owner_name', partner_vehicle_owner_name,
     'partner_vehicle_owner_phone', partner_vehicle_owner_phone,
     'partner_vehicle_permission', partner_vehicle_permission,
     'rental_provider', rental_provider,
     'rental_agreement_reference', rental_agreement_reference,
     'is_available', is_available
   ) INTO v_result;

  IF v_result IS NULL THEN
    RAISE EXCEPTION 'Driver application not found.';
  END IF;

  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_save_vehicle_access_details(text,text,text,boolean,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_save_vehicle_access_details(text,text,text,boolean,text,text) TO authenticated;
