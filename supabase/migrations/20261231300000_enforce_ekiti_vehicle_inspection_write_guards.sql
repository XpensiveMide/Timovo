-- Extend the existing vehicle-document write and supersession guards to
-- Ekiti Vehicle Inspection Certificates. This complements the CHECK constraint
-- and dispatch-readiness helper; it does not approve any uploaded evidence.

begin;

create or replace function public.guard_vehicle_document_review_fields()
returns trigger
language plpgsql
security definer
set search_path = 'pg_catalog'
as $function$
declare
  v_is_admin boolean;
begin
  if tg_op = 'INSERT' then
    if new.driver_id is distinct from auth.uid()
      or not exists (
        select 1 from public.vehicles v
        where v.id = new.vehicle_id and v.driver_id = new.driver_id
      ) then
      raise exception 'You can only submit documents for your own registered vehicle';
    end if;

    if not exists (
      select 1 from storage.objects o
      where o.bucket_id = 'vehicle-documents' and o.name = new.object_path
    ) then
      raise exception 'The uploaded private vehicle document file could not be verified. Upload it again.';
    end if;

    if new.document_type in ('insurance','roadworthiness','ekiti_vehicle_inspection')
      and (new.valid_until is null
        or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
      raise exception 'Enter a future expiry date for insurance, roadworthiness and Ekiti vehicle inspection documents';
    end if;

    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  ) into v_is_admin;
  if not v_is_admin then
    raise exception 'Only TIMOVO administrators can review vehicle documents';
  end if;

  if new.driver_id is distinct from old.driver_id
    or new.vehicle_id is distinct from old.vehicle_id
    or new.document_type is distinct from old.document_type
    or new.object_path is distinct from old.object_path
    or new.valid_until is distinct from old.valid_until then
    raise exception 'Document ownership, vehicle, type, file and expiry cannot be edited. Upload a replacement.';
  end if;

  if new.review_status is distinct from old.review_status
    and new.review_status not in ('approved','rejected') then
    raise exception 'A valid administrator review decision is required';
  end if;

  if new.review_status = 'approved' and not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'vehicle-documents' and o.name = new.object_path
  ) then
    raise exception 'The private vehicle document file is missing. Request a replacement before approval.';
  end if;

  if new.review_status = 'approved'
    and new.valid_until is not null
    and new.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired vehicle document cannot be approved';
  end if;

  if new.review_status = 'approved'
    and new.document_type in ('insurance','roadworthiness','ekiti_vehicle_inspection')
    and (new.valid_until is null
      or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current expiry date is required before approval';
  end if;

  return new;
end;
$function$;

create or replace function private.timovo_prevent_superseded_vehicle_document_approval()
returns trigger
language plpgsql
security definer
set search_path = 'pg_catalog'
as $function$
begin
  if new.review_status = 'approved'
    and old.review_status is distinct from 'approved'
    and new.document_type in (
      'vehicle_registration','insurance','roadworthiness','ekiti_vehicle_inspection'
    )
    and exists (
      select 1 from public.vehicle_verification_documents newer
      where newer.vehicle_id = new.vehicle_id
        and newer.document_type = new.document_type
        and (newer.submitted_at,newer.id) > (new.submitted_at,new.id)
    ) then
    raise exception 'A newer vehicle safety document exists. Only the latest submission can be approved.';
  end if;
  return new;
end;
$function$;

revoke all on function private.timovo_prevent_superseded_vehicle_document_approval() from public, anon, authenticated;

commit;
