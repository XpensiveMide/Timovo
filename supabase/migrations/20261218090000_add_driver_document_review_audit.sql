-- Preserve an administrator-only history of driver and vehicle document decisions.
-- The audit contains metadata and the administrator's decision note, never file contents or paths.
create table if not exists private.driver_document_review_audit (
  id bigint generated always as identity primary key,
  document_id uuid not null,
  driver_id uuid not null,
  vehicle_id uuid,
  document_scope text not null check (document_scope in ('driver','vehicle')),
  document_type text not null,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  admin_id uuid not null,
  admin_note text,
  created_at timestamptz not null default now()
);

create index if not exists driver_document_review_audit_created_idx
  on private.driver_document_review_audit(created_at desc);
create index if not exists driver_document_review_audit_driver_idx
  on private.driver_document_review_audit(driver_id,created_at desc);
create index if not exists driver_document_review_audit_document_idx
  on private.driver_document_review_audit(document_scope,document_id,created_at desc);

alter table private.driver_document_review_audit enable row level security;
revoke all on table private.driver_document_review_audit from public,anon,authenticated;
revoke all on sequence private.driver_document_review_audit_id_seq from public,anon,authenticated;

create or replace function private.capture_driver_document_review_audit()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_admin uuid;
  v_driver uuid;
  v_vehicle uuid;
  v_scope text;
begin
  if new.review_status is not distinct from old.review_status then
    return new;
  end if;
  if new.review_status not in ('approved','rejected') then
    return new;
  end if;

  v_admin := new.reviewed_by;
  if v_admin is null then
    v_admin := auth.uid();
  end if;

  if tg_table_name = 'driver_verification_documents' then
    v_scope := 'driver';
    v_driver := new.driver_id;
    v_vehicle := null;
  elsif tg_table_name = 'vehicle_verification_documents' then
    v_scope := 'vehicle';
    v_driver := new.driver_id;
    v_vehicle := new.vehicle_id;
  else
    return new;
  end if;

  perform public.assert_admin_mfa();
  if v_admin is null or not exists(select 1 from public.admin_users a where a.user_id=v_admin) then
    raise exception 'A reviewed document must have an authenticated administrator recorded';
  end if;

  insert into private.driver_document_review_audit(
    document_id,driver_id,vehicle_id,document_scope,document_type,
    previous_status,new_status,admin_id,admin_note
  ) values (
    new.id,v_driver,v_vehicle,v_scope,new.document_type,
    coalesce(old.review_status,'unknown'),new.review_status,v_admin,
    left(nullif(btrim(new.review_note),''),1000)
  );
  return new;
end;
$function$;

drop trigger if exists driver_document_review_audit_trigger on public.driver_verification_documents;
create trigger driver_document_review_audit_trigger
after update of review_status on public.driver_verification_documents
for each row execute function private.capture_driver_document_review_audit();

drop trigger if exists vehicle_document_review_audit_trigger on public.vehicle_verification_documents;
create trigger vehicle_document_review_audit_trigger
after update of review_status on public.vehicle_verification_documents
for each row execute function private.capture_driver_document_review_audit();

revoke all on function private.capture_driver_document_review_audit() from public,anon,authenticated;

create or replace function public.admin_list_driver_document_review_audit(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $function$
declare v_admin uuid := auth.uid();
begin
  perform public.assert_admin_mfa();
  if v_admin is null or not exists(
    select 1 from public.admin_users a where a.user_id=v_admin
  ) then
    raise exception 'Administrator access required' using errcode='42501';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'reviewed_at',x.created_at,
      'document_scope',x.document_scope,
      'document_type',x.document_type,
      'previous_status',x.previous_status,
      'new_status',x.new_status,
      'admin_note',x.admin_note,
      'vehicle_id',x.vehicle_id
    ) order by x.created_at desc)
    from (
      select created_at,document_scope,document_type,previous_status,new_status,admin_note,vehicle_id
      from private.driver_document_review_audit
      order by created_at desc
      limit greatest(1,least(coalesce(p_limit,50),100))
    ) x
  ),'[]'::jsonb);
end;
$function$;

revoke all on function public.admin_list_driver_document_review_audit(integer) from public,anon;
grant execute on function public.admin_list_driver_document_review_audit(integer) to authenticated;
