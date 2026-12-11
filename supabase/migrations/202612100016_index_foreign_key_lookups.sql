-- Cover foreign-key lookups flagged by the Supabase performance advisor.
-- Branch-only: validate through full-schema replay before any production rollout.
begin;

create index if not exists driver_recruitment_followups_admin_user_id_idx
  on public.driver_recruitment_followups (admin_user_id);

create index if not exists trip_payment_attempts_payer_id_idx
  on public.trip_payment_attempts (payer_id);

commit;
