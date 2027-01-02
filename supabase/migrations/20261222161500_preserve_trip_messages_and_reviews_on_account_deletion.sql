
alter table public.trip_messages
  drop constraint trip_messages_sender_id_fkey;
alter table public.trip_messages
  add constraint trip_messages_sender_id_fkey
  foreign key (sender_id) references auth.users(id) on delete restrict;

alter table public.trip_reviews
  drop constraint trip_reviews_reviewer_id_fkey;
alter table public.trip_reviews
  add constraint trip_reviews_reviewer_id_fkey
  foreign key (reviewer_id) references auth.users(id) on delete restrict;

alter table public.trip_reviews
  drop constraint trip_reviews_reviewee_id_fkey;
alter table public.trip_reviews
  add constraint trip_reviews_reviewee_id_fkey
  foreign key (reviewee_id) references auth.users(id) on delete restrict;
