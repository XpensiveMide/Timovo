alter table public.support_cases drop constraint if exists support_cases_priority_check;
alter table public.support_cases add constraint support_cases_priority_check
 check (priority in ('normal','high','urgent'));