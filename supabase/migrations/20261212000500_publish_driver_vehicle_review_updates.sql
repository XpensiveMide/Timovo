-- Keep driver verification screens in sync with administrator review decisions.
-- This migration is branch-only until the owner explicitly approves deployment.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'vehicle_verification_documents'
    ) THEN
      ALTER PUBLICATION supabase_realtime
        ADD TABLE public.vehicle_verification_documents;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'vehicles'
    ) THEN
      ALTER PUBLICATION supabase_realtime
        ADD TABLE public.vehicles;
    END IF;
  END IF;
END
$$;
