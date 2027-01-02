
alter table public.trip_safety_reports
  drop constraint trip_safety_reports_booking_id_fkey;
alter table public.trip_safety_reports
  add constraint trip_safety_reports_booking_id_fkey
  foreign key (booking_id) references public.bookings(id) on delete restrict;
