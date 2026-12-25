-- Overall pilot status must require both core TIMOVO services in the pilot city.
-- Keep the status review-only: external legal, payment, backup and security gates
-- remain explicit and must be closed before any public launch.
DO $migration$
DECLARE
  v_definition text;
  v_old_status text := 'case when v_car_pilot_ready then ''PILOT_REVIEW_REQUIRED'' else ''NO_GO'' end';
  v_new_status text := 'case when v_car_pilot_ready and v_parcel_pilot_ready then ''PILOT_REVIEW_REQUIRED'' else ''NO_GO'' end';
  v_old_external text := '''Enable Supabase leaked-password protection before public launch.''';
  v_new_external text := $gates$
    'Obtain the CAC certificate and confirm the registered business objects cover passenger transport and courier/logistics activity.',
    'Obtain written NIPOST CLRD classification and the correct licence category/scope for TIMOVO''s contracting, custody, payment and third-party parcel delivery model.',
    'Obtain written operator, vehicle, driver/rider and parcel-dispatch approvals for Ekiti, Ondo, Lagos and FCT; confirm FCT passenger e-hailing requirements separately.',
    'Close the driver payout finalization security contract; no real transfers until concurrency, verification and timeout reconciliation are proven.',
    'Complete encrypted database, Auth and Storage backup restoration in an isolated Supabase project; no production backup is considered proven until restore smoke tests pass.',
    'Enable Supabase leaked-password protection before public launch.'
$gates$;
BEGIN
  SELECT pg_get_functiondef('public.admin_get_launch_readiness()'::regprocedure)
    INTO v_definition;
  IF v_definition IS NULL
     OR position(v_old_status in v_definition)=0
     OR position(v_old_external in v_definition)=0 THEN
    RAISE EXCEPTION 'Launch readiness function changed; refusing to apply an unverified replacement';
  END IF;
  v_definition:=replace(v_definition,v_old_status,v_new_status);
  v_definition:=replace(v_definition,v_old_external,v_new_external);
  EXECUTE v_definition;
END
$migration$;
