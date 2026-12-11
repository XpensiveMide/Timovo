-- Cover the remaining foreign-key lookup flagged by the Supabase performance advisor.
-- The trip_payment_attempts.payer_id index is already created by migration 002.
-- Branch-only: validate through full-schema replay before any production rollout.
begin;

create index if not exists driver_recruitment_followups_admin_user_id_idx
  on public.driver_recruitment_followups (admin_user_id);

commit;
