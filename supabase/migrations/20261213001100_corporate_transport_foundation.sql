-- TIMOVO corporate transport foundation.
-- Company accounts, member roles, cost centres, travel policies and approval queue.
-- This slice does not create/dispatch rides or issue invoices.

begin;

create table if not exists public.corporate_accounts (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (length(btrim(display_name)) between 2 and 140),
  legal_name text check (legal_name is null or length(btrim(legal_name)) between 2 and 180),
  billing_email text check (billing_email is null or length(btrim(billing_email)) <= 254),
  billing_address text check (billing_address is null or length(btrim(billing_address)) <= 500),
  country text not null default 'Nigeria' check (country='Nigeria'),
  status text not null default 'pending_review'
    check (status in ('pending_review','active','suspended','closed')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now()
);

create table if not exists public.corporate_memberships (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references public.corporate_accounts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete restrict,
  role text not null check (role in ('owner','admin','travel_manager','employee','finance')),
  status text not null default 'active' check (status in ('active','suspended','removed')),
  invited_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default pg_catalog.now(),
  unique(account_id,user_id)
);
create index if not exists corporate_memberships_user_status_idx
  on public.corporate_memberships(user_id,status,account_id);

create table if not exists public.corporate_cost_centers (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references public.corporate_accounts(id) on delete cascade,
  code text not null check (length(btrim(code)) between 1 and 40),
  name text not null check (length(btrim(name)) between 2 and 120),
  monthly_budget numeric(14,2) check (monthly_budget is null or monthly_budget>=0),
  is_active boolean not null default true,
  created_at timestamptz not null default pg_catalog.now(),
  unique(account_id,code),
  unique(account_id,id)
);

create table if not exists public.corporate_travel_policies (
  account_id uuid primary key references public.corporate_accounts(id) on delete cascade,
  allowed_services text[] not null default array['city_ride','intercity_ride']::text[],
  max_fare numeric(12,2) check (max_fare is null or max_fare>=0),
  approval_threshold numeric(12,2) check (approval_threshold is null or approval_threshold>=0),
  require_approval boolean not null default true,
  minimum_advance_hours integer not null default 0 check (minimum_advance_hours between 0 and 720),
  allow_intercity boolean not null default true,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default pg_catalog.now(),
  check (allowed_services <@ array['city_ride','intercity_ride','courier']::text[])
);

create table if not exists public.corporate_booking_requests (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references public.corporate_accounts(id) on delete restrict,
  requester_id uuid not null references auth.users(id) on delete restrict,
  cost_center_id uuid,
  service_type text not null check (service_type in ('city_ride','intercity_ride','courier')),
  pickup_label text not null check (length(btrim(pickup_label)) between 2 and 300),
  destination_label text not null check (length(btrim(destination_label)) between 2 and 300),
  requested_for timestamptz not null,
  proposed_fare numeric(12,2) check (proposed_fare is null or proposed_fare>=0),
  business_purpose text check (business_purpose is null or length(business_purpose)<=1000),
  status text not null check (status in ('pending_approval','approved','rejected','cancelled','booking_created')),
  approver_id uuid references auth.users(id) on delete set null,
  decision_note text check (decision_note is null or length(decision_note)<=1000),
  decided_at timestamptz,
  linked_booking_id uuid,
  created_at timestamptz not null default pg_catalog.now(),
  updated_at timestamptz not null default pg_catalog.now(),
  foreign key(account_id,cost_center_id)
    references public.corporate_cost_centers(account_id,id) on delete restrict
);
create index if not exists corporate_booking_requests_account_status_idx
  on public.corporate_booking_requests(account_id,status,created_at desc);
create index if not exists corporate_booking_requests_requester_idx
  on public.corporate_booking_requests(requester_id,created_at desc);

alter table public.corporate_accounts enable row level security;
alter table public.corporate_memberships enable row level security;
alter table public.corporate_cost_centers enable row level security;
alter table public.corporate_travel_policies enable row level security;
alter table public.corporate_booking_requests enable row level security;

revoke all on public.corporate_accounts,public.corporate_memberships,
  public.corporate_cost_centers,public.corporate_travel_policies,
  public.corporate_booking_requests from public,anon,authenticated;

grant select on public.corporate_accounts,public.corporate_memberships,
  public.corporate_cost_centers,public.corporate_travel_policies,
  public.corporate_booking_requests to authenticated;

create or replace function public.corporate_is_member(
  p_account_id uuid,p_roles text[] default null
)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
  select exists(
    select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=auth.uid()
      and m.status='active'
      and (p_roles is null or m.role=any(p_roles))
  );
$function$;
revoke all on function public.corporate_is_member(uuid,text[]) from public,anon;
grant execute on function public.corporate_is_member(uuid,text[]) to authenticated;

create policy "Corporate members read their accounts"
on public.corporate_accounts for select to authenticated
using (public.corporate_is_member(id,null));

create policy "Corporate members read memberships"
on public.corporate_memberships for select to authenticated
using (public.corporate_is_member(account_id,null));

create policy "Corporate members read cost centres"
on public.corporate_cost_centers for select to authenticated
using (public.corporate_is_member(account_id,null));

create policy "Corporate members read travel policies"
on public.corporate_travel_policies for select to authenticated
using (public.corporate_is_member(account_id,null));

create policy "Corporate participants read booking requests"
on public.corporate_booking_requests for select to authenticated
using (
  requester_id=(select auth.uid())
  or public.corporate_is_member(account_id,array['owner','admin','travel_manager','finance']::text[])
);

create or replace function public.corporate_create_account(
  p_display_name text,p_legal_name text default null,p_billing_email text default null
)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user_id uuid:=auth.uid();
  v_account_id uuid;
begin
  if v_user_id is null then raise exception 'Sign in to create a corporate account'; end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_display_name,''))) not between 2 and 140 then
    raise exception 'Enter a valid company display name';
  end if;
  insert into public.corporate_accounts(display_name,legal_name,billing_email,created_by)
    values(pg_catalog.btrim(p_display_name),nullif(pg_catalog.btrim(coalesce(p_legal_name,'')), ''),
      nullif(pg_catalog.btrim(coalesce(p_billing_email,'')),''),v_user_id)
    returning id into v_account_id;
  insert into public.corporate_memberships(account_id,user_id,role,invited_by)
    values(v_account_id,v_user_id,'owner',v_user_id);
  insert into public.corporate_travel_policies(account_id,updated_by)
    values(v_account_id,v_user_id);
  return v_account_id;
end;
$function$;

create or replace function public.corporate_add_member(
  p_account_id uuid,p_user_id uuid,p_role text
)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid:=auth.uid();
  v_membership_id uuid;
begin
  if v_actor is null then raise exception 'Sign in to manage corporate members'; end if;
  if p_role is null or p_role not in ('admin','travel_manager','employee','finance') then
    raise exception 'Invalid corporate member role';
  end if;
  if not exists(select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=v_actor
      and m.status='active' and m.role in ('owner','admin')) then
    raise exception 'Only a company owner or admin can add members';
  end if;
  if exists(select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=p_user_id and m.role='owner') then
    raise exception 'The company owner role cannot be reassigned through member management';
  end if;
  if not exists(select 1 from auth.users u where u.id=p_user_id) then
    raise exception 'The selected user does not have a TIMOVO account';
  end if;
  insert into public.corporate_memberships(account_id,user_id,role,status,invited_by)
    values(p_account_id,p_user_id,p_role,'active',v_actor)
  on conflict(account_id,user_id) do update set role=excluded.role,status='active',invited_by=v_actor
  returning id into v_membership_id;
  return v_membership_id;
end;
$function$;

create or replace function public.corporate_set_travel_policy(
  p_account_id uuid,p_allowed_services text[],p_max_fare numeric,
  p_approval_threshold numeric,p_require_approval boolean,
  p_minimum_advance_hours integer,p_allow_intercity boolean
)
returns void
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid:=auth.uid();
begin
  if v_actor is null then raise exception 'Sign in to update travel policy'; end if;
  if not exists(select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=v_actor
      and m.status='active' and m.role in ('owner','admin','travel_manager')) then
    raise exception 'You are not allowed to change this company travel policy';
  end if;
  if p_allowed_services is null or cardinality(p_allowed_services)=0
    or not (p_allowed_services <@ array['city_ride','intercity_ride','courier']::text[])
    or p_minimum_advance_hours is null or p_minimum_advance_hours not between 0 and 720
    or (p_max_fare is not null and p_max_fare<0)
    or (p_approval_threshold is not null and p_approval_threshold<0) then
    raise exception 'Invalid company travel policy';
  end if;
  insert into public.corporate_travel_policies(account_id,allowed_services,max_fare,
    approval_threshold,require_approval,minimum_advance_hours,allow_intercity,updated_by,updated_at)
  values(p_account_id,p_allowed_services,p_max_fare,p_approval_threshold,
    coalesce(p_require_approval,true),p_minimum_advance_hours,coalesce(p_allow_intercity,true),v_actor,pg_catalog.now())
  on conflict(account_id) do update set allowed_services=excluded.allowed_services,
    max_fare=excluded.max_fare,approval_threshold=excluded.approval_threshold,
    require_approval=excluded.require_approval,minimum_advance_hours=excluded.minimum_advance_hours,
    allow_intercity=excluded.allow_intercity,updated_by=v_actor,updated_at=pg_catalog.now();
end;
$function$;

create or replace function public.corporate_upsert_cost_center(
  p_account_id uuid,p_code text,p_name text,p_monthly_budget numeric default null
)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid:=auth.uid();
  v_id uuid;
begin
  if v_actor is null then raise exception 'Sign in to manage cost centres'; end if;
  if not exists(select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=v_actor
      and m.status='active' and m.role in ('owner','admin','finance')) then
    raise exception 'You are not allowed to manage cost centres';
  end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_code,''))) not between 1 and 40
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_name,''))) not between 2 and 120
    or (p_monthly_budget is not null and p_monthly_budget<0) then
    raise exception 'Invalid cost centre details';
  end if;
  insert into public.corporate_cost_centers(account_id,code,name,monthly_budget)
    values(p_account_id,pg_catalog.btrim(p_code),pg_catalog.btrim(p_name),p_monthly_budget)
  on conflict(account_id,code) do update set name=excluded.name,monthly_budget=excluded.monthly_budget,is_active=true
  returning id into v_id;
  return v_id;
end;
$function$;

create or replace function public.corporate_create_booking_request(
  p_account_id uuid,p_service_type text,p_pickup_label text,
  p_destination_label text,p_requested_for timestamptz,
  p_proposed_fare numeric default null,p_cost_center_id uuid default null,
  p_business_purpose text default null
)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid:=auth.uid();
  v_policy public.corporate_travel_policies%rowtype;
  v_account public.corporate_accounts%rowtype;
  v_status text;
  v_id uuid;
begin
  if v_actor is null then raise exception 'Sign in to request corporate travel'; end if;
  if not exists(select 1 from public.corporate_memberships m
    where m.account_id=p_account_id and m.user_id=v_actor
      and m.status='active' and m.role in ('owner','admin','travel_manager','employee')) then
    raise exception 'You are not an active travel member of this company';
  end if;
  select * into v_account from public.corporate_accounts where id=p_account_id;
  if not found or v_account.status<>'active' then
    raise exception 'This corporate account is awaiting company verification or is suspended';
  end if;
  select * into v_policy from public.corporate_travel_policies where account_id=p_account_id;
  if not found or p_service_type is null or not (p_service_type=any(v_policy.allowed_services)) then
    raise exception 'This service is not allowed by your company travel policy';
  end if;
  if p_service_type='intercity_ride' and not v_policy.allow_intercity then
    raise exception 'Intercity travel is disabled by your company';
  end if;
  if p_requested_for is null or p_requested_for<pg_catalog.now()
    or p_requested_for<pg_catalog.now()+(v_policy.minimum_advance_hours||' hours')::interval then
    raise exception 'Choose a later travel time to meet company notice requirements';
  end if;
  if pg_catalog.length(pg_catalog.btrim(coalesce(p_pickup_label,''))) not between 2 and 300
    or pg_catalog.length(pg_catalog.btrim(coalesce(p_destination_label,''))) not between 2 and 300
    or (p_proposed_fare is not null and p_proposed_fare<0)
    or (v_policy.max_fare is not null and p_proposed_fare is not null and p_proposed_fare>v_policy.max_fare) then
    raise exception 'The route or proposed fare does not meet company policy';
  end if;
  if p_cost_center_id is not null and not exists(select 1 from public.corporate_cost_centers c
    where c.id=p_cost_center_id and c.account_id=p_account_id and c.is_active) then
    raise exception 'Select an active cost centre belonging to this company';
  end if;
  v_status:=case when v_policy.require_approval
    or (v_policy.approval_threshold is not null and p_proposed_fare is not null and p_proposed_fare>=v_policy.approval_threshold)
    then 'pending_approval' else 'approved' end;
  insert into public.corporate_booking_requests(account_id,requester_id,cost_center_id,
    service_type,pickup_label,destination_label,requested_for,proposed_fare,business_purpose,status)
  values(p_account_id,v_actor,p_cost_center_id,p_service_type,pg_catalog.btrim(p_pickup_label),
    pg_catalog.btrim(p_destination_label),p_requested_for,p_proposed_fare,
    nullif(pg_catalog.left(coalesce(p_business_purpose,''),1000),''),v_status)
  returning id into v_id;
  return v_id;
end;
$function$;

create or replace function public.corporate_decide_booking_request(
  p_request_id uuid,p_approve boolean,p_decision_note text default null
)
returns void
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid:=auth.uid();
  v_request public.corporate_booking_requests%rowtype;
begin
  if v_actor is null then raise exception 'Sign in to review corporate travel'; end if;
  if p_approve is null then raise exception 'Choose approve or reject'; end if;
  select * into v_request from public.corporate_booking_requests where id=p_request_id for update;
  if not found or v_request.status<>'pending_approval' then
    raise exception 'This corporate request is no longer awaiting approval';
  end if;
  if v_request.requester_id=v_actor then
    raise exception 'You cannot approve your own corporate travel request';
  end if;
  if not exists(select 1 from public.corporate_memberships m
    where m.account_id=v_request.account_id and m.user_id=v_actor
      and m.status='active' and m.role in ('owner','admin','travel_manager')) then
    raise exception 'You are not an authorized company travel approver';
  end if;
  update public.corporate_booking_requests set
    status=case when p_approve then 'approved' else 'rejected' end,
    approver_id=v_actor,decision_note=nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_decision_note,'')),1000),''),
    decided_at=pg_catalog.now(),updated_at=pg_catalog.now()
  where id=p_request_id;
end;
$function$;

revoke all on function public.corporate_create_account(text,text,text) from public,anon;
revoke all on function public.corporate_add_member(uuid,uuid,text) from public,anon;
revoke all on function public.corporate_set_travel_policy(uuid,text[],numeric,numeric,boolean,integer,boolean) from public,anon;
revoke all on function public.corporate_upsert_cost_center(uuid,text,text,numeric) from public,anon;
revoke all on function public.corporate_create_booking_request(uuid,text,text,text,timestamptz,numeric,uuid,text) from public,anon;
revoke all on function public.corporate_decide_booking_request(uuid,boolean,text) from public,anon;
grant execute on function public.corporate_create_account(text,text,text) to authenticated;
grant execute on function public.corporate_add_member(uuid,uuid,text) to authenticated;
grant execute on function public.corporate_set_travel_policy(uuid,text[],numeric,numeric,boolean,integer,boolean) to authenticated;
grant execute on function public.corporate_upsert_cost_center(uuid,text,text,numeric) to authenticated;
grant execute on function public.corporate_create_booking_request(uuid,text,text,text,timestamptz,numeric,uuid,text) to authenticated;
grant execute on function public.corporate_decide_booking_request(uuid,boolean,text) to authenticated;

commit;
