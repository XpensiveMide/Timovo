/*
 TIMOVO FLEET FOUNDATION SCHEMA — REVIEW ONLY
 Date: 2026-12-09
 Target project: xgtqeoeuxlvqwyqyolki
 Repository branch: feature/timovo-live-trip-map

 DO NOT RUN AGAINST PRODUCTION.
 This is a design draft for review and isolated restore testing only.
 It is intentionally outside supabase/migrations/.
 It creates additive fleet tables only; it does not alter or backfill legacy
 vehicles, bookings, drivers, profiles, Auth, Storage, RPCs or triggers.

 Preconditions before any test execution:
 1. Complete database + Auth + Storage backup and successful restore.
 2. Use a disposable restored project, not production.
 3. Confirm migration owner, current default ACLs and Data API exposure settings.
 4. Review all foreign keys and retention/legal requirements.
 5. Implement and test RLS policies and server-side RPCs before enabling UI access.

 Design choices:
 - A fleet account is the owner/provider boundary.
 - A canonical vehicle asset is stored once, independent of driver access.
 - Drivers receive explicit per-vehicle access records.
 - Service eligibility and review decisions are separate from driver verification.
 - Legacy vehicles are mapped explicitly; no automatic owner or approval inference.
 - No booking assignment is added in this foundation draft.
*/

CREATE TABLE public.fleet_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_type text NOT NULL
    CHECK (account_type IN ('individual', 'business')),
  legal_name text NOT NULL,
  display_name text NOT NULL,
  registration_country text NOT NULL DEFAULT 'NG',
  status text NOT NULL DEFAULT 'pending_review'
    CHECK (status IN ('pending_review', 'active', 'suspended', 'closed')),
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fleet_account_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  fleet_account_id uuid NOT NULL
    REFERENCES public.fleet_accounts(id) ON DELETE RESTRICT,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  member_role text NOT NULL
    CHECK (member_role IN ('owner', 'fleet_manager')),
  membership_status text NOT NULL DEFAULT 'active'
    CHECK (membership_status IN ('active', 'revoked')),
  granted_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  UNIQUE (fleet_account_id, user_id),
  CHECK (
    (membership_status = 'active' AND revoked_at IS NULL)
    OR (membership_status = 'revoked' AND revoked_at IS NOT NULL)
  )
);

CREATE TABLE public.fleet_vehicle_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  fleet_account_id uuid NOT NULL
    REFERENCES public.fleet_accounts(id) ON DELETE RESTRICT,
  registration_country text NOT NULL,
  normalized_plate text NOT NULL,
  vehicle_type text NOT NULL
    CHECK (vehicle_type IN ('car', 'motorcycle', 'van', 'truck')),
  make text,
  model text,
  exterior_colour text,
  model_year integer CHECK (model_year IS NULL OR model_year BETWEEN 1950 AND 2100),
  passenger_capacity integer CHECK (passenger_capacity IS NULL OR passenger_capacity > 0),
  asset_status text NOT NULL DEFAULT 'draft'
    CHECK (asset_status IN (
      'draft', 'pending_review', 'approved', 'rejected',
      'suspended', 'expired', 'retired'
    )),
  identity_revision integer NOT NULL DEFAULT 1 CHECK (identity_revision > 0),
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (registration_country, normalized_plate)
);

CREATE TABLE public.fleet_vehicle_service_eligibility (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_asset_id uuid NOT NULL
    REFERENCES public.fleet_vehicle_assets(id) ON DELETE RESTRICT,
  service_type text NOT NULL
    CHECK (service_type IN ('ride', 'express', 'logistics', 'executive', 'business')),
  eligibility_status text NOT NULL DEFAULT 'pending_review'
    CHECK (eligibility_status IN (
      'pending_review', 'approved', 'rejected', 'suspended', 'expired'
    )),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reviewed_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (vehicle_asset_id, service_type),
  CHECK (
    (eligibility_status = 'pending_review' AND reviewed_at IS NULL AND reviewed_by IS NULL)
    OR
    (eligibility_status <> 'pending_review' AND reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL)
  )
);

CREATE TABLE public.fleet_driver_vehicle_access (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_asset_id uuid NOT NULL
    REFERENCES public.fleet_vehicle_assets(id) ON DELETE RESTRICT,
  driver_id uuid NOT NULL REFERENCES public.drivers(id) ON DELETE RESTRICT,
  access_status text NOT NULL DEFAULT 'pending'
    CHECK (access_status IN ('pending', 'active', 'revoked', 'expired')),
  valid_from timestamptz,
  valid_until timestamptz,
  granted_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (vehicle_asset_id, driver_id),
  CHECK (valid_until IS NULL OR valid_from IS NULL OR valid_until > valid_from)
);

CREATE TABLE public.fleet_legacy_vehicle_map (
  legacy_vehicle_id uuid PRIMARY KEY
    REFERENCES public.vehicles(id) ON DELETE RESTRICT,
  vehicle_asset_id uuid NOT NULL
    REFERENCES public.fleet_vehicle_assets(id) ON DELETE RESTRICT,
  mapped_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  mapped_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (legacy_vehicle_id, vehicle_asset_id)
);

CREATE TABLE public.fleet_vehicle_review_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_asset_id uuid NOT NULL
    REFERENCES public.fleet_vehicle_assets(id) ON DELETE RESTRICT,
  identity_revision integer NOT NULL CHECK (identity_revision > 0),
  previous_status text,
  new_status text NOT NULL
    CHECK (new_status IN (
      'pending_review', 'approved', 'rejected', 'suspended', 'expired', 'retired'
    )),
  actor_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  decision_reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fleet_vehicle_access_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_access_id uuid NOT NULL
    REFERENCES public.fleet_driver_vehicle_access(id) ON DELETE RESTRICT,
  previous_status text,
  new_status text NOT NULL
    CHECK (new_status IN ('pending', 'active', 'revoked', 'expired')),
  actor_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  decision_reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX fleet_account_members_user_status_idx
  ON public.fleet_account_members (user_id, membership_status);

CREATE INDEX fleet_vehicle_assets_account_status_idx
  ON public.fleet_vehicle_assets (fleet_account_id, asset_status);

CREATE INDEX fleet_vehicle_service_lookup_idx
  ON public.fleet_vehicle_service_eligibility
    (vehicle_asset_id, service_type, eligibility_status);

CREATE INDEX fleet_driver_vehicle_access_driver_status_idx
  ON public.fleet_driver_vehicle_access (driver_id, access_status);

CREATE INDEX fleet_driver_vehicle_access_asset_status_idx
  ON public.fleet_driver_vehicle_access (vehicle_asset_id, access_status);

CREATE INDEX fleet_vehicle_review_events_asset_time_idx
  ON public.fleet_vehicle_review_events (vehicle_asset_id, created_at DESC);

CREATE INDEX fleet_vehicle_access_events_access_time_idx
  ON public.fleet_vehicle_access_events (vehicle_access_id, created_at DESC);

-- All new public tables are RLS-protected immediately.
ALTER TABLE public.fleet_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_account_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_vehicle_assets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_vehicle_service_eligibility ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_driver_vehicle_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_legacy_vehicle_map ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_vehicle_review_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fleet_vehicle_access_events ENABLE ROW LEVEL SECURITY;

-- Fail closed until dedicated, tested RLS policies and RPCs are added.
-- This also neutralizes current broad postgres-created table defaults for
-- anon/authenticated on these specific new objects, if the migration runs
-- under postgres. Recheck actual grants after creation in the disposable DB.
REVOKE ALL ON TABLE
  public.fleet_accounts,
  public.fleet_account_members,
  public.fleet_vehicle_assets,
  public.fleet_vehicle_service_eligibility,
  public.fleet_driver_vehicle_access,
  public.fleet_legacy_vehicle_map,
  public.fleet_vehicle_review_events,
  public.fleet_vehicle_access_events
FROM anon, authenticated;

-- No policies, public grants, authenticated grants, SECURITY DEFINER functions,
-- triggers, Storage buckets, data backfills or booking changes are included.
-- The service_role's actual privileges must be inspected after test creation.
-- No automatic mapping or approval of existing vehicles is permitted.
