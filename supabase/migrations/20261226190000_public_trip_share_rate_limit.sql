-- Rate-limit public trip-share lookups without storing raw bearer tokens.
-- Apply only after the Edge Function and trip-share page are deployed and verified.
CREATE TABLE IF NOT EXISTS private.timovo_trip_share_rate_limits (
  token_hash bytea PRIMARY KEY,
  window_started_at timestamptz NOT NULL,
  request_count integer NOT NULL CHECK (request_count >= 0),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT timovo_trip_share_rate_hash_length CHECK (pg_catalog.octet_length(token_hash) = 32)
);

CREATE INDEX IF NOT EXISTS timovo_trip_share_rate_limits_updated_idx
  ON private.timovo_trip_share_rate_limits(updated_at);

ALTER TABLE private.timovo_trip_share_rate_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.timovo_trip_share_rate_limits FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.consume_public_trip_share_rate_limit(p_token_hash bytea)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_count integer;
  v_now timestamptz := pg_catalog.clock_timestamp();
BEGIN
  -- Bounded opportunistic cleanup keeps expired rate-limit keys from accumulating.
  WITH stale AS (
    SELECT token_hash
    FROM private.timovo_trip_share_rate_limits
    WHERE updated_at < v_now - interval '24 hours'
    ORDER BY updated_at
    LIMIT 100
    FOR UPDATE SKIP LOCKED
  )
  DELETE FROM private.timovo_trip_share_rate_limits AS old
  USING stale
  WHERE old.token_hash = stale.token_hash;

  IF p_token_hash IS NULL OR pg_catalog.octet_length(p_token_hash) <> 32 THEN
    RETURN false;
  END IF;

  INSERT INTO private.timovo_trip_share_rate_limits AS current_limit
    (token_hash, window_started_at, request_count, updated_at)
  VALUES
    (p_token_hash, v_now, 1, v_now)
  ON CONFLICT (token_hash) DO UPDATE
    SET window_started_at = CASE
          WHEN current_limit.window_started_at <= v_now - interval '1 minute' THEN v_now
          ELSE current_limit.window_started_at
        END,
        request_count = CASE
          WHEN current_limit.window_started_at <= v_now - interval '1 minute' THEN 1
          ELSE current_limit.request_count + 1
        END,
        updated_at = v_now
  RETURNING request_count INTO v_count;

  RETURN v_count <= 12;
END;
$function$;

REVOKE ALL ON FUNCTION public.consume_public_trip_share_rate_limit(bytea) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.consume_public_trip_share_rate_limit(bytea) TO service_role;

-- Retire direct RPC access only after the new Edge Function and page are deployed.
REVOKE ALL ON FUNCTION public.get_public_trip_share(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_public_trip_share(text) TO service_role;
