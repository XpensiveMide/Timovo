-- Authenticated clients need only the RLS-governed SELECT grant on payout
-- recipients. In particular, TRUNCATE bypasses row-level security entirely.
-- The SECURITY DEFINER onboarding/update RPCs retain their own controlled path.
revoke insert, update, delete, truncate, references, trigger
on table public.driver_payout_recipients
from authenticated;

-- MAINTAIN was introduced in PostgreSQL 17. Keep older isolated fixtures usable.
do $$ begin
  if current_setting('server_version_num')::integer >= 170000 then
    execute 'revoke maintain on table public.driver_payout_recipients from authenticated';
  end if;
end $$;
