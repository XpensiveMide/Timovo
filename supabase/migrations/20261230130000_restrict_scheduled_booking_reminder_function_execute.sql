-- This SECURITY DEFINER routine is invoked by the pg_cron job, not by clients.
-- Authenticated has USAGE on private, so the default PUBLIC EXECUTE grant
-- otherwise makes the scheduler routine callable through SQL by signed-in users.
revoke execute
on function private.notify_scheduled_booking_participants()
from public, anon, authenticated;
