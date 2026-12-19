-- Align the support RPC allow-list with the existing partnership support category.
BEGIN;
CREATE OR REPLACE FUNCTION public.customer_open_support_case(p_booking_id uuid,p_category text,p_subject text,p_message text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  v_user uuid := auth.uid();
  v_case uuid;
  v_number bigint;
  v_booking public.bookings%rowtype;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Sign in to contact TIMOVO support.'; END IF;
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_user) THEN
    RAISE EXCEPTION 'Administrator accounts cannot open customer support cases.' USING errcode='42501';
  END IF;
  IF p_category IS NULL OR p_category NOT IN ('trip','payment','account','driver','partnership','safety','other') THEN
    RAISE EXCEPTION 'Choose a valid support category.';
  END IF;
  IF p_subject IS NULL OR char_length(btrim(p_subject)) NOT BETWEEN 5 AND 120 THEN
    RAISE EXCEPTION 'Subject must be 5–120 characters.';
  END IF;
  IF p_message IS NULL OR char_length(btrim(p_message)) NOT BETWEEN 10 AND 3000 THEN
    RAISE EXCEPTION 'Message must be 10–3,000 characters.';
  END IF;
  IF p_booking_id IS NOT NULL THEN
    SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id;
    IF NOT FOUND OR (v_booking.customer_id IS DISTINCT FROM v_user AND v_booking.driver_id IS DISTINCT FROM v_user) THEN
      RAISE EXCEPTION 'You can only attach a booking that belongs to your account.' USING errcode='42501';
    END IF;
  END IF;
  INSERT INTO public.support_cases(user_id,booking_id,category,subject,priority)
  VALUES(v_user,p_booking_id,p_category,btrim(p_subject),CASE WHEN p_category='safety' THEN 'urgent' ELSE 'normal' END)
  RETURNING id,case_number INTO v_case,v_number;
  INSERT INTO public.support_case_messages(case_id,sender_id,body) VALUES(v_case,v_user,btrim(p_message));
  INSERT INTO public.notifications(user_id,notification_type,title,body,booking_id)
  SELECT a.user_id,'new_support_case','New support case','A new support case #'||v_number::text||' requires attention.',p_booking_id
  FROM public.admin_users a;
  RETURN jsonb_build_object('case_id',v_case,'case_number',v_number,'status','open');
END;
$$;
COMMIT;
