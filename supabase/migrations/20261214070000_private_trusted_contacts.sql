-- Private, passenger-owned trusted contacts. Sharing remains an explicit user action.
create table if not exists private.timovo_trusted_contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  contact_name text not null check (char_length(btrim(contact_name)) between 2 and 80),
  phone_e164 text not null check (phone_e164 ~ '^\\+[1-9][0-9]{7,14}$'),
  relationship text not null default 'other'
    check (relationship in ('family','friend','partner','colleague','other')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, phone_e164)
);

alter table private.timovo_trusted_contacts enable row level security;
revoke all on table private.timovo_trusted_contacts from public, anon, authenticated;

create or replace function public.get_my_trusted_contacts()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_contacts jsonb;
begin
  if v_user is null then
    raise exception 'Sign in to view your trusted contacts' using errcode = '42501';
  end if;

  select coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', c.id,
        'contact_name', c.contact_name,
        'phone_e164', c.phone_e164,
        'relationship', c.relationship,
        'created_at', c.created_at
      ) order by c.created_at asc
    ),
    '[]'::jsonb
  )
  into v_contacts
  from private.timovo_trusted_contacts c
  where c.user_id = v_user;

  return v_contacts;
end;
$function$;

create or replace function public.save_my_trusted_contact(
  p_contact_name text,
  p_phone_e164 text,
  p_relationship text default 'other'
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_name text := pg_catalog.btrim(coalesce(p_contact_name,''));
  v_phone text := pg_catalog.btrim(coalesce(p_phone_e164,''));
  v_relationship text := coalesce(p_relationship,'other');
  v_count integer;
  v_id uuid;
begin
  if v_user is null then
    raise exception 'Sign in to save a trusted contact' using errcode = '42501';
  end if;

  if pg_catalog.char_length(v_name) < 2 or pg_catalog.char_length(v_name) > 80 then
    raise exception 'Contact name must be between 2 and 80 characters';
  end if;
  if v_phone !~ '^\\+[1-9][0-9]{7,14}$' then
    raise exception 'Use an international phone number such as +2348012345678';
  end if;
  if v_relationship not in ('family','friend','partner','colleague','other') then
    raise exception 'Choose a valid relationship type';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user::text,0));

  if not exists (
    select 1 from private.timovo_trusted_contacts c
    where c.user_id = v_user and c.phone_e164 = v_phone
  ) then
    select count(*)::integer into v_count
    from private.timovo_trusted_contacts c
    where c.user_id = v_user;
    if v_count >= 5 then
      raise exception 'You can save up to five trusted contacts';
    end if;
  end if;

  insert into private.timovo_trusted_contacts(user_id,contact_name,phone_e164,relationship)
  values(v_user,v_name,v_phone,v_relationship)
  on conflict(user_id,phone_e164) do update
    set contact_name = excluded.contact_name,
        relationship = excluded.relationship,
        updated_at = pg_catalog.now()
  returning id into v_id;

  return pg_catalog.jsonb_build_object('id',v_id,'saved',true);
end;
$function$;

create or replace function public.delete_my_trusted_contact(p_contact_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'Sign in to remove a trusted contact' using errcode = '42501';
  end if;

  delete from private.timovo_trusted_contacts
  where id = p_contact_id and user_id = v_user;

  if not found then
    raise exception 'Trusted contact not found for this account' using errcode = 'P0002';
  end if;

  return pg_catalog.jsonb_build_object('deleted',true);
end;
$function$;

revoke all on function public.get_my_trusted_contacts() from public, anon;
revoke all on function public.save_my_trusted_contact(text,text,text) from public, anon;
revoke all on function public.delete_my_trusted_contact(uuid) from public, anon;
grant execute on function public.get_my_trusted_contacts() to authenticated;
grant execute on function public.save_my_trusted_contact(text,text,text) to authenticated;
grant execute on function public.delete_my_trusted_contact(uuid) to authenticated;
