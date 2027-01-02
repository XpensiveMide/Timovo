
alter table public.timovo_privacy_requests
  drop constraint timovo_privacy_requests_user_id_fkey;

alter table public.timovo_privacy_requests
  add constraint timovo_privacy_requests_user_id_fkey
  foreign key (user_id)
  references auth.users(id)
  on delete restrict;
