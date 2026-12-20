DO $block$
BEGIN
  BEGIN
    INSERT INTO public.support_cases(user_id,category,subject,priority)
    VALUES ('44444444-4444-4444-8444-444444444444','partnership','Before migration','normal');
    RAISE EXCEPTION 'Pre-migration partnership category unexpectedly succeeded';
  EXCEPTION WHEN check_violation THEN
    NULL;
  END;
END
$block$;
