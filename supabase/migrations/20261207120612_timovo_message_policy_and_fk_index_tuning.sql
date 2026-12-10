drop policy if exists trip_messages_active_participants_send on public.trip_messages;
create policy trip_messages_active_participants_send
on public.trip_messages for insert to authenticated
with check (
 sender_id=(select auth.uid())
 and exists (
  select 1 from public.bookings b
  where b.id=trip_messages.booking_id
   and (b.customer_id=(select auth.uid()) or b.driver_id=(select auth.uid()))
   and b.driver_id is not null
   and b.status in ('accepted','arrived','in_progress')
 )
);

drop policy if exists trip_messages_participants_read on public.trip_messages;
create policy trip_messages_participants_read
on public.trip_messages for select to authenticated
using (
 exists (
  select 1 from public.bookings b
  where b.id=trip_messages.booking_id
   and (b.customer_id=(select auth.uid()) or b.driver_id=(select auth.uid()))
 )
);

create index if not exists bookings_cancelled_by_idx on public.bookings(cancelled_by);
create index if not exists driver_verification_documents_driver_id_idx on public.driver_verification_documents(driver_id);
create index if not exists driver_verification_documents_reviewed_by_idx on public.driver_verification_documents(reviewed_by);
create index if not exists notifications_booking_id_idx on public.notifications(booking_id);
create index if not exists trip_messages_sender_id_idx on public.trip_messages(sender_id);
create index if not exists trip_reviews_reviewer_id_idx on public.trip_reviews(reviewer_id);
create index if not exists trip_safety_reports_reported_user_id_idx on public.trip_safety_reports(reported_user_id);
create index if not exists trip_safety_reports_reporter_id_idx on public.trip_safety_reports(reporter_id);
create index if not exists trip_safety_reports_reviewed_by_idx on public.trip_safety_reports(reviewed_by);

