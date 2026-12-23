drop policy if exists parcel_evidence_driver_remove_unrecorded_upload on storage.objects;
create policy parcel_evidence_driver_remove_unrecorded_upload on storage.objects for delete to authenticated
using (
 bucket_id='parcel-delivery-evidence'
 and private.timovo_session_is_active()
 and split_part(name,'/',2)=auth.uid()::text
 and exists(select 1 from public.bookings b where b.id::text=split_part(name,'/',1) and b.driver_id=auth.uid() and b.service_type='express')
 and not exists(select 1 from public.parcel_delivery_evidence e where e.object_path=storage.objects.name)
);
