-- Disposable fixture for vehicle document readiness regression tests.
create table public.vehicle_verification_documents(
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null,
  document_type text not null,
  review_status text not null,
  valid_until date,
  submitted_at timestamptz not null default now()
);
