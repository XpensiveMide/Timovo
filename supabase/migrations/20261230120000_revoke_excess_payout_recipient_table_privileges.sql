-- Authenticated clients need only the RLS-governed SELECT grant on payout
-- recipients. In particular, TRUNCATE bypasses row-level security entirely.
-- The SECURITY DEFINER onboarding/update RPCs retain their own controlled path.
revoke insert, update, delete, truncate, references, trigger
on table public.driver_payout_recipients
from authenticated;
