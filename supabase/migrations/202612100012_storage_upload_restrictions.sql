-- Enforce server-side upload constraints for private driver and vehicle evidence.
-- Keep these values aligned with the current application upload forms.
-- This migration is branch-only until the release is reviewed and explicitly approved.

UPDATE storage.buckets
SET
  file_size_limit = 10485760,
  allowed_mime_types = ARRAY['application/pdf', 'image/jpeg', 'image/png']::text[]
WHERE id IN ('driver-documents', 'vehicle-documents');

DO $$
DECLARE
  configured_count integer;
BEGIN
  SELECT count(*) INTO configured_count
  FROM storage.buckets
  WHERE id IN ('driver-documents', 'vehicle-documents')
    AND public = false
    AND file_size_limit = 10485760
    AND allowed_mime_types = ARRAY['application/pdf', 'image/jpeg', 'image/png']::text[];

  IF configured_count <> 2 THEN
    RAISE EXCEPTION 'Expected both private document buckets to exist and have the required upload limits; found %', configured_count;
  END IF;
END;
$$;
