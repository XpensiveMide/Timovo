
alter table public.support_case_messages
  drop constraint support_case_messages_case_id_fkey;
alter table public.support_case_messages
  add constraint support_case_messages_case_id_fkey
  foreign key (case_id) references public.support_cases(id) on delete restrict;
