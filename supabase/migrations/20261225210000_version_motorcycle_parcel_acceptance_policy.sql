-- Version the parcel acceptance acknowledgement so every new Express booking
-- records exactly which restricted-items policy the customer accepted.
alter table public.booking_parcel_specs
  add column if not exists restricted_items_policy_version text,
  add column if not exists restricted_items_acknowledged_at timestamptz;

-- Preserve historical acknowledgements without falsely claiming users accepted
-- the new policy text. Legacy records remain explicitly unversioned.
update public.booking_parcel_specs
set restricted_items_policy_version='legacy-unversioned',
    restricted_items_acknowledged_at=created_at
where restricted_items_policy_version is null
   or restricted_items_acknowledged_at is null;

alter table public.booking_parcel_specs
  alter column restricted_items_policy_version
    set default 'TIMOVO-EXPRESS-PARCEL-2026-12-25-v1',
  alter column restricted_items_policy_version set not null,
  alter column restricted_items_acknowledged_at set default now(),
  alter column restricted_items_acknowledged_at set not null;

comment on column public.booking_parcel_specs.restricted_items_policy_version is
  'Exact TIMOVO Express restricted-items policy version accepted at parcel booking; legacy-unversioned identifies historical acknowledgements.';
comment on column public.booking_parcel_specs.restricted_items_acknowledged_at is
  'Timestamp of the customer restricted-items acknowledgement recorded by the trusted parcel-booking RPC.';
