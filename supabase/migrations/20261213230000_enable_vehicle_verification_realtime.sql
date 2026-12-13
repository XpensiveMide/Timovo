-- Stream verification status changes to signed-in drivers and MFA-authenticated administrators.
-- Both tables already have RLS; Realtime still applies SELECT authorization to each subscriber.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'vehicles'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.vehicles;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'vehicle_verification_documents'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.vehicle_verification_documents;
  END IF;
END;
$$;
