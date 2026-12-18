-- TIMOVO Growth AI: aggregated recruitment and partnership analytics.
-- Administrator-only RPC; returns counts and coarse operating-area summaries, never contact details.
-- Feature-branch draft: replay and review in an isolated Supabase project before production.
begin;

create or replace function public.admin_get_growth_analytics()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists (
  select 1 from public.admin_users a where a.user_id = v_user
 ) then
  raise exception 'Administrator access required.' using errcode = '42501';
 end if;

 return jsonb_build_object(
  'generated_at', now(),
  'driver_applications_by_status', coalesce((
   select jsonb_agg(jsonb_build_object('status',q.status,'count',q.total) order by q.status)
   from (
    select coalesce(d.verification_status,'unknown') as status,count(*)::integer as total
    from public.drivers d group by coalesce(d.verification_status,'unknown')
   ) q
  ),'[]'::jsonb),
  'drivers_by_operating_state', coalesce((
   select jsonb_agg(jsonb_build_object('state',q.state,'count',q.total) order by q.state)
   from (
    select btrim(d.operating_state) as state,count(*)::integer as total
    from public.drivers d
    where nullif(btrim(d.operating_state),'') is not null
    group by btrim(d.operating_state)
   ) q
  ),'[]'::jsonb),
  'recruitment_areas_by_state', coalesce((
   select jsonb_agg(jsonb_build_object('state',q.state,'towns',q.total) order by q.state)
   from (
    select btrim(s.state) as state,count(*)::integer as total
    from public.service_cities s
    where s.country='Nigeria' and s.is_active=false
      and nullif(btrim(s.state),'') is not null
    group by btrim(s.state)
   ) q
  ),'[]'::jsonb),
  'pipeline_by_status', coalesce((
   select jsonb_agg(jsonb_build_object('status',q.status,'count',q.total) order by q.status)
   from (
    select g.status,count(*)::integer as total
    from public.growth_contacts g group by g.status
   ) q
  ),'[]'::jsonb),
  'pipeline_by_audience', coalesce((
   select jsonb_agg(jsonb_build_object('audience',q.audience,'count',q.total) order by q.audience)
   from (
    select g.audience,count(*)::integer as total
    from public.growth_contacts g group by g.audience
   ) q
  ),'[]'::jsonb),
  'pipeline_total', (select count(*)::integer from public.growth_contacts),
  'follow_ups_due', (select count(*)::integer from public.growth_contacts
    where follow_up_on is not null and follow_up_on <= current_date
      and status not in ('converted','not_interested','suppressed')),
  'follow_ups_overdue', (select count(*)::integer from public.growth_contacts
    where follow_up_on is not null and follow_up_on < current_date
      and status not in ('converted','not_interested','suppressed'))
 );
end;
$$;

revoke all on function public.admin_get_growth_analytics() from public, anon;
grant execute on function public.admin_get_growth_analytics() to authenticated;
commit;
