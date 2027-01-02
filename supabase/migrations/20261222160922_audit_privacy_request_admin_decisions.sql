CREATE TABLE IF NOT EXISTS public.timovo_privacy_request_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES public.timovo_privacy_requests(id) ON DELETE CASCADE,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  old_status text,
  new_status text NOT NULL,
  event_type text NOT NULL DEFAULT 'status_changed' CHECK (event_type IN ('status_changed','admin_note_changed')),
  occurred_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.timovo_privacy_request_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.timovo_privacy_request_events FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.timovo_privacy_request_events TO authenticated;
GRANT ALL ON public.timovo_privacy_request_events TO service_role;

DROP POLICY IF EXISTS "AAL2 admins read privacy request events" ON public.timovo_privacy_request_events;
CREATE POLICY "AAL2 admins read privacy request events"
ON public.timovo_privacy_request_events
FOR SELECT TO authenticated
USING (
  COALESCE((SELECT auth.jwt())->>'aal','aal1')='aal2'
  AND EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=(SELECT auth.uid()))
  AND private.timovo_session_is_active()
);

CREATE OR REPLACE FUNCTION private.audit_privacy_request_admin_decision()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_event_type text;
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    v_event_type := 'status_changed';
  ELSIF NEW.admin_note IS DISTINCT FROM OLD.admin_note THEN
    v_event_type := 'admin_note_changed';
  ELSE
    RETURN NEW;
  END IF;

  INSERT INTO public.timovo_privacy_request_events
    (request_id, actor_user_id, old_status, new_status, event_type, occurred_at)
  VALUES
    (NEW.id, (SELECT auth.uid()), OLD.status, NEW.status, v_event_type, now());

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.audit_privacy_request_admin_decision() FROM PUBLIC, anon, authenticated, service_role;

DROP TRIGGER IF EXISTS trg_audit_privacy_request_admin_decision
ON public.timovo_privacy_requests;

CREATE TRIGGER trg_audit_privacy_request_admin_decision
AFTER UPDATE OF status, admin_note
ON public.timovo_privacy_requests
FOR EACH ROW
EXECUTE FUNCTION private.audit_privacy_request_admin_decision();