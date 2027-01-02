CREATE UNIQUE INDEX IF NOT EXISTS timovo_one_open_account_deletion_request_per_user_idx
ON public.timovo_privacy_requests (user_id)
WHERE request_type = 'account_deletion'
  AND status IN ('pending', 'under_review');

CREATE OR REPLACE FUNCTION private.prevent_unverified_account_deletion_completion()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  IF NEW.request_type = 'account_deletion'
     AND NEW.status = 'completed'
     AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM 'completed') THEN
    RAISE EXCEPTION 'Account deletion cannot be marked completed until the verified account-closure workflow has finished.'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.prevent_unverified_account_deletion_completion() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_prevent_unverified_account_deletion_completion
ON public.timovo_privacy_requests;

CREATE TRIGGER trg_prevent_unverified_account_deletion_completion
BEFORE INSERT OR UPDATE OF request_type, status
ON public.timovo_privacy_requests
FOR EACH ROW
EXECUTE FUNCTION private.prevent_unverified_account_deletion_completion();