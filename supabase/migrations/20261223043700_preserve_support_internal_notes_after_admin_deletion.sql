alter table public.support_case_internal_notes alter column author_id drop not null;
alter table public.support_case_internal_notes drop constraint if exists support_case_internal_notes_author_id_fkey;
alter table public.support_case_internal_notes add constraint support_case_internal_notes_author_id_fkey
 foreign key(author_id) references auth.users(id) on delete set null;