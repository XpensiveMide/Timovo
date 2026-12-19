-- Extend the existing authenticated support workflow for business and fleet partnership enquiries.
-- No anonymous contact endpoint is created and no message is sent.
BEGIN;
ALTER TABLE public.support_cases
  DROP CONSTRAINT IF EXISTS support_cases_category_check;
ALTER TABLE public.support_cases
  ADD CONSTRAINT support_cases_category_check
  CHECK (category IN ('trip','payment','account','driver','partnership','safety','other'));
COMMIT;
