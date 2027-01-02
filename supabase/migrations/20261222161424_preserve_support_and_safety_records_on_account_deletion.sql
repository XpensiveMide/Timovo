
alter table public.support_cases
  drop constraint support_cases_user_id_fkey;
alter table public.support_cases
  add constraint support_cases_user_id_fkey
  foreign key (user_id) references auth.users(id) on delete restrict;

alter table public.trip_safety_reports
  drop constraint trip_safety_reports_reporter_id_fkey;
alter table public.trip_safety_reports
  add constraint trip_safety_reports_reporter_id_fkey
  foreign key (reporter_id) references auth.users(id) on delete restrict;

alter table public.trip_safety_reports
  drop constraint trip_safety_reports_reported_user_id_fkey;
alter table public.trip_safety_reports
  add constraint trip_safety_reports_reported_user_id_fkey
  foreign key (reported_user_id) references auth.users(id) on delete restrict;
