
alter table public.trip_messages
  drop constraint trip_messages_booking_id_fkey;
alter table public.trip_messages
  add constraint trip_messages_booking_id_fkey
  foreign key (booking_id) references public.bookings(id) on delete restrict;

alter table public.trip_reviews
  drop constraint trip_reviews_booking_id_fkey;
alter table public.trip_reviews
  add constraint trip_reviews_booking_id_fkey
  foreign key (booking_id) references public.bookings(id) on delete restrict;

alter table public.trip_updates
  drop constraint trip_updates_booking_id_fkey;
alter table public.trip_updates
  add constraint trip_updates_booking_id_fkey
  foreign key (booking_id) references public.bookings(id) on delete restrict;
