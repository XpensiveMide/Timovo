-- TIMOVO: accept native iPhone HEIC/HEIF photos in private driver and vehicle document buckets.
-- Preserve each bucket's existing MIME allow-list and add the two Apple image formats.
UPDATE storage.buckets AS b
SET allowed_mime_types = ARRAY(
  SELECT DISTINCT mime_type
  FROM unnest(
    COALESCE(b.allowed_mime_types, ARRAY[]::text[])
    || ARRAY['image/heic', 'image/heif']::text[]
  ) AS allowed(mime_type)
  ORDER BY mime_type
)
WHERE b.id IN ('driver-documents', 'vehicle-documents');
