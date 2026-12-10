create table if not exists public.driver_verification_documents (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references public.drivers(id) on delete cascade,
  document_type text not null check (document_type in ('identity','drivers_license','vehicle_registration','insurance')),
  object_path text not null unique,
  review_status text not null default 'pending' check (review_status in ('pending','approved','rejected')),
  review_note text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null,
  constraint driver_doc_path_owner check (split_part(object_path,'/',1)=driver_id::text)
);
alter table public.driver_verification_documents enable row level security;
drop policy if exists "Drivers view own verification documents" on public.driver_verification_documents;
create policy "Drivers view own verification documents" on public.driver_verification_documents for select to authenticated using (driver_id=(select auth.uid()));
drop policy if exists "Drivers submit own verification documents" on public.driver_verification_documents;
create policy "Drivers submit own verification documents" on public.driver_verification_documents for insert to authenticated with check (driver_id=(select auth.uid()) and review_status='pending' and reviewed_at is null and reviewed_by is null and review_note is null);
drop policy if exists "Admins view all driver verification documents" on public.driver_verification_documents;
create policy "Admins view all driver verification documents" on public.driver_verification_documents for select to authenticated using (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())));
drop policy if exists "Admins review driver verification documents" on public.driver_verification_documents;
create policy "Admins review driver verification documents" on public.driver_verification_documents for update to authenticated using (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))) with check (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())) and reviewed_by=(select auth.uid()) and reviewed_at is not null and review_status in ('approved','rejected'));
grant select,insert,update on public.driver_verification_documents to authenticated;
revoke all on public.driver_verification_documents from anon;

create or replace function public.admin_set_driver_verification(p_driver_id uuid,p_status text)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_admin_id uuid:=auth.uid(); v_result jsonb; v_missing text[];
begin
 if v_admin_id is null then raise exception 'You must be signed in.'; end if;
 if p_status not in ('approved','rejected') then raise exception 'Status must be approved or rejected.'; end if;
 if not exists(select 1 from public.admin_users au where au.user_id=v_admin_id) then raise exception 'Administrator access required.'; end if;
 if p_status='approved' then
  select array_agg(required.doc_type) into v_missing
  from (values ('identity'),('drivers_license'),('vehicle_registration'),('insurance')) as required(doc_type)
  where not exists(select 1 from public.driver_verification_documents d where d.driver_id=p_driver_id and d.document_type=required.doc_type and d.review_status='approved');
  if coalesce(array_length(v_missing,1),0)>0 then raise exception 'Cannot approve driver. These documents still need approval: %',array_to_string(v_missing,', '); end if;
  if not exists(select 1 from public.vehicles v where v.driver_id=p_driver_id) then raise exception 'Cannot approve driver until at least one vehicle is registered.'; end if;
 end if;
 update public.drivers d set verification_status=p_status,is_available=false where d.id=p_driver_id
 returning jsonb_build_object('driver_id',d.id,'verification_status',d.verification_status,'is_available',d.is_available) into v_result;
 if v_result is null then raise exception 'Driver application not found.'; end if;
 return v_result;
end;
$function$;
revoke all on function public.admin_set_driver_verification(uuid,text) from public,anon;
grant execute on function public.admin_set_driver_verification(uuid,text) to authenticated;

