-- Apply consistent passenger-only identity checks to sensitive passenger RPCs.
-- General support remains available to non-admin passenger and driver accounts.

CREATE OR REPLACE FUNCTION public.customer_get_parcel_delivery_status(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_state private.parcel_delivery_state%rowtype;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_user)
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user)
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user AND p.role = 'customer') THEN
    RAISE EXCEPTION 'Only passenger accounts can view parcel delivery status' USING ERRCODE = '42501';
  END IF;

  SELECT s.* INTO v_state
  FROM private.parcel_delivery_state s
  JOIN public.bookings b ON b.id = s.booking_id
  WHERE s.booking_id = p_booking_id AND b.customer_id = v_user;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Parcel delivery not found' USING ERRCODE = '42501';
  END IF;

  RETURN jsonb_build_object(
    'status', v_state.delivery_status,
    'deliveryPin', CASE WHEN v_state.delivery_status IN ('awaiting_rider','rider_assigned','picked_up','in_transit') THEN v_state.delivery_pin ELSE NULL END,
    'pickedUpAt', v_state.picked_up_at,
    'inTransitAt', v_state.in_transit_at,
    'deliveredAt', v_state.delivered_at,
    'updatedAt', v_state.updated_at
  );
END
$function$;

CREATE OR REPLACE FUNCTION public.create_my_trip_share(
  p_booking_id uuid,
  p_duration_minutes integer DEFAULT 60
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_token text;
  v_expiry timestamptz;
  v_id uuid;
  v_recent integer;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_user)
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user)
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user AND p.role = 'customer') THEN
    RAISE EXCEPTION 'Sign in as a passenger to share a trip' USING ERRCODE = '42501';
  END IF;
  IF p_duration_minutes IS NULL OR p_duration_minutes < 15 OR p_duration_minutes > 120 THEN
    RAISE EXCEPTION 'Choose a sharing duration between 15 and 120 minutes';
  END IF;

  SELECT * INTO v_booking
  FROM public.bookings b
  WHERE b.id = p_booking_id AND b.customer_id = v_user
  FOR UPDATE;
  IF NOT FOUND OR v_booking.status NOT IN ('accepted','arrived','in_progress') OR v_booking.driver_id IS NULL THEN
    RAISE EXCEPTION 'Live sharing is available only for your assigned active trip' USING ERRCODE = 'P0002';
  END IF;

  SELECT count(*)::integer INTO v_recent
  FROM private.timovo_trip_share_tokens t
  WHERE t.customer_id = v_user AND t.created_at > pg_catalog.now() - interval '24 hours';
  IF v_recent >= 20 THEN
    RAISE EXCEPTION 'You have reached the daily limit for creating trip links';
  END IF;

  UPDATE private.timovo_trip_share_tokens
  SET revoked_at = pg_catalog.now()
  WHERE booking_id = p_booking_id AND revoked_at IS NULL;

  v_token := pg_catalog.encode(extensions.gen_random_bytes(32),'hex');
  v_expiry := pg_catalog.now() + pg_catalog.make_interval(mins => p_duration_minutes);
  INSERT INTO private.timovo_trip_share_tokens(booking_id,customer_id,token_hash,expires_at)
  VALUES(p_booking_id,v_user,extensions.digest(v_token,'sha256'),v_expiry)
  RETURNING id INTO v_id;

  RETURN pg_catalog.jsonb_build_object(
    'share_id',v_id,'token',v_token,'expires_at',v_expiry,'duration_minutes',p_duration_minutes
  );
END
$function$;

CREATE OR REPLACE FUNCTION public.get_my_trip_share_status(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_share record;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_user)
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user)
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user AND p.role = 'customer') THEN
    RAISE EXCEPTION 'Sign in as the passenger to check trip sharing' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.bookings b WHERE b.id = p_booking_id AND b.customer_id = v_user) THEN
    RAISE EXCEPTION 'Trip not found for this passenger account' USING ERRCODE = 'P0002';
  END IF;

  SELECT t.id,t.expires_at INTO v_share
  FROM private.timovo_trip_share_tokens t
  JOIN public.bookings b ON b.id = t.booking_id
  WHERE t.booking_id = p_booking_id
    AND t.customer_id = v_user
    AND t.revoked_at IS NULL
    AND t.expires_at > pg_catalog.now()
    AND b.status IN ('accepted','arrived','in_progress')
  ORDER BY t.created_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('active',false);
  END IF;
  RETURN pg_catalog.jsonb_build_object('active',true,'share_id',v_share.id,'expires_at',v_share.expires_at);
END
$function$;

CREATE OR REPLACE FUNCTION public.revoke_my_trip_share(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_count integer;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL
     OR EXISTS (SELECT 1 FROM public.drivers d WHERE d.id = v_user)
     OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user)
     OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_user AND p.role = 'customer') THEN
    RAISE EXCEPTION 'Sign in as the passenger to stop trip sharing' USING ERRCODE = '42501';
  END IF;

  UPDATE private.timovo_trip_share_tokens t
  SET revoked_at = pg_catalog.now()
  WHERE t.booking_id = p_booking_id AND t.customer_id = v_user AND t.revoked_at IS NULL;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN pg_catalog.jsonb_build_object('revoked',v_count > 0);
END
$function$;

CREATE OR REPLACE FUNCTION public.customer_list_support_cases()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user) THEN
    RAISE EXCEPTION 'Sign in as a customer or driver to view support cases' USING ERRCODE = '42501';
  END IF;

  RETURN coalesce((
    SELECT jsonb_agg(jsonb_build_object(
      'id',c.id,'case_number',c.case_number,'booking_id',c.booking_id,
      'category',c.category,'subject',c.subject,'status',c.status,
      'priority',c.priority,'created_at',c.created_at,'updated_at',c.updated_at,
      'messages',coalesce((
        SELECT jsonb_agg(jsonb_build_object(
          'id',m.id,'body',m.body,'sender_is_admin',m.sender_is_admin,'created_at',m.created_at
        ) ORDER BY m.created_at)
        FROM public.support_case_messages m WHERE m.case_id = c.id
      ),'[]'::jsonb)
    ) ORDER BY c.updated_at DESC)
    FROM public.support_cases c WHERE c.user_id = v_user
  ),'[]'::jsonb);
END
$function$;

CREATE OR REPLACE FUNCTION public.customer_send_support_message(
  p_case_id uuid,
  p_message text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_case public.support_cases%rowtype;
  v_message uuid;
BEGIN
  IF NOT private.timovo_session_is_active() THEN
    RAISE EXCEPTION 'TIMOVO session is no longer active. Sign in again.' USING ERRCODE = '42501';
  END IF;
  IF v_user IS NULL OR EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id = v_user) THEN
    RAISE EXCEPTION 'Sign in as a customer or driver to reply' USING ERRCODE = '42501';
  END IF;
  IF p_message IS NULL OR char_length(btrim(p_message)) NOT BETWEEN 1 AND 3000 THEN
    RAISE EXCEPTION 'Message must be 1–3,000 characters.';
  END IF;

  SELECT * INTO v_case FROM public.support_cases
  WHERE id = p_case_id AND user_id = v_user FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Support case not found.'; END IF;
  IF v_case.status IN ('resolved','closed') THEN
    RAISE EXCEPTION 'This case is closed. Open a new case if you still need help.';
  END IF;

  INSERT INTO public.support_case_messages(case_id,sender_id,body)
  VALUES(p_case_id,v_user,btrim(p_message)) RETURNING id INTO v_message;
  UPDATE public.support_cases SET status = 'open',updated_at = now() WHERE id = p_case_id;
  INSERT INTO public.notifications(user_id,notification_type,title,body,booking_id)
  SELECT a.user_id,'support_case_reply','Customer replied to support case',
    'A customer has replied to support case #' || v_case.case_number::text || '.',v_case.booking_id
  FROM public.admin_users a;
  RETURN jsonb_build_object('message_id',v_message,'status','sent');
END
$function$;

REVOKE ALL ON FUNCTION public.customer_get_parcel_delivery_status(uuid),
  public.create_my_trip_share(uuid,integer),
  public.get_my_trip_share_status(uuid),
  public.revoke_my_trip_share(uuid),
  public.customer_list_support_cases(),
  public.customer_send_support_message(uuid,text)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_get_parcel_delivery_status(uuid),
  public.create_my_trip_share(uuid,integer),
  public.get_my_trip_share_status(uuid),
  public.revoke_my_trip_share(uuid),
  public.customer_list_support_cases(),
  public.customer_send_support_message(uuid,text)
TO authenticated;
