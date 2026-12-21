revoke update on table public.profiles from authenticated;
grant update (full_name, phone, avatar_url, updated_at) on table public.profiles to authenticated;
