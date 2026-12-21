-- Disposable synthetic fixture for the production support-case migration.
create extension if not exists pgcrypto;
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
create schema if not exists auth;
create table auth.sessions(id uuid primary key,user_id uuid not null);
create table auth.users(id uuid primary key);
insert into auth.users(id) values
 ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
 ('11111111-1111-4111-8111-111111111111'),
 ('22222222-2222-4222-8222-222222222222'),
 ('33333333-3333-4333-8333-333333333333'),
 ('44444444-4444-4444-8444-444444444444'),
 ('55555555-5555-4555-8555-555555555555');
insert into auth.sessions(id,user_id) values
 ('f0000000-0000-4000-8000-000000000001','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
 ('f0000000-0000-4000-8000-000000000002','11111111-1111-4111-8111-111111111111'),
 ('f0000000-0000-4000-8000-000000000003','22222222-2222-4222-8222-222222222222'),
 ('f0000000-0000-4000-8000-000000000004','33333333-3333-4333-8333-333333333333'),
 ('f0000000-0000-4000-8000-000000000005','44444444-4444-4444-8444-444444444444'),
 ('f0000000-0000-4000-8000-000000000006','55555555-5555-4555-8555-555555555555');
create schema if not exists storage;
create table if not exists storage.objects (
 id uuid primary key default gen_random_uuid(),
 bucket_id text,
 name text
);
alter table storage.objects enable row level security;
create schema if not exists private;
create or replace function auth.uid() returns uuid language sql stable as $$
 select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
create or replace function auth.jwt() returns jsonb language sql stable as $$
 select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
create or replace function private.timovo_session_is_active() returns boolean language sql stable as $$
 select exists(select 1 from auth.sessions s where s.id=nullif(auth.jwt()->>'session_id','')::uuid and s.user_id=auth.uid())
$$;
grant usage on schema auth,private to authenticated;
grant execute on function auth.uid(),auth.jwt(),private.timovo_session_is_active() to authenticated;
create table public.admin_users(user_id uuid primary key);
create table public.bookings(
 id uuid primary key, customer_id uuid, driver_id uuid, status text not null
);
create table public.notifications(
 id uuid primary key default gen_random_uuid(), user_id uuid not null,
 notification_type text not null, title text not null, body text not null,
 booking_id uuid
);
create or replace function public.assert_admin_mfa()
returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null
   or coalesce(auth.jwt()->>'aal','') <> 'aal2'
   or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
   or not private.timovo_session_is_active() then
   raise exception 'Administrator MFA verification required.' using errcode='42501';
 end if;
end $$;
revoke all on function public.assert_admin_mfa() from public,anon;
grant execute on function public.assert_admin_mfa() to authenticated;
-- Secure TIMOVO support case centre.
create table if not exists public.support_cases (
 id uuid primary key default gen_random_uuid(),
 case_number bigint generated always as identity unique,
 user_id uuid not null references auth.users(id) on delete cascade,
 booking_id uuid references public.bookings(id) on delete set null,
 category text not null check (category in ('trip','payment','account','driver','safety','other')),
 subject text not null check (char_length(btrim(subject)) between 5 and 120),
 status text not null default 'open' check (status in ('open','in_progress','waiting_for_user','resolved','closed')),
 priority text not null default 'normal' check (priority in ('normal','urgent')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 resolved_at timestamptz
);
create table if not exists public.support_case_messages (
 id uuid primary key default gen_random_uuid(),
 case_id uuid not null references public.support_cases(id) on delete cascade,
 sender_id uuid not null references auth.users(id) on delete restrict,
 sender_is_admin boolean not null default false,
 body text not null check (char_length(btrim(body)) between 1 and 3000),
 created_at timestamptz not null default now()
);
create index if not exists support_cases_user_updated_idx on public.support_cases(user_id,updated_at desc);
create index if not exists support_cases_status_updated_idx on public.support_cases(status,updated_at desc);
create index if not exists support_case_messages_case_created_idx on public.support_case_messages(case_id,created_at);
alter table public.support_cases enable row level security;
alter table public.support_case_messages enable row level security;
revoke all on public.support_cases from anon,authenticated;
revoke all on public.support_case_messages from anon,authenticated;
grant select on public.support_cases to authenticated;
grant select on public.support_case_messages to authenticated;
drop policy if exists support_cases_participant_select on public.support_cases;
create policy support_cases_participant_select on public.support_cases for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists support_case_messages_participant_select on public.support_case_messages;
create policy support_case_messages_participant_select on public.support_case_messages for select to authenticated using(exists(select 1 from public.support_cases c where c.id=case_id and c.user_id=(select auth.uid())));
create or replace function public.customer_open_support_case(p_booking_id uuid,p_category text,p_subject text,p_message text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_case uuid; v_number bigint; v_booking public.bookings%rowtype;
begin
 if v_user is null then raise exception 'Sign in to contact TIMOVO support.'; end if;
 if exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator accounts cannot open customer support cases.' using errcode='42501'; end if;
 if p_category not in ('trip','payment','account','driver','safety','other') then raise exception 'Choose a valid support category.'; end if;
 if p_subject is null or char_length(btrim(p_subject)) not between 5 and 120 then raise exception 'Subject must be 5–120 characters.'; end if;
 if p_message is null or char_length(btrim(p_message)) not between 10 and 3000 then raise exception 'Message must be 10–3,000 characters.'; end if;
 if p_booking_id is not null then
  select * into v_booking from public.bookings where id=p_booking_id;
  if not found or (v_booking.customer_id<>v_user and v_booking.driver_id<>v_user) then raise exception 'You can only attach a booking that belongs to your account.' using errcode='42501'; end if;
 end if;
 insert into public.support_cases(user_id,booking_id,category,subject,priority) values(v_user,p_booking_id,p_category,btrim(p_subject),case when p_category='safety' then 'urgent' else 'normal' end) returning id,case_number into v_case,v_number;
 insert into public.support_case_messages(case_id,sender_id,body) values(v_case,v_user,btrim(p_message));
 insert into public.notifications(user_id,notification_type,title,body,booking_id) select a.user_id,'new_support_case','New support case','A new support case #'||v_number::text||' requires attention.',p_booking_id from public.admin_users a;
 return jsonb_build_object('case_id',v_case,'case_number',v_number,'status','open');
end; $$;
create or replace function public.customer_send_support_message(p_case_id uuid,p_message text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_case public.support_cases%rowtype; v_message uuid;
begin
 if v_user is null then raise exception 'Sign in to reply.'; end if;
 if p_message is null or char_length(btrim(p_message)) not between 1 and 3000 then raise exception 'Message must be 1–3,000 characters.'; end if;
 select * into v_case from public.support_cases where id=p_case_id and user_id=v_user for update;
 if not found then raise exception 'Support case not found.'; end if;
 if v_case.status in ('resolved','closed') then raise exception 'This case is closed. Open a new case if you still need help.'; end if;
 insert into public.support_case_messages(case_id,sender_id,body) values(p_case_id,v_user,btrim(p_message)) returning id into v_message;
 update public.support_cases set status='open',updated_at=now() where id=p_case_id;
 insert into public.notifications(user_id,notification_type,title,body,booking_id) select a.user_id,'support_case_reply','Customer replied to support case','A customer has replied to support case #'||v_case.case_number::text||'.',v_case.booking_id from public.admin_users a;
 return jsonb_build_object('message_id',v_message,'status','sent');
end; $$;
create or replace function public.customer_list_support_cases()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_user uuid:=auth.uid();
begin
 if v_user is null then raise exception 'Sign in to view support cases.'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'case_number',c.case_number,'booking_id',c.booking_id,'category',c.category,'subject',c.subject,'status',c.status,'priority',c.priority,'created_at',c.created_at,'updated_at',c.updated_at,'messages',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'body',m.body,'sender_is_admin',m.sender_is_admin,'created_at',m.created_at) order by m.created_at) from public.support_case_messages m where m.case_id=c.id),'[]'::jsonb)) order by c.updated_at desc) from public.support_cases c where c.user_id=v_user),'[]'::jsonb);
end; $$;
create or replace function public.admin_list_support_cases(p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_user uuid:=auth.uid();
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'case_number',c.case_number,'user_id',c.user_id,'booking_id',c.booking_id,'category',c.category,'subject',c.subject,'status',c.status,'priority',c.priority,'created_at',c.created_at,'updated_at',c.updated_at,'messages',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_id',m.sender_id,'sender_is_admin',m.sender_is_admin,'body',m.body,'created_at',m.created_at) order by m.created_at) from public.support_case_messages m where m.case_id=c.id),'[]'::jsonb)) order by case when c.priority='urgent' then 0 else 1 end,c.updated_at asc) from public.support_cases c where c.status not in ('resolved','closed') limit greatest(1,least(coalesce(p_limit,100),200))),'[]'::jsonb);
end; $$;
create or replace function public.admin_reply_support_case(p_case_id uuid,p_message text,p_status text default 'in_progress')
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_case public.support_cases%rowtype; v_message uuid;
begin
 perform public.assert_admin_mfa();
 if v_user is null or not exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator access required.' using errcode='42501'; end if;
 if p_message is null or char_length(btrim(p_message)) not between 1 and 3000 then raise exception 'Reply must be 1–3,000 characters.'; end if;
 if p_status not in ('in_progress','waiting_for_user','resolved','closed') then raise exception 'Choose a valid case status.'; end if;
 select * into v_case from public.support_cases where id=p_case_id for update;
 if not found then raise exception 'Support case not found.'; end if;
 insert into public.support_case_messages(case_id,sender_id,sender_is_admin,body) values(p_case_id,v_user,true,btrim(p_message)) returning id into v_message;
 update public.support_cases set status=p_status,updated_at=now(),resolved_at=case when p_status in ('resolved','closed') then now() else null end where id=p_case_id;
 insert into public.notifications(user_id,notification_type,title,body,booking_id) values(v_case.user_id,'support_case_update','TIMOVO support replied','There is an update on your support case #'||v_case.case_number::text||'.',v_case.booking_id);
 return jsonb_build_object('case_id',p_case_id,'message_id',v_message,'status',p_status);
end; $$;
revoke all on function public.customer_open_support_case(uuid,text,text,text) from public,anon;
revoke all on function public.customer_send_support_message(uuid,text) from public,anon;
revoke all on function public.customer_list_support_cases() from public,anon;
revoke all on function public.admin_list_support_cases(integer) from public,anon;
revoke all on function public.admin_reply_support_case(uuid,text,text) from public,anon;
grant execute on function public.customer_open_support_case(uuid,text,text,text) to authenticated;
grant execute on function public.customer_send_support_message(uuid,text) to authenticated;
grant execute on function public.customer_list_support_cases() to authenticated;
grant execute on function public.admin_list_support_cases(integer) to authenticated;
grant execute on function public.admin_reply_support_case(uuid,text,text) to authenticated;
-- Align the support RPC allow-list with the existing partnership support category.
BEGIN;
CREATE OR REPLACE FUNCTION public.customer_open_support_case(p_booking_id uuid,p_category text,p_subject text,p_message text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  v_user uuid := auth.uid();
  v_case uuid;
  v_number bigint;
  v_booking public.bookings%rowtype;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Sign in to contact TIMOVO support.'; END IF;
  IF EXISTS (SELECT 1 FROM public.admin_users a WHERE a.user_id=v_user) THEN
    RAISE EXCEPTION 'Administrator accounts cannot open customer support cases.' USING errcode='42501';
  END IF;
  IF p_category IS NULL OR p_category NOT IN ('trip','payment','account','driver','partnership','safety','other') THEN
    RAISE EXCEPTION 'Choose a valid support category.';
  END IF;
  IF p_subject IS NULL OR char_length(btrim(p_subject)) NOT BETWEEN 5 AND 120 THEN
    RAISE EXCEPTION 'Subject must be 5–120 characters.';
  END IF;
  IF p_message IS NULL OR char_length(btrim(p_message)) NOT BETWEEN 10 AND 3000 THEN
    RAISE EXCEPTION 'Message must be 10–3,000 characters.';
  END IF;
  IF p_booking_id IS NOT NULL THEN
    SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id;
    IF NOT FOUND OR (v_booking.customer_id IS DISTINCT FROM v_user AND v_booking.driver_id IS DISTINCT FROM v_user) THEN
      RAISE EXCEPTION 'You can only attach a booking that belongs to your account.' USING errcode='42501';
    END IF;
  END IF;
  INSERT INTO public.support_cases(user_id,booking_id,category,subject,priority)
  VALUES(v_user,p_booking_id,p_category,btrim(p_subject),CASE WHEN p_category='safety' THEN 'urgent' ELSE 'normal' END)
  RETURNING id,case_number INTO v_case,v_number;
  INSERT INTO public.support_case_messages(case_id,sender_id,body) VALUES(v_case,v_user,btrim(p_message));
  INSERT INTO public.notifications(user_id,notification_type,title,body,booking_id)
  SELECT a.user_id,'new_support_case','New support case','A new support case #'||v_number::text||' requires attention.',p_booking_id
  FROM public.admin_users a;
  RETURN jsonb_build_object('case_id',v_case,'case_number',v_number,'status','open');
END;
$$;
COMMIT;
