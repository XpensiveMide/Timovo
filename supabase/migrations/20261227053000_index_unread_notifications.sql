-- Keep exact unread badges efficient without scanning every notification row for a passenger.
create index if not exists notifications_unread_user_idx
  on public.notifications(user_id)
  where read_at is null;
