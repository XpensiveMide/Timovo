drop policy if exists "Admins can view driver documents" on storage.objects;
create policy "Admins can view driver documents" on storage.objects for select to authenticated using (
 bucket_id='driver-documents'
 and exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
 and (select private.timovo_session_is_active())
);
drop policy if exists "Drivers view own documents" on storage.objects;
create policy "Drivers view own documents" on storage.objects for select to authenticated using (
 bucket_id='driver-documents'
 and (storage.foldername(name))[1]=(select auth.uid())::text
 and (select private.timovo_session_is_active())
);
drop policy if exists "Registered non-admin drivers upload own documents" on storage.objects;
create policy "Registered non-admin drivers upload own documents" on storage.objects for insert to authenticated with check (
 bucket_id='driver-documents'
 and (storage.foldername(name))[1]=(select auth.uid())::text
 and exists(select 1 from public.drivers d where d.id=(select auth.uid()))
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and (select private.timovo_session_is_active())
);
drop policy if exists "Drivers delete own unrecorded driver document uploads" on storage.objects;
create policy "Drivers delete own unrecorded driver document uploads" on storage.objects for delete to authenticated using (
 bucket_id='driver-documents'
 and split_part(name,'/',1)=(select auth.uid())::text
 and exists(select 1 from public.drivers d where d.id=(select auth.uid()))
 and not exists(select 1 from public.driver_verification_documents doc where doc.object_path=objects.name and doc.driver_id=(select auth.uid()))
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and (select private.timovo_session_is_active())
);
drop policy if exists "Drivers view own vehicle documents storage" on storage.objects;
create policy "Drivers view own vehicle documents storage" on storage.objects for select to authenticated using (
 bucket_id='vehicle-documents'
 and (
  split_part(name,'/',1)=(select auth.uid())::text
  or (
   exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
   and coalesce((select auth.jwt()->>'aal'),'aal1')='aal2'
  )
 )
 and (select private.timovo_session_is_active())
);
drop policy if exists "Registered non-admin drivers upload own vehicle documents" on storage.objects;
create policy "Registered non-admin drivers upload own vehicle documents" on storage.objects for insert to authenticated with check (
 bucket_id='vehicle-documents'
 and private.timovo_storage_can_upload_own_vehicle_document(name)
 and (select private.timovo_session_is_active())
);
drop policy if exists "Drivers delete own pending vehicle documents" on storage.objects;
create policy "Drivers delete own pending vehicle documents" on storage.objects for delete to authenticated using (
 bucket_id='vehicle-documents'
 and split_part(name,'/',1)=(select auth.uid())::text
 and exists(select 1 from public.vehicle_verification_documents d where d.object_path=objects.name and d.driver_id=(select auth.uid()) and d.review_status='pending')
 and (select private.timovo_session_is_active())
);
drop policy if exists "Drivers delete own unrecorded vehicle document uploads" on storage.objects;
create policy "Drivers delete own unrecorded vehicle document uploads" on storage.objects for delete to authenticated using (
 bucket_id='vehicle-documents'
 and split_part(name,'/',1)=(select auth.uid())::text
 and exists(select 1 from public.vehicles v where v.id::text=split_part(objects.name,'/',2) and v.driver_id=(select auth.uid()))
 and not exists(select 1 from public.vehicle_verification_documents doc where doc.object_path=objects.name and doc.driver_id=(select auth.uid()))
 and not exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
 and (select private.timovo_session_is_active())
);