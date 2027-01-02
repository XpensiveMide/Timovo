create or replace function public.timovo_before_user_created(event jsonb)
returns jsonb
language plpgsql
as $$
declare
  signup_provider text;
begin
  signup_provider := lower(coalesce(event->'user'->'app_metadata'->>'provider', ''));

  if signup_provider in ('google', 'facebook', 'x', 'custom:tiktok', 'tiktok') then
    return jsonb_build_object(
      'error',
      jsonb_build_object(
        'message', 'Create your TIMOVO account with your phone number or email first. Then connect this social account from your signed-in account settings.',
        'http_code', 403
      )
    );
  end if;

  return '{}'::jsonb;
end;
$$;

grant usage on schema public to supabase_auth_admin;
revoke all on function public.timovo_before_user_created(jsonb) from public, anon, authenticated;
grant execute on function public.timovo_before_user_created(jsonb) to supabase_auth_admin;