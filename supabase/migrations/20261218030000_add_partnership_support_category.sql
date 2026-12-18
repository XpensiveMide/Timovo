-- Extend the existing authenticated support workflow for business and fleet partnership enquiries.
-- No anonymous contact endpoint is created and no message is sent.
begin;
alter table public.support_cases drop constraint if exists support_cases_category_check;
alter table public.support_cases add constraint support_cases_category_check
 check (category in ('trip','payment','account','driver','partnership','safety','other'));
commit;
