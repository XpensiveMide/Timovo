create or replace function public.protect_profile_system_fields()
returns trigger
language plpgsql
set search_path=''
as $function$
begin
 if auth.uid() is not null then
  if new.role is distinct from old.role then
   raise exception 'Account role cannot be changed from the profile editor.';
  end if;
  if new.created_at is distinct from old.created_at then
   raise exception 'Account creation metadata cannot be changed.';
  end if;
 end if;
 return new;
end;
$function$;

drop trigger if exists trg_protect_profile_system_fields on public.profiles;
create trigger trg_protect_profile_system_fields
before update on public.profiles
for each row execute function public.protect_profile_system_fields();

revoke all on function public.protect_profile_system_fields() from public,anon,authenticated;
revoke update on public.profiles from authenticated;
grant update(full_name,phone,avatar_url) on public.profiles to authenticated;

