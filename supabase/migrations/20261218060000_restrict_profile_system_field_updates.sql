-- Prevent direct client updates to profile identity and system-managed metadata.
-- Users retain permission to update only their own editable profile fields
-- (full_name, phone, avatar_url), subject to the existing RLS policy.
begin;

revoke update (id, role, created_at, updated_at)
on table public.profiles
from authenticated, anon;

comment on column public.profiles.role is
 'System-managed account role. Changes must use authorized administrative workflows.';

commit;
