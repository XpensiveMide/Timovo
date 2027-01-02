
alter table public.timovo_account_consents
  drop constraint timovo_account_consents_user_id_fkey;
alter table public.timovo_account_consents
  add constraint timovo_account_consents_user_id_fkey
  foreign key (user_id) references auth.users(id) on delete restrict;

alter table public.driver_recruitment_followups
  drop constraint driver_recruitment_followups_driver_id_fkey;
alter table public.driver_recruitment_followups
  add constraint driver_recruitment_followups_driver_id_fkey
  foreign key (driver_id) references public.drivers(id) on delete restrict;

alter table private.timovo_driver_weekly_goals
  drop constraint timovo_driver_weekly_goals_driver_id_fkey;
alter table private.timovo_driver_weekly_goals
  add constraint timovo_driver_weekly_goals_driver_id_fkey
  foreign key (driver_id) references public.drivers(id) on delete restrict;
