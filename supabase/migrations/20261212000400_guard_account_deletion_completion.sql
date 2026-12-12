-- A deletion request is not fulfilled merely by changing its workflow status.
-- Keep account_deletion requests pending/under_review/rejected until a separately
-- approved deletion workflow has actually completed. Account deletion itself
-- removes the request through the existing auth.users ON DELETE CASCADE FK.
alter table public.timovo_privacy_requests
  add constraint timovo_account_deletion_not_marked_completed
  check (request_type <> 'account_deletion' or status <> 'completed');

comment on constraint timovo_account_deletion_not_marked_completed
  on public.timovo_privacy_requests is
  'Prevents an account deletion request from being marked completed without the separate account and data deletion workflow.';
