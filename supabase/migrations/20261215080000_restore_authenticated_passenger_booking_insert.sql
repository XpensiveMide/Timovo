-- Allow signed-in passenger accounts to create their own pending bookings.
-- RLS remains enabled and the existing INSERT policy restricts creation to:
-- the authenticated passenger's own customer_id, pending status, no assigned
-- driver, and excludes driver/admin accounts.
GRANT INSERT ON TABLE public.bookings TO authenticated;
