create or replace function public.timovo_apply_referral_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_referrer uuid;
 v_code text := upper(trim(coalesce(p_code,'')));
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if v_code !~ '^[A-Z0-9]{8,12}$' then return jsonb_build_object('applied',false,'reason','invalid_code'); end if;
 select c.user_id into v_referrer
 from public.timovo_referral_codes c
 where c.code = v_code;
 if v_referrer is null or v_referrer = v_user then
  return jsonb_build_object('applied',false,'reason','invalid_code');
 end if;
 insert into public.timovo_referral_attributions(referred_user_id,referrer_user_id,referral_code)
 values(v_user,v_referrer,v_code)
 on conflict(referred_user_id) do nothing;
 if exists(select 1 from public.timovo_referral_attributions a where a.referred_user_id=v_user and a.referrer_user_id=v_referrer) then
  return jsonb_build_object('applied',true);
 end if;
 return jsonb_build_object('applied',false,'reason','already_attributed');
end;
$$;
revoke all on function public.timovo_apply_referral_code(text) from public,anon;
grant execute on function public.timovo_apply_referral_code(text) to authenticated;