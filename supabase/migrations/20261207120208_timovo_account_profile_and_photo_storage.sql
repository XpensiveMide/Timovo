alter table public.profiles
 add column if not exists avatar_url text,
 add column if not exists updated_at timestamptz not null default now();

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('profile-photos','profile-photos',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists "Public can view TIMOVO profile photos" on storage.objects;
create policy "Public can view TIMOVO profile photos" on storage.objects
for select to public using (bucket_id='profile-photos');

drop policy if exists "Users upload own TIMOVO profile photo" on storage.objects;
create policy "Users upload own TIMOVO profile photo" on storage.objects
for insert to authenticated with check (bucket_id='profile-photos' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists "Users update own TIMOVO profile photo" on storage.objects;
create policy "Users update own TIMOVO profile photo" on storage.objects
for update to authenticated using (bucket_id='profile-photos' and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id='profile-photos' and (storage.foldername(name))[1]=auth.uid()::text);

drop policy if exists "Users delete own TIMOVO profile photo" on storage.objects;
create policy "Users delete own TIMOVO profile photo" on storage.objects
for delete to authenticated using (bucket_id='profile-photos' and (storage.foldername(name))[1]=auth.uid()::text);

create or replace function public.touch_profile_updated_at()
returns trigger language plpgsql set search_path=''
as $function$
begin new.updated_at:=now(); return new; end;
$function$;
drop trigger if exists trg_touch_profile_updated_at on public.profiles;
create trigger trg_touch_profile_updated_at before update on public.profiles
for each row execute function public.touch_profile_updated_at();
revoke all on function public.touch_profile_updated_at() from public,anon,authenticated;

