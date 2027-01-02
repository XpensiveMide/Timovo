create or replace function public.timovo_save_communication_preferences(
  p_marketing_email boolean,
  p_marketing_sms boolean,
  p_marketing_push boolean
)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user_id uuid := auth.uid();
  v_opt_in boolean := coalesce(p_marketing_email,false)
                    or coalesce(p_marketing_sms,false)
                    or coalesce(p_marketing_push,false);
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  insert into public.timovo_communication_preferences
    (user_id, marketing_email, marketing_sms, marketing_push, updated_at)
  values
    (v_user_id, coalesce(p_marketing_email,false), coalesce(p_marketing_sms,false),
     coalesce(p_marketing_push,false), now())
  on conflict (user_id) do update
    set marketing_email = excluded.marketing_email,
        marketing_sms = excluded.marketing_sms,
        marketing_push = excluded.marketing_push,
        updated_at = now();

  update public.timovo_account_consents
     set marketing_opt_in = v_opt_in,
         marketing_updated_at = now()
   where user_id = v_user_id;

  if not found then
    raise exception 'No recorded account consent exists. Please contact TIMOVO support.' using errcode = '23503';
  end if;
end;
$function$;

revoke all on function public.timovo_save_communication_preferences(boolean,boolean,boolean) from public, anon, authenticated;
grant execute on function public.timovo_save_communication_preferences(boolean,boolean,boolean) to authenticated;