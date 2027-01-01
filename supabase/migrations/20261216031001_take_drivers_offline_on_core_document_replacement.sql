create or replace function private.disable_driver_after_core_document_upload()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $function$
begin
  if new.document_type in ('identity', 'drivers_license') then
    update public.drivers
    set is_available = false
    where id = new.driver_id;

    if not exists (
      select 1
      from public.bookings b
      where b.driver_id = new.driver_id
        and b.status in ('accepted', 'arrived', 'in_progress')
    ) then
      delete from public.driver_presence
      where driver_id = new.driver_id;
    end if;
  end if;

  return new;
end;
$function$;

drop trigger if exists trg_disable_driver_after_core_document_upload
on public.driver_verification_documents;

create trigger trg_disable_driver_after_core_document_upload
after insert on public.driver_verification_documents
for each row
execute function private.disable_driver_after_core_document_upload();

revoke all on function private.disable_driver_after_core_document_upload() from public, anon, authenticated;