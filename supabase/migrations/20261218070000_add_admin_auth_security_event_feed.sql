-- Expose a minimal authentication security event feed to MFA-verified administrators.
-- Never return IP addresses, email addresses, user IDs, tokens, or raw audit payloads.
create or replace function public.admin_list_auth_security_events(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $function$
declare
  v_user uuid := auth.uid();
begin
  perform public.assert_admin_mfa();
  if v_user is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_user
  ) then
    raise exception 'Administrator access required.' using errcode='42501';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'event_time', e.created_at,
      'event_type', e.event_type,
      'severity', e.severity
    ) order by e.created_at desc)
    from (
      select
        a.created_at,
        case
          when a.payload->>'action' = 'verification_attempted' then 'Authenticator verification attempted'
          when a.payload->>'action' = 'challenge_created' then 'Authenticator challenge created'
          when a.payload->>'action' = 'token_revoked' then 'Session revoked'
          when a.payload->>'action' = 'token_refreshed' then 'Session token refreshed'
          when a.payload->>'action' = 'user_modified' then 'Account security settings changed'
          when a.payload->>'action' = 'login' then 'Account sign-in'
          when a.payload->>'action' = 'logout' then 'Account sign-out'
          else 'Authentication event'
        end as event_type,
        case
          when a.payload->>'action' = 'verification_attempted' then 'review'
          when a.payload->>'action' = 'user_modified' then 'review'
          else 'info'
        end as severity
      from auth.audit_log_entries a
      where a.created_at >= now() - interval '30 days'
        and a.payload->>'action' in (
          'verification_attempted','challenge_created','token_revoked',
          'token_refreshed','user_modified','login','logout'
        )
      order by a.created_at desc
      limit greatest(1, least(coalesce(p_limit,50),100))
    ) e
  ), '[]'::jsonb);
end;
$function$;

revoke all on function public.admin_list_auth_security_events(integer) from public, anon;
grant execute on function public.admin_list_auth_security_events(integer) to authenticated;
