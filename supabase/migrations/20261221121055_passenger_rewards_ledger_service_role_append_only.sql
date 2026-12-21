-- Keep the passenger rewards ledger append-only even for the API service role.
-- Trusted award/reversal services may append rows, but cannot rewrite or erase history.
revoke update, delete, truncate, references, trigger
  on table public.passenger_rewards_ledger
  from service_role;
grant select, insert on table public.passenger_rewards_ledger to service_role;

comment on table public.passenger_rewards_ledger is
  'Append-only passenger rewards audit ledger. Browser roles are read-only; service_role may append but cannot update, delete, or truncate rows.';
