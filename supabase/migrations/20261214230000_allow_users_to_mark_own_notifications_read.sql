-- Allow users to mark only their own notifications as read.
-- The existing UPDATE RLS policy continues to restrict rows to auth.uid().
-- Column-level privilege prevents clients changing notification content or ownership.
GRANT UPDATE (read_at) ON TABLE public.notifications TO authenticated;
