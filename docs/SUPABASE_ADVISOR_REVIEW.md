# Supabase advisor review — 11 December 2026

Project: TIMOVO (`xgtqeoeuxlvqwyqyolki`)  
Review method: read-only Supabase project issues/advisor scan. No production setting or schema was changed by this review.

## Findings

### Security

1. **Leaked-password protection disabled (warning).** Enable Supabase Auth leaked-password protection in the Auth password-security settings before public launch. This is a hosted Auth setting, not a SQL migration; it has deliberately not been changed here.
2. **18 authenticated-callable SECURITY DEFINER functions (warning).** This linter rule flags the callable surface, not proof that every function is exploitable. These RPCs exist for intentional server-side operations and must not be mass-revoked or converted to SECURITY INVOKER without checking each caller and authorization path. The new vehicle/admin review paths use explicit administrator checks; the AAL2-sensitive admin RPCs check `public.is_admin_aal2()` inside the SECURITY DEFINER function itself. Continue function-by-function review and keep execute grants narrow.
3. **Multiple permissive policies (4 tables, warning).** Current findings include `admin_users`, `driver_verification_documents`, `trip_reviews`, and `trip_safety_reports`. PostgreSQL combines permissive policies with OR semantics. Consolidation is a performance/readability option only after proving that owner, reviewer and admin access remains identical.

### Performance

1. **Two uncovered foreign-key indexes (info).** Migration `202612100002_prevent_duplicate_open_payments.sql` already adds `trip_payment_attempts.payer_id`. Added feature-branch migration `202612100016_index_foreign_key_lookups.sql` for the remaining `driver_recruitment_followups.admin_user_id` index. Both must pass the full-schema replay before any deployment is considered.
2. **18 unused indexes (info).** Do not remove them before representative production traffic exists. The project is new and the advisor's usage counters are not enough evidence that indexes are unnecessary.

## Release actions still required

- Enable leaked-password protection in hosted Auth settings and verify it.
- Review all SECURITY DEFINER RPCs, especially any that return personal/contact data or mutate bookings, vehicles, documents, payments, or admin records.
- Confirm the 016 index migration in the disposable full-schema replay.
- Re-check advisor findings after a future staging migration and after representative traffic.

This review is not production approval. No production migration, project setting change, Edge Function deployment, merge, or website deployment was performed.
