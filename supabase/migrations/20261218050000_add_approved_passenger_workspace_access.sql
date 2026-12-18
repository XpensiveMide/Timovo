-- TIMOVO: secure additional passenger-workspace access for an existing driver account.
-- This is a staged feature-branch migration. It is NOT applied to production.
begin;

create table if not exists public.workspace_role_requests (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete restrict,
 requested_workspace text not null check (requested_workspace='passenger'),
 reason text check (reason is null or char_length(reason)<=1000),
 status text not null default 'pending' check (status in ('pending','approved','rejected','withdrawn')),
 admin_note text check (admin_note is null or char_length(admin_note)<=1000),
 reviewed_by uuid references auth.users(id) on delete restrict,
 reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint workspace_role_review_consistency check (
  (status in ('approved','rejected') and reviewed_by is not null and reviewed_at is not null)
  or (status in ('pending','withdrawn') and reviewed_by is null and reviewed_at is null)
 )
);

create unique index if not exists workspace_role_one_pending_per_user
 on public.workspace_role_requests(user_id,requested_workspace)
 where status='pending';
create index if not exists workspace_role_requests_queue_idx
 on public.workspace_role_requests(status,created_at asc);

create table if not exists public.workspace_role_grants (
 user_id uuid not null references auth.users(id) on delete restrict,
 workspace text not null check (workspace='passenger'),
 granted_by uuid not null references auth.users(id) on delete restrict,
 source_request_id uuid not null unique references public.workspace_role_requests(id) on delete restrict,
 granted_at timestamptz not null default now(),
 primary key(user_id,workspace)
);

create table if not exists public.workspace_role_request_audit (
 id bigint generated always as identity primary key,
 request_id uuid not null references public.workspace_role_requests(id) on delete restrict,
 actor_id uuid not null references auth.users(id) on delete restrict,
 action text not null check (action in ('requested','approved','rejected','withdrawn')),
 old_status text,
 new_status text not null,
 note text,
 created_at timestamptz not null default now()
);

-- Defense in depth: profile role, identity and timestamps are system-managed.
-- The existing triggers/RLS remain in place; clients may update only editable profile fields.
revoke update (id,role,created_at,updated_at) on public.profiles from authenticated;

alter table public.workspace_role_requests enable row level security;
alter table public.workspace_role_grants enable row level security;
alter table public.workspace_role_request_audit enable row level security;
revoke all on public.workspace_role_requests from anon,authenticated;
revoke all on public.workspace_role_grants from anon,authenticated;
revoke all on public.workspace_role_request_audit from anon,authenticated;

create or replace function public.timovo_has_passenger_workspace()
returns boolean
language sql
stable
security definer
set search_path=''
as $$
 select auth.uid() is not null
  and not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='customer')
  and (
   not exists(select 1 from public.drivers d where d.id=auth.uid())
   or exists(select 1 from public.workspace_role_grants g
     where g.user_id=auth.uid() and g.workspace='passenger')
  );
$$;
revoke all on function public.timovo_has_passenger_workspace() from public,anon;
grant execute on function public.timovo_has_passenger_workspace() to authenticated;

create or replace function public.timovo_get_my_workspace_access()
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_admin boolean; v_driver boolean; v_passenger_grant boolean; v_pending boolean; v_latest_request jsonb;
begin
 if v_user is null then raise exception 'Sign in required.' using errcode='42501'; end if;
 select exists(select 1 from public.admin_users a where a.user_id=v_user) into v_admin;
 select exists(select 1 from public.drivers d where d.id=v_user) into v_driver;
 select exists(select 1 from public.workspace_role_grants g where g.user_id=v_user and g.workspace='passenger') into v_passenger_grant;
 select exists(select 1 from public.workspace_role_requests r where r.user_id=v_user and r.requested_workspace='passenger' and r.status='pending') into v_pending;
 select jsonb_build_object('status',r.status,'admin_note',r.admin_note,'created_at',r.created_at,'updated_at',r.updated_at)
 into v_latest_request from public.workspace_role_requests r where r.user_id=v_user and r.requested_workspace='passenger' order by r.created_at desc limit 1;
 return jsonb_build_object(
  'is_admin',v_admin,
  'driver_allowed',not v_admin and v_driver,
  'passenger_allowed',not v_admin and exists(select 1 from public.profiles p where p.id=v_user and p.role='customer') and (not v_driver or v_passenger_grant),
  'passenger_granted',v_passenger_grant,
  'passenger_request_pending',v_pending,
  'latest_passenger_request',v_latest_request
 );
end;
$$;
revoke all on function public.timovo_get_my_workspace_access() from public,anon;
grant execute on function public.timovo_get_my_workspace_access() to authenticated;

create or replace function public.timovo_request_passenger_workspace(p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_id uuid;
begin
 if v_user is null then raise exception 'Sign in to request another workspace.' using errcode='42501'; end if;
 if exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator accounts cannot request passenger workspace access.' using errcode='42501'; end if;
 if not exists(select 1 from public.drivers d where d.id=v_user) then raise exception 'This request is available to registered driver accounts.'; end if;
 if not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer') then raise exception 'Your account profile is not eligible for passenger workspace access.'; end if;
 if exists(select 1 from public.workspace_role_grants g where g.user_id=v_user and g.workspace='passenger') then
  return jsonb_build_object('status','approved','message','Passenger workspace access is already approved.');
 end if;
 if p_reason is not null and char_length(btrim(p_reason))>1000 then raise exception 'Please keep your reason under 1,000 characters.'; end if;
 insert into public.workspace_role_requests(user_id,requested_workspace,reason)
 values(v_user,'passenger',nullif(btrim(p_reason),''))
 on conflict (user_id,requested_workspace) where status='pending'
 do update set reason=excluded.reason,updated_at=now()
 returning id into v_id;
 insert into public.workspace_role_request_audit(request_id,actor_id,action,new_status,note)
 values(v_id,v_user,'requested','pending',nullif(btrim(p_reason),'' ));
 insert into public.notifications(user_id,notification_type,title,body)
 select a.user_id,'workspace_access_request','Workspace access request','A driver has requested additional passenger workspace access. Review it in the Control Tower.'
 from public.admin_users a;
 return jsonb_build_object('request_id',v_id,'status','pending');
end;
$$;
revoke all on function public.timovo_request_passenger_workspace(text) from public,anon;
grant execute on function public.timovo_request_passenger_workspace(text) to authenticated;

create or replace function public.admin_list_workspace_role_requests(p_status text default 'pending',p_limit integer default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid();
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 if p_status not in ('pending','approved','rejected','withdrawn','all') then raise exception 'Invalid request status.'; end if;
 return coalesce((
  select jsonb_agg(jsonb_build_object(
   'id',q.id,'user_id',q.user_id,'requested_workspace',q.requested_workspace,
   'reason',q.reason,'status',q.status,'admin_note',q.admin_note,
   'created_at',q.created_at,'updated_at',q.updated_at,
   'full_name',q.full_name,'driver_verification_status',q.driver_verification_status,
   'operating_state',q.operating_state,'operating_city',q.operating_city
  ) order by case when q.status='pending' then 0 else 1 end,q.created_at asc)
  from (
   select r.id,r.user_id,r.requested_workspace,r.reason,r.status,r.admin_note,r.created_at,r.updated_at,
    p.full_name,d.verification_status as driver_verification_status,d.operating_state,d.operating_city
   from public.workspace_role_requests r
   join public.profiles p on p.id=r.user_id
   join public.drivers d on d.id=r.user_id
   where p_status='all' or r.status=p_status
   order by case when r.status='pending' then 0 else 1 end,r.created_at asc
   limit greatest(1,least(coalesce(p_limit,100),200))
  ) q
 ),'[]'::jsonb);
end;
$$;
revoke all on function public.admin_list_workspace_role_requests(text,integer) from public,anon;
grant execute on function public.admin_list_workspace_role_requests(text,integer) to authenticated;

create or replace function public.admin_decide_workspace_role_request(p_request_id uuid,p_approve boolean,p_admin_note text)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_request public.workspace_role_requests%rowtype;
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 if p_request_id is null or p_approve is null then raise exception 'Choose a request and an explicit decision.'; end if;
 if p_admin_note is null or char_length(btrim(p_admin_note)) not between 5 and 1000 then
  raise exception 'Add an administrator decision note between 5 and 1,000 characters.';
 end if;
 select * into v_request from public.workspace_role_requests where id=p_request_id for update;
 if not found or v_request.status<>'pending' then raise exception 'This request is no longer pending. Refresh the queue.'; end if;
 if not exists(select 1 from public.drivers d where d.id=v_request.user_id)
   or not exists(select 1 from public.profiles p where p.id=v_request.user_id and p.role='customer')
   or exists(select 1 from public.admin_users a where a.user_id=v_request.user_id) then
  raise exception 'The requester no longer meets the driver-account eligibility checks.';
 end if;
 if p_approve then
  insert into public.workspace_role_grants(user_id,workspace,granted_by,source_request_id)
  values(v_request.user_id,'passenger',v_user,v_request.id)
  on conflict(user_id,workspace) do nothing;
  update public.workspace_role_requests set status='approved',admin_note=btrim(p_admin_note),reviewed_by=v_user,reviewed_at=now(),updated_at=now() where id=p_request_id;
  insert into public.workspace_role_request_audit(request_id,actor_id,action,old_status,new_status,note)
  values(p_request_id,v_user,'approved','pending','approved',btrim(p_admin_note));
  insert into public.notifications(user_id,notification_type,title,body)
  values(v_request.user_id,'workspace_access_approved','Passenger workspace approved','TIMOVO has approved passenger workspace access for your account. Sign in again or refresh TIMOVO to switch workspaces.');
  return jsonb_build_object('request_id',p_request_id,'status','approved','workspace','passenger');
 else
  update public.workspace_role_requests set status='rejected',admin_note=btrim(p_admin_note),reviewed_by=v_user,reviewed_at=now(),updated_at=now() where id=p_request_id;
  insert into public.workspace_role_request_audit(request_id,actor_id,action,old_status,new_status,note)
  values(p_request_id,v_user,'rejected','pending','rejected',btrim(p_admin_note));
  insert into public.notifications(user_id,notification_type,title,body)
  values(v_request.user_id,'workspace_access_rejected','Workspace request update','TIMOVO reviewed your passenger workspace request. Sign in to view the administrator note.');
  return jsonb_build_object('request_id',p_request_id,'status','rejected');
 end if;
end;
$$;
revoke all on function public.admin_decide_workspace_role_request(uuid,boolean,text) from public,anon;
grant execute on function public.admin_decide_workspace_role_request(uuid,boolean,text) to authenticated;

-- MFA-protected, read-only history for administrator review of workspace access decisions.
create index if not exists workspace_role_request_audit_created_idx
 on public.workspace_role_request_audit(created_at desc,id desc);

create or replace function public.admin_list_workspace_role_audit(p_limit integer default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $$
declare v_user uuid:=auth.uid();
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 return coalesce((
  select jsonb_agg(jsonb_build_object(
   'audit_id',q.audit_id,'request_id',q.request_id,'action',q.action,
   'old_status',q.old_status,'new_status',q.new_status,'note',q.note,
   'created_at',q.created_at,'target_name',q.target_name,'actor_name',q.actor_name
  ) order by q.created_at desc,q.audit_id desc)
  from (
   select a.id as audit_id,a.request_id,a.action,a.old_status,a.new_status,a.note,a.created_at,
    coalesce(nullif(btrim(target.full_name),''),'TIMOVO account') as target_name,
    coalesce(nullif(btrim(actor.full_name),''),'TIMOVO administrator') as actor_name
   from public.workspace_role_request_audit a
   join public.workspace_role_requests r on r.id=a.request_id
   left join public.profiles target on target.id=r.user_id
   left join public.profiles actor on actor.id=a.actor_id
   order by a.created_at desc,a.id desc
   limit greatest(1,least(coalesce(p_limit,100),200))
  ) q
 ),'[]'::jsonb);
end;
$$;
revoke all on function public.admin_list_workspace_role_audit(integer) from public,anon;
grant execute on function public.admin_list_workspace_role_audit(integer) to authenticated;

-- Allow an approved additional passenger workspace without changing or deleting the driver's record.
drop policy if exists "Passenger accounts create their own pending bookings" on public.bookings;
create policy "Passenger workspaces create their own pending bookings"
on public.bookings for insert to authenticated
with check (
 customer_id=(select auth.uid())
 and status='pending'
 and driver_id is null
 and public.timovo_has_passenger_workspace()
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
);

-- Existing passenger RPCs keep their full booking ownership and business rules.
-- Only their old driver-record exclusion is replaced by the approved-workspace check.
do $$
declare
 v record;
 v_definition text;
 v_updated text;
 v_count integer:=0;
begin
 for v in
  select p.oid,p.proname from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.prokind='f'
   and p.proname in (
    'customer_accept_driver_offer','customer_cancel_assigned_booking',
    'customer_cancel_pending_booking','customer_decline_driver_offer',
    'customer_get_assigned_driver_details','customer_get_driver_offer_summary',
    'customer_request_trip_refund'
   )
 loop
  v_definition:=pg_get_functiondef(v.oid);

  -- Replace a legacy driver-record exclusion when that version has one.
  v_updated:=regexp_replace(v_definition,
   'exists[[:space:]]*\([[:space:]]*select[[:space:]]+1[[:space:]]+from[[:space:]]+public\.drivers[[:space:]]+d[[:space:]]+where[[:space:]]+d\.id[[:space:]]*=[[:space:]]*(\(select[[:space:]]+auth\.uid\(\)\)|v_customer_id|v_user)[[:space:]]*\)',
   'not public.timovo_has_passenger_workspace()','gi');

  -- Some migration-chain versions (including the strict fare-policy
  -- acceptance RPC) have no legacy clause. Add the same check at entry.
  if v_updated=v_definition then
   v_updated:=regexp_replace(v_definition,
    '(\mBEGIN\M)',
    '\1' || chr(10) || '  if not public.timovo_has_passenger_workspace() then
   raise exception ''An approved passenger workspace is required.'' using errcode=''42501'';
  end if;',
    'i');
  end if;

  if v_updated=v_definition
     or (position('not public.timovo_has_passenger_workspace()' in lower(v_updated))=0
         and position('if not public.timovo_has_passenger_workspace()' in lower(v_updated))=0) then
   raise exception 'Could not add an approved passenger-workspace guard to %; migration stopped safely.',v.proname;
  end if;

  execute v_updated;
  v_count:=v_count+1;
 end loop;
 if v_count<>7 then raise exception 'Expected to secure 7 passenger RPCs; updated %.',v_count; end if;
end;
$$;


-- Passenger payment and refund records also require the approved passenger workspace.
drop policy if exists "authenticated_select_combined" on public.trip_payment_attempts;
create policy "authenticated_select_combined"
on public.trip_payment_attempts for select to authenticated
using (
 (payer_id=(select auth.uid()) and public.timovo_has_passenger_workspace())
 or (
  exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
  and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
 )
);

drop policy if exists "trip_refund_requests_select_own_or_admin" on public.trip_refund_requests;
create policy "trip_refund_requests_select_own_or_admin"
on public.trip_refund_requests for select to authenticated
using (
 (passenger_id=(select auth.uid()) and public.timovo_has_passenger_workspace())
 or (
  exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
  and coalesce((select auth.jwt())->>'aal','aal1')='aal2'
 )
);

-- Passenger-owned booking and offer rows remain hidden from driver-only workspace sessions.
do $$
declare v record; v_definition text; v_updated text; v_count integer:=0;
begin
 for v in
  select p.oid,p.proname from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private' and p.prokind='f'
   and p.proname in ('timovo_can_view_booking','timovo_can_view_driver_offer')
 loop
  v_definition:=pg_get_functiondef(v.oid);
  v_updated:=replace(v_definition,'b.customer_id = auth.uid()','(b.customer_id = auth.uid() and public.timovo_has_passenger_workspace())');
  if v_updated=v_definition then
   raise exception 'Expected passenger-owned row guard not found in private.%',v.proname;
  end if;
  execute v_updated;
  v_count:=v_count+1;
 end loop;
 if v_count<>2 then raise exception 'Expected to update 2 private booking/offer visibility helpers; updated %.',v_count; end if;
end;
$$;

-- Close the remaining passenger action paths that rely on ownership alone.
do $$
declare v record; v_definition text; v_updated text; v_count integer:=0;
begin
 for v in
  select p.oid,p.proname from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.prokind='f'
   and p.proname in ('customer_counter_driver_offer','customer_decline_driver_counteroffer','customer_get_pickup_code')
 loop
  v_definition:=pg_get_functiondef(v.oid);
  v_updated:=regexp_replace(v_definition,'begin','begin
  if not public.timovo_has_passenger_workspace() then
   raise exception ''An approved passenger workspace is required.'' using errcode=''42501'';
  end if;','i');
  if v_updated=v_definition then raise exception 'Could not add passenger workspace guard to %.',v.proname; end if;
  execute v_updated;
  v_count:=v_count+1;
 end loop;
 if v_count<>3 then raise exception 'Expected to update 3 additional passenger RPCs; updated %.',v_count; end if;
end;
$$;

commit;
