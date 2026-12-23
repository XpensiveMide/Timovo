drop policy if exists parcel_evidence_assigned_driver_insert on public.parcel_delivery_evidence;
create policy parcel_evidence_assigned_driver_insert on public.parcel_delivery_evidence for insert to authenticated
with check (
 private.timovo_session_is_active()
 and uploaded_by=auth.uid()
 and object_path like booking_id::text||'/'||auth.uid()::text||'/%'
 and exists(select 1 from public.bookings b where b.id=booking_id and b.driver_id=auth.uid() and b.service_type='express' and b.status in ('accepted','arrived','in_progress'))
 and not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);
