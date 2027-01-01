CREATE OR REPLACE FUNCTION public.guard_driver_document_expiry()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog'
AS $function$
DECLARE v_admin boolean;
BEGIN
  IF tg_op = 'INSERT' THEN
    IF new.driver_id IS DISTINCT FROM auth.uid() THEN RAISE EXCEPTION 'You can only upload your own verification documents'; END IF;
    IF NOT EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id='driver-documents' AND o.name=new.object_path) THEN RAISE EXCEPTION 'The uploaded private document file could not be verified. Upload it again.'; END IF;
    IF new.document_type='drivers_license' AND (new.valid_until IS NULL OR new.valid_until <= ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN RAISE EXCEPTION 'Enter a future expiry date for your driver licence'; END IF;
    new.review_status:='pending'; new.review_note:=NULL; new.reviewed_at:=NULL; new.reviewed_by:=NULL; RETURN new;
  END IF;
  SELECT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid()) INTO v_admin;
  IF NOT v_admin THEN RAISE EXCEPTION 'Only TIMOVO administrators can review verification documents'; END IF;
  IF new.driver_id IS DISTINCT FROM old.driver_id OR new.document_type IS DISTINCT FROM old.document_type OR new.object_path IS DISTINCT FROM old.object_path OR new.valid_until IS DISTINCT FROM old.valid_until THEN
    RAISE EXCEPTION 'Document ownership, type, file and expiry cannot be edited. Upload a replacement.';
  END IF;
  IF new.review_status IS NULL OR new.review_status NOT IN ('approved','rejected') OR new.reviewed_by IS DISTINCT FROM auth.uid() OR new.reviewed_at IS NULL THEN RAISE EXCEPTION 'A valid administrator review decision is required'; END IF;
  PERFORM 1 FROM public.drivers WHERE id=old.driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'The document owner is no longer a registered driver'; END IF;
  IF new.review_status='approved' AND NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='driver-documents' AND o.name=new.object_path) THEN RAISE EXCEPTION 'The private document file is missing. Request a replacement before approval.'; END IF;
  IF new.review_status='approved' AND new.valid_until IS NOT NULL AND new.valid_until < ((now() AT TIME ZONE 'Africa/Lagos')::date) THEN RAISE EXCEPTION 'An expired document cannot be approved'; END IF;
  IF new.review_status='approved' AND new.document_type='drivers_license' AND (new.valid_until IS NULL OR new.valid_until <= ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN RAISE EXCEPTION 'A current driver licence with a future expiry date is required'; END IF;
  IF new.review_status='rejected' AND new.document_type IN ('identity','drivers_license') AND EXISTS(SELECT 1 FROM public.bookings b WHERE b.driver_id=old.driver_id AND b.status IN ('accepted','arrived','in_progress')) THEN RAISE EXCEPTION 'This driver is assigned to an active trip. Finish the trip before rejecting identity or licence documents.'; END IF;
  IF new.review_status='rejected' AND new.document_type IN ('identity','drivers_license') THEN UPDATE public.drivers SET verification_status='pending',is_available=false WHERE id=old.driver_id; END IF;
  RETURN new;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_vehicle_document_review_fields()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog'
AS $function$
DECLARE v_is_admin boolean;
BEGIN
  IF tg_op='INSERT' THEN
    IF new.driver_id IS DISTINCT FROM auth.uid() OR NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=new.vehicle_id AND v.driver_id=new.driver_id) THEN
      RAISE EXCEPTION 'You can only submit documents for your own registered vehicle';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='vehicle-documents' AND o.name=new.object_path) THEN RAISE EXCEPTION 'The uploaded private vehicle document file could not be verified. Upload it again.'; END IF;
    IF new.document_type IN ('insurance','roadworthiness') AND (new.valid_until IS NULL OR new.valid_until <= ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN RAISE EXCEPTION 'Enter a future expiry date for insurance and roadworthiness documents'; END IF;
    new.review_status:='pending'; new.review_note:=NULL; new.reviewed_at:=NULL; new.reviewed_by:=NULL; RETURN new;
  END IF;
  SELECT EXISTS(SELECT 1 FROM public.admin_users a WHERE a.user_id=auth.uid()) INTO v_is_admin;
  IF NOT v_is_admin THEN RAISE EXCEPTION 'Only TIMOVO administrators can review vehicle documents'; END IF;
  IF new.driver_id IS DISTINCT FROM old.driver_id OR new.vehicle_id IS DISTINCT FROM old.vehicle_id OR new.document_type IS DISTINCT FROM old.document_type OR new.object_path IS DISTINCT FROM old.object_path OR new.valid_until IS DISTINCT FROM old.valid_until THEN
    RAISE EXCEPTION 'Document ownership, vehicle, type, file and expiry cannot be edited. Upload a replacement.';
  END IF;
  IF new.review_status IS DISTINCT FROM old.review_status AND new.review_status NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'A valid administrator review decision is required'; END IF;
  IF new.review_status='approved' AND NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='vehicle-documents' AND o.name=new.object_path) THEN RAISE EXCEPTION 'The private vehicle document file is missing. Request a replacement before approval.'; END IF;
  IF new.review_status='approved' AND new.valid_until IS NOT NULL AND new.valid_until < ((now() AT TIME ZONE 'Africa/Lagos')::date) THEN RAISE EXCEPTION 'An expired vehicle document cannot be approved'; END IF;
  IF new.review_status='approved' AND new.document_type IN ('insurance','roadworthiness') AND (new.valid_until IS NULL OR new.valid_until <= ((now() AT TIME ZONE 'Africa/Lagos')::date)) THEN RAISE EXCEPTION 'A current expiry date is required before approval'; END IF;
  RETURN new;
END;
$function$;