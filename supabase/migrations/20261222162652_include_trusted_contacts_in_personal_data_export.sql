create or replace function public.timovo_export_trusted_contacts()
returns table (
  id uuid,
  contact_name text,
  phone_e164 text,
  relationship text,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  return query
    select c.id,c.contact_name,c.phone_e164,c.relationship,c.created_at,c.updated_at
    from private.timovo_trusted_contacts c
    where c.user_id = v_user_id
    order by c.created_at asc;
end;
$function$;
revoke all on function public.timovo_export_trusted_contacts() from public, anon, authenticated;
grant execute on function public.timovo_export_trusted_contacts() to authenticated;