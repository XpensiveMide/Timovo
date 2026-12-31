-- Permit the Ekiti Vehicle Inspection Certificate as a first-class private
-- vehicle verification document. Existing rows remain within the prior set.
-- Development branch only until full migration-history reconciliation is complete.

begin;

alter table public.vehicle_verification_documents
  drop constraint if exists vehicle_verification_documents_document_type_check;

alter table public.vehicle_verification_documents
  add constraint vehicle_verification_documents_document_type_check
  check (document_type in (
    'vehicle_registration',
    'insurance',
    'roadworthiness',
    'ekiti_vehicle_inspection'
  ));

commit;
