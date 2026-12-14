-- Restore the missing table privilege required for authenticated trip participants to send messages.
-- Row-level security remains the authorization boundary: only the passenger or assigned driver
-- may insert, and only while the booking is accepted, arrived, or in progress.
GRANT INSERT ON TABLE public.trip_messages TO authenticated;
