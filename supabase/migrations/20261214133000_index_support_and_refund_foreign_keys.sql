-- Cover frequently joined support and refund foreign keys.
-- These indexes improve parent-row delete/update checks and related lookups.
CREATE INDEX IF NOT EXISTS support_case_messages_sender_id_idx
  ON public.support_case_messages (sender_id);
CREATE INDEX IF NOT EXISTS support_cases_booking_id_idx
  ON public.support_cases (booking_id);
CREATE INDEX IF NOT EXISTS trip_refund_requests_admin_id_idx
  ON public.trip_refund_requests (admin_id);
CREATE INDEX IF NOT EXISTS trip_refund_requests_booking_id_idx
  ON public.trip_refund_requests (booking_id);