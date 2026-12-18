-- TIMOVO Growth AI: administrator-only, consent-aware partner and audience pipeline.
-- Draft migration: review and replay in an isolated Supabase project before production.
begin;

create table if not exists public.growth_contacts (
 id uuid primary key default gen_random_uuid(),
 audience text not null check (audience in ('prospective_driver','vehicle_owner','fleet_owner','logistics_business','automotive_business','corporate','community_media','passenger_interest','strategic_partner')),
 organisation_name text not null check (char_length(btrim(organisation_name)) between 2 and 160),
 contact_name text check (contact_name is null or char_length(btrim(contact_name)) <= 120),
 email text check (email is null or (char_length(email) <= 254 and email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$')),
 phone text check (phone is null or char_length(phone) between 7 and 30),
 contact_channel text not null check (contact_channel in ('email','phone','whatsapp','business_enquiry')),
 permission_basis text not null check (permission_basis in ('explicit_opt_in','published_business_enquiry')),
 permission_evidence text not null check (char_length(btrim(permission_evidence)) between 5 and 500),
 permission_recorded_at timestamptz not null default now(),
 source text not null check (char_length(btrim(source)) between 2 and 300),
 status text not null default 'new' check (status in ('new','qualified','contacted','meeting_pending','partner_discussion','converted','not_interested','suppressed')),
 notes text check (notes is null or char_length(notes) <= 2000),
 follow_up_on date,
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint growth_contact_reachability check (email is not null or phone is not null),
 constraint growth_contact_channel_matches check (
  (contact_channel='email' and email is not null) or
  (contact_channel in ('phone','whatsapp') and phone is not null) or
  (contact_channel='business_enquiry' and (email is not null or phone is not null))
 ),
 constraint growth_contact_basis_scope check (
  permission_basis <> 'published_business_enquiry' or audience in ('vehicle_owner','fleet_owner','logistics_business','automotive_business','corporate','community_media','strategic_partner')
 )
);

create index if not exists growth_contacts_status_updated_idx on public.growth_contacts(status,updated_at desc);
create index if not exists growth_contacts_audience_created_idx on public.growth_contacts(audience,created_at desc);
create index if not exists growth_contacts_follow_up_idx on public.growth_contacts(follow_up_on) where follow_up_on is not null and status not in ('converted','not_interested','suppressed');

create table if not exists public.growth_contact_audit (
 id bigint generated always as identity primary key,
 contact_id uuid not null references public.growth_contacts(id) on delete restrict,
 actor_id uuid not null references auth.users(id) on delete restrict,
 action text not null check (action in ('created','status_changed','follow_up_changed','note_updated')),
 old_status text,
 new_status text,
 created_at timestamptz not null default now()
);

alter table public.growth_contacts enable row level security;
alter table public.growth_contact_audit enable row level security;
revoke all on public.growth_contacts from anon, authenticated;
revoke all on public.growth_contact_audit from anon, authenticated;

create or replace function public.admin_list_growth_contacts(p_status text default 'all',p_audience text default 'all',p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_user uuid:=auth.uid();
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 if p_status not in ('all','new','qualified','contacted','meeting_pending','partner_discussion','converted','not_interested','suppressed') then raise exception 'Invalid pipeline status.'; end if;
 if p_audience not in ('all','prospective_driver','vehicle_owner','fleet_owner','logistics_business','automotive_business','corporate','community_media','passenger_interest','strategic_partner') then raise exception 'Invalid audience segment.'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
  'id',g.id,'audience',g.audience,'organisation_name',g.organisation_name,'contact_name',g.contact_name,
  'email',g.email,'phone',g.phone,'contact_channel',g.contact_channel,'permission_basis',g.permission_basis,
  'permission_evidence',g.permission_evidence,'permission_recorded_at',g.permission_recorded_at,
  'source',g.source,'status',g.status,'notes',g.notes,'follow_up_on',g.follow_up_on,
  'created_at',g.created_at,'updated_at',g.updated_at
 ) order by (g.follow_up_on is not null and g.follow_up_on<=current_date) desc,g.updated_at desc)
 from (
  select * from public.growth_contacts
  where (p_status='all' or status=p_status) and (p_audience='all' or audience=p_audience)
  order by (follow_up_on is not null and follow_up_on<=current_date) desc,updated_at desc
  limit greatest(1,least(coalesce(p_limit,100),200))
 ) g),'[]'::jsonb);
end; $$;

create or replace function public.admin_create_growth_contact(
 p_audience text,p_organisation_name text,p_contact_name text,p_email text,p_phone text,
 p_contact_channel text,p_permission_basis text,p_permission_evidence text,p_source text,p_notes text default null,p_follow_up_on date default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_id uuid;
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 if p_audience not in ('prospective_driver','vehicle_owner','fleet_owner','logistics_business','automotive_business','corporate','community_media','passenger_interest','strategic_partner') then raise exception 'Choose a valid audience.'; end if;
 if p_organisation_name is null or char_length(btrim(p_organisation_name)) not between 2 and 160 then raise exception 'Enter an organisation or contact label.'; end if;
 if (nullif(btrim(p_email),'') is null and nullif(btrim(p_phone),'') is null) then raise exception 'Add an email address or phone number.'; end if;
 if p_contact_channel not in ('email','phone','whatsapp','business_enquiry') then raise exception 'Choose a valid contact channel.'; end if;
 if p_permission_basis not in ('explicit_opt_in','published_business_enquiry') then raise exception 'A valid permission basis is required.'; end if;
 if p_permission_basis='published_business_enquiry' and p_audience not in ('vehicle_owner','fleet_owner','logistics_business','automotive_business','corporate','community_media','strategic_partner') then raise exception 'Published business enquiry channels are only for relevant business contacts.'; end if;
 if p_permission_evidence is null or char_length(btrim(p_permission_evidence)) not between 5 and 500 then raise exception 'Record where permission or the published business enquiry channel came from.'; end if;
 if p_source is null or char_length(btrim(p_source)) not between 2 and 300 then raise exception 'Record the lead source.'; end if;
 if p_contact_channel='email' and nullif(btrim(p_email),'') is null then raise exception 'Email channel requires an email address.'; end if;
 if p_contact_channel in ('phone','whatsapp') and nullif(btrim(p_phone),'') is null then raise exception 'Selected channel requires a phone number.'; end if;
 insert into public.growth_contacts(audience,organisation_name,contact_name,email,phone,contact_channel,permission_basis,permission_evidence,source,notes,follow_up_on,created_by)
 values(p_audience,btrim(p_organisation_name),nullif(btrim(p_contact_name),''),nullif(btrim(p_email),''),nullif(btrim(p_phone),''),p_contact_channel,p_permission_basis,btrim(p_permission_evidence),btrim(p_source),nullif(btrim(p_notes),''),p_follow_up_on,v_user)
 returning id into v_id;
 insert into public.growth_contact_audit(contact_id,actor_id,action,new_status) values(v_id,v_user,'created','new');
 return jsonb_build_object('id',v_id,'status','new');
end; $$;

create or replace function public.admin_update_growth_contact(p_contact_id uuid,p_status text default null,p_notes text default null,p_follow_up_on date default null,p_update_follow_up boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_contact public.growth_contacts%rowtype; v_status text; v_action text;
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 if p_status is not null and p_status not in ('new','qualified','contacted','meeting_pending','partner_discussion','converted','not_interested','suppressed') then raise exception 'Invalid pipeline status.'; end if;
 if p_notes is not null and char_length(p_notes)>2000 then raise exception 'Notes are limited to 2,000 characters.'; end if;
 select * into v_contact from public.growth_contacts where id=p_contact_id for update;
 if not found then raise exception 'Growth contact not found.'; end if;
 v_status:=coalesce(p_status,v_contact.status);
 update public.growth_contacts set status=v_status,
  notes=case when p_notes is null then notes else nullif(btrim(p_notes),'') end,
  follow_up_on=case when p_update_follow_up then p_follow_up_on else follow_up_on end,
  updated_at=now()
 where id=p_contact_id;
 v_action:=case when p_status is not null and p_status is distinct from v_contact.status then 'status_changed'
  when p_update_follow_up then 'follow_up_changed' else 'note_updated' end;
 insert into public.growth_contact_audit(contact_id,actor_id,action,old_status,new_status)
 values(p_contact_id,v_user,v_action,v_contact.status,v_status);
 return jsonb_build_object('id',p_contact_id,'status',v_status,'updated',true);
end; $$;

revoke all on function public.admin_list_growth_contacts(text,text,integer) from public,anon;
revoke all on function public.admin_create_growth_contact(text,text,text,text,text,text,text,text,text,text,date) from public,anon;
revoke all on function public.admin_update_growth_contact(uuid,text,text,date,boolean) from public,anon;
grant execute on function public.admin_list_growth_contacts(text,text,integer) to authenticated;
grant execute on function public.admin_create_growth_contact(text,text,text,text,text,text,text,text,text,text,date) to authenticated;
grant execute on function public.admin_update_growth_contact(uuid,text,text,date,boolean) to authenticated;

commit;
