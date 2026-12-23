-- TIMOVO priorities 3-8: secure, disabled-by-default operational foundations.
-- No public activation, automated penalties, dispatch, payments, or emergency dispatch.
-- All operational writes must be performed by trusted server/service-role code after policy approval.

create schema if not exists private;

-- Independent server-side kill switches. Every capability starts OFF.
create table if not exists private.timovo_advanced_feature_gates (
  feature_key text primary key check (feature_key in (
    'trip_anomaly_detection','demand_heatmap','driver_incentives',
    'women_for_women_matching','parcel_multi_stop','intercity_fares'
  )),
  enabled boolean not null default false check (enabled = false),
  updated_at timestamptz not null default now()
);
insert into private.timovo_advanced_feature_gates(feature_key,enabled) values
 ('trip_anomaly_detection',false),('demand_heatmap',false),('driver_incentives',false),
 ('women_for_women_matching',false),('parcel_multi_stop',false),('intercity_fares',false)
on conflict (feature_key) do update set enabled=false,updated_at=now();

-- 3. Trip anomaly evidence: derived signals only; never auto-dispatch or auto-penalise.
create table if not exists private.trip_anomaly_signals (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 driver_id uuid references auth.users(id) on delete set null,
 signal_type text not null check(signal_type in ('unexpected_stop','route_deviation','location_stale','trip_duration_outlier')),
 severity text not null check(severity in ('info','review','urgent')),
 observed_at timestamptz not null default now(),
 evidence jsonb not null default '{}'::jsonb check(jsonb_typeof(evidence)='object'),
 review_status text not null default 'unreviewed' check(review_status in ('unreviewed','acknowledged','dismissed','escalated')),
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 review_note text,
 created_at timestamptz not null default now(),
 check ((review_status='unreviewed' and reviewed_at is null) or (review_status<>'unreviewed' and reviewed_at is not null))
);
create index if not exists trip_anomaly_signals_booking_idx on private.trip_anomaly_signals(booking_id,observed_at desc);
alter table private.trip_anomaly_signals enable row level security;
revoke all on private.trip_anomaly_signals from public,anon,authenticated;

-- 4. Demand heatmap buckets: only coarse, aggregated cells; no passenger/driver IDs or exact coordinates.
create table if not exists private.driver_demand_cells (
 id bigint generated always as identity primary key,
 service_date date not null,
 time_bucket smallint not null check(time_bucket between 0 and 47),
 city text not null check(char_length(btrim(city)) between 2 and 80),
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
 coarse_cell_key text not null check(char_length(coarse_cell_key) between 3 and 32),
 request_count integer not null check(request_count >= 5),
 fulfilled_count integer not null default 0 check(fulfilled_count >= 0 and fulfilled_count <= request_count),
 computed_at timestamptz not null default now(),
 unique(service_date,time_bucket,city,service_mode,coarse_cell_key)
);
create index if not exists driver_demand_cells_lookup_idx on private.driver_demand_cells(city,service_date desc,time_bucket);
alter table private.driver_demand_cells enable row level security;
revoke all on private.driver_demand_cells from public,anon,authenticated;

-- 5. Incentives are funded campaign offers, not guaranteed earnings or cash balances.
create table if not exists private.driver_incentive_campaigns (
 id uuid primary key default gen_random_uuid(),
 name text not null check(char_length(btrim(name)) between 3 and 100),
 city text not null,
 service_mode text not null check(service_mode in ('car_ride','motorcycle_parcel')),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 budget_kobo bigint not null check(budget_kobo > 0),
 funded_kobo bigint not null default 0 check(funded_kobo >= 0 and funded_kobo <= budget_kobo),
 spent_kobo bigint not null default 0 check(spent_kobo >= 0 and spent_kobo <= funded_kobo),
 status text not null default 'draft' check(status in ('draft','funded','active','paused','completed','cancelled')),
 created_at timestamptz not null default now(),
 check(ends_at > starts_at),
 check(status <> 'active' or (funded_kobo > 0 and spent_kobo < funded_kobo))
);
create table if not exists private.driver_incentive_entries (
 id uuid primary key default gen_random_uuid(),
 campaign_id uuid not null references private.driver_incentive_campaigns(id) on delete restrict,
 driver_id uuid not null references auth.users(id) on delete restrict,
 booking_id uuid references public.bookings(id) on delete restrict,
 amount_kobo bigint not null check(amount_kobo > 0),
 status text not null default 'pending' check(status in ('pending','approved','reversed','paid')),
 idempotency_key text not null unique check(char_length(idempotency_key) between 8 and 180),
 created_at timestamptz not null default now()
);
alter table private.driver_incentive_campaigns enable row level security;
alter table private.driver_incentive_entries enable row level security;
revoke all on private.driver_incentive_campaigns,private.driver_incentive_entries from public,anon,authenticated;

-- 6. Women-for-women is explicit opt-in only. No inference from names, photos, or documents.
-- Driver self-attestation is stored separately with restricted access and revocable consent.
create table if not exists private.women_driver_matching_optins (
 driver_id uuid primary key references auth.users(id) on delete cascade,
 self_attested_eligible boolean not null default false check(self_attested_eligible),
 consented_at timestamptz not null,
 revoked_at timestamptz,
 updated_at timestamptz not null default now(),
 check(revoked_at is null or revoked_at >= consented_at)
);
create table if not exists private.passenger_matching_preferences (
 passenger_id uuid primary key references auth.users(id) on delete cascade,
 women_driver_requested boolean not null default false,
 consented_at timestamptz,
 updated_at timestamptz not null default now(),
 check(not women_driver_requested or consented_at is not null)
);
alter table private.women_driver_matching_optins enable row level security;
alter table private.passenger_matching_preferences enable row level security;
revoke all on private.women_driver_matching_optins,private.passenger_matching_preferences from public,anon,authenticated;

-- 7. Parcel multi-stop manifests; existing single-recipient flow remains unchanged.
create table if not exists private.parcel_delivery_stops (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 stop_number smallint not null check(stop_number between 1 and 10),
 recipient_name text not null check(char_length(btrim(recipient_name)) between 2 and 100),
 recipient_phone text not null check(recipient_phone ~ '^\\+[1-9][0-9]{7,14}$'),
 address_text text not null check(char_length(btrim(address_text)) between 5 and 300),
 stop_status text not null default 'pending' check(stop_status in ('pending','picked_up','delivered','failed','skipped')),
 proof_reference uuid,
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(booking_id,stop_number),
 check((stop_status in ('delivered','failed','skipped') and completed_at is not null) or (stop_status in ('pending','picked_up') and completed_at is null))
);
create index if not exists parcel_delivery_stops_booking_idx on private.parcel_delivery_stops(booking_id,stop_number);
alter table private.parcel_delivery_stops enable row level security;
revoke all on private.parcel_delivery_stops from public,anon,authenticated;

-- 8. Intercity quotes: explicit route/fare components and expiry; quotes do not imply service-area approval.
create table if not exists private.intercity_fare_quotes (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,
 origin_city text not null,
 origin_state text not null,
 destination_city text not null,
 destination_state text not null,
 distance_meters integer check(distance_meters is null or distance_meters > 0),
 base_fare_kobo bigint not null check(base_fare_kobo >= 0),
 distance_fare_kobo bigint not null check(distance_fare_kobo >= 0),
 tolls_kobo bigint not null default 0 check(tolls_kobo >= 0),
 other_disclosed_fees_kobo bigint not null default 0 check(other_disclosed_fees_kobo >= 0),
 total_fare_kobo bigint generated always as (base_fare_kobo+distance_fare_kobo+tolls_kobo+other_disclosed_fees_kobo) stored,
 currency text not null default 'NGN' check(currency='NGN'),
 quote_status text not null default 'quoted' check(quote_status in ('quoted','accepted','expired','withdrawn')),
 quoted_at timestamptz not null default now(),
 expires_at timestamptz not null,
 check(expires_at > quoted_at),
 check(lower(origin_city) <> lower(destination_city) or lower(origin_state) <> lower(destination_state))
);
create index if not exists intercity_fare_quotes_customer_idx on private.intercity_fare_quotes(customer_id,quoted_at desc);
alter table private.intercity_fare_quotes enable row level security;
revoke all on private.intercity_fare_quotes from public,anon,authenticated;

-- All private feature records are service-role-only until dedicated audited RPCs and UI are validated.
grant all on private.timovo_advanced_feature_gates to service_role;
grant all on private.trip_anomaly_signals,private.driver_demand_cells,
 private.driver_incentive_campaigns,private.driver_incentive_entries,
 private.women_driver_matching_optins,private.passenger_matching_preferences,
 private.parcel_delivery_stops,private.intercity_fare_quotes to service_role;

comment on table private.trip_anomaly_signals is 'Derived trip risk signals; no automatic emergency dispatch, cancellation, or penalties.';
comment on table private.driver_demand_cells is 'Coarse aggregated demand cells. Minimum request_count is five; never store exact passenger coordinates.';
comment on table private.driver_incentive_campaigns is 'Incentives require prefunding and reconciliation; no unfunded earning promise.';
comment on table private.women_driver_matching_optins is 'Sensitive self-attested eligibility, explicit consent only, private and revocable.';
comment on table private.parcel_delivery_stops is 'Multi-stop parcel manifest; existing one-recipient parcel workflow is unaffected.';
comment on table private.intercity_fare_quotes is 'Transparent itemized fare quote; route and destination service approvals remain separate.';
