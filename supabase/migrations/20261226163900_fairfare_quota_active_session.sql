-- Keep direct FairFare quota RPC calls consistent with the active TIMOVO
-- session requirement already enforced by the calling Edge Functions.
-- Preserve the existing signature, ownership, ACL and quota algorithm.
CREATE OR REPLACE FUNCTION public.fairfare_consume_route_quota()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_count integer;
BEGIN
  IF v_user_id IS NULL OR NOT private.timovo_session_is_active() THEN
    RETURN false;
  END IF;

  INSERT INTO private.fairfare_route_rate_limits AS current_limit
    (user_id, window_start, request_count)
  VALUES
    (v_user_id, pg_catalog.date_trunc('minute', pg_catalog.clock_timestamp()), 1)
  ON CONFLICT (user_id) DO UPDATE
    SET window_start = CASE
          WHEN current_limit.window_start < pg_catalog.clock_timestamp() - interval '1 minute'
            THEN pg_catalog.date_trunc('minute', pg_catalog.clock_timestamp())
          ELSE current_limit.window_start
        END,
        request_count = CASE
          WHEN current_limit.window_start < pg_catalog.clock_timestamp() - interval '1 minute'
            THEN 1
          ELSE current_limit.request_count + 1
        END
  RETURNING request_count INTO v_count;

  RETURN v_count <= 10;
END;
$function$;
