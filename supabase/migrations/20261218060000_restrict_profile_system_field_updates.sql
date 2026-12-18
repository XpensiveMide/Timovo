-- Prevent direct client updates to profile identity and system-managed metadata.
-- Users retain permission to update only their own editable profile fields
-- (full_name, phone, avatar_url), subject to the existing RLS policy.
--
-- A column-level REVOKE alone is insufficient when the role also has table-level
-- UPDATE: PostgreSQL's table privilege would still authorize protected columns.
-- Remove the table-level grant first, then grant only the intended editable fields.
begin;

revoke update on table public.profiles from authenticated, anon;
revoke update (id, role, created_at, updated_at)
on table public.profiles
from authenticated, anon;

grant update (full_name, phone, avatar_url)
on table public.profiles
to authenticated;

comment on column public.profiles.role is
 'System-managed account role. Changes must use authorized administrative workflows.';

commit;
