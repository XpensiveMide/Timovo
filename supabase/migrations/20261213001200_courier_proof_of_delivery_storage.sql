-- Private courier proof-of-delivery storage, participant access and auditable metadata.
begin;

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values (
  'courier-delivery-proofs','courier-delivery-proofs',false,10485760,
  array['image/jpeg','image/png','image/webp','application/pdf']::text[]
)
on conflict (id) do update set
  public=false,
  file_size_limit=10485760,
  allowed_mime_types=excluded.allowed_mime_types;

alter table public.courier_delivery_proofs
  add column if not exists retention_until timestamptz not null default (pg_catalog.now()+interval '90 days'),
  add column if not exists content_type text,
  add column if not exists file_size_bytes bigint,
  add column if not exists original_file_name text;

alter table public.courier_delivery_proofs
  add constraint courier_delivery_proofs_file_size_check
  check (file_size_bytes is null or file_size_bytes between 1 and 10485760);

create unique index if not exists courier_delivery_proofs_object_key_uidx
  on public.courier_delivery_proofs(private_object_key)
  where private_object_key is not null;

drop policy if exists "Courier proof participants read private objects" on storage.objects;
create policy "Courier proof participants read private objects"
on storage.objects for select to authenticated
using (
  bucket_id='courier-delivery-proofs'
  and exists (
    select 1 from public.courier_jobs j
    where j.id::text=(storage.foldername(name))[1]
      and (j.sender_id=(select auth.uid()) or j.assigned_driver_id=(select auth.uid()))
  )
);

drop policy if exists "Assigned courier driver uploads delivery proof" on storage.objects;
drop policy if exists "Assigned courier driver removes unregistered proof" on storage.objects;
create policy "Assigned courier driver uploads delivery proof"
on storage.objects for insert to authenticated
with check (
  bucket_id='courier-delivery-proofs'
  and (storage.foldername(name))[2]=(select auth.uid())::text
  and exists (
    select 1 from public.courier_jobs j
    where j.id::text=(storage.foldername(name))[1]
      and j.assigned_driver_id=(select auth.uid())
      and j.status in ('delivery_arrived','delivery_failed','returning')
  )
 );

create policy "Assigned courier driver removes unregistered proof"
on storage.objects for delete to authenticated
using (
  bucket_id='courier-delivery-proofs'
  and (storage.foldername(name))[2]=(select auth.uid())::text
  and exists (
    select 1 from public.courier_jobs j
    where j.id::text=(storage.foldername(name))[1]
      and j.assigned_driver_id=(select auth.uid())
      and j.status in ('delivery_arrived','delivery_failed','returning')
      and not exists (select 1 from public.courier_delivery_proofs p where p.private_object_key=name)
  )
);

-- Registered evidence cannot be silently replaced or erased by a client.
-- Retention cleanup must be performed by a separately controlled operator job.

create or replace function public.driver_register_courier_delivery_proof(
  p_job_id uuid,
  p_object_key text,
  p_proof_type text,
  p_recipient_name_confirmed text default null,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_object storage.objects%rowtype;
  v_proof_id uuid;
  v_type text:=coalesce(p_proof_type,'');
begin
  if v_user is null then raise exception 'Sign in as the assigned driver'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id for update;
  if not found or v_job.assigned_driver_id is distinct from v_user
    or v_job.status not in ('delivery_arrived','delivery_failed','returning') then
    raise exception 'Only the assigned driver at an active delivery handoff can submit proof';
  end if;
  if v_type not in ('photo','signature','recipient_confirmation','exception_photo') then
    raise exception 'Unsupported proof type';
  end if;
  if p_object_key is null
    or p_object_key !~ ('^'||p_job_id::text||'/'||v_user::text||'/[0-9a-f-]{36}\.(jpg|jpeg|png|webp|pdf)$') then
    raise exception 'Invalid private proof object path';
  end if;
  select * into v_object from storage.objects
    where bucket_id='courier-delivery-proofs' and name=p_object_key;
  if not found then raise exception 'Upload the proof file before registering it'; end if;
  if v_object.owner_id is distinct from v_user::text then
    raise exception 'Proof object is not owned by the assigned driver';
  end if;
  if coalesce(v_object.metadata->>'mimetype','') not in ('image/jpeg','image/png','image/webp','application/pdf')
    or coalesce((v_object.metadata->>'size')::bigint,0) not between 1 and 10485760 then
    raise exception 'Proof file type or size is not permitted';
  end if;
  insert into public.courier_delivery_proofs(
    job_id,submitted_by,proof_type,private_object_key,
    recipient_name_confirmed,note,content_type,file_size_bytes,original_file_name
  ) values (
    p_job_id,v_user,v_type,p_object_key,
    nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_recipient_name_confirmed,'')),120),''),
    nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_note,'')),1000),''),
    v_object.metadata->>'mimetype',
    (v_object.metadata->>'size')::bigint,
    pg_catalog.split_part(p_object_key,'/',3)
  ) returning id into v_proof_id;
  insert into public.courier_job_events(job_id,actor_id,event_type,public_note)
    values(p_job_id,v_user,'proof_submitted','Private delivery evidence submitted.');
  return pg_catalog.jsonb_build_object('proof_id',v_proof_id,'retention_until',pg_catalog.now()+interval '90 days');
exception when unique_violation then
  raise exception 'This proof file has already been registered';
end;
$function$;

create or replace function public.courier_list_delivery_proofs(p_job_id uuid)
returns table(
  proof_id uuid,proof_type text,recipient_name_confirmed text,note text,
  content_type text,file_size_bytes bigint,created_at timestamptz,retention_until timestamptz,
  private_object_key text
)
language plpgsql
security definer
set search_path=''
as $function$
declare v_user uuid:=auth.uid();
begin
  if v_user is null then raise exception 'Sign in to view delivery evidence'; end if;
  if not exists (
    select 1 from public.courier_jobs j
    where j.id=p_job_id and (j.sender_id=v_user or j.assigned_driver_id=v_user)
  ) then raise exception 'Only the sender and assigned driver can view delivery evidence'; end if;
  return query
    select p.id,p.proof_type,p.recipient_name_confirmed,p.note,p.content_type,
      p.file_size_bytes,p.created_at,p.retention_until,p.private_object_key
    from public.courier_delivery_proofs p
    where p.job_id=p_job_id
    order by p.created_at desc;
end;
$function$;

revoke all on function public.driver_register_courier_delivery_proof(uuid,text,text,text,text) from public,anon;
revoke all on function public.courier_list_delivery_proofs(uuid) from public,anon;
grant execute on function public.driver_register_courier_delivery_proof(uuid,text,text,text,text) to authenticated;
grant execute on function public.courier_list_delivery_proofs(uuid) to authenticated;

comment on column public.courier_delivery_proofs.retention_until is
  'Evidence retention target (90 days). This is metadata only; an operator-controlled scheduled purge is required before automatic deletion can be claimed.';

commit;
