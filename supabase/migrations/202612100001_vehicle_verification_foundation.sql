-- TIMOVO vehicle verification foundation
-- Apply only after reviewing this migration and testing it on a non-production Supabase branch.
-- Existing vehicles are intentionally marked pending and their drivers taken offline until review.
-- No existing vehicle or booking rows are deleted.

begin;

alter table public.vehicles
  add column if not exists color text,
  add column if not exists verification_status text not null default 'pending',
  add column if not exists review_note text,
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists verified_at timestamptz;

alter table public.vehicles
  drop constraint if exists vehicles_verification_status_check;
alter table public.vehicles
  add constraint vehicles_verification_status_check
  check (verification_status in ('pending','approved','rejected'));

-- Re-review all existing vehicles; never silently grandfather an unreviewed vehicle.
update public.vehicles
set verification_status = 'pending',
    review_note = null,
    reviewed_at = null,
    reviewed_by = null,
    verified_at = null;

-- Existing drivers must not remain online while their vehicle is awaiting review.
update public.drivers d
set is_available = false
where d.verification_status = 'approved'
  and exists (
    select 1 from public.vehicles v
    where v.driver_id = d.id
      and v.verification_status <> 'approved'
  );

create table if not exists public.vehicle_verification_documents (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  driver_id uuid not null references public.drivers(id) on delete cascade,
  document_type text not null
    check (document_type in ('vehicle_registration','insurance','roadworthiness')),
  object_path text not null unique,
  review_status text not null default 'pending'
    check (review_status in ('pending','approved','rejected')),
  review_note text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null,
  constraint vehicle_document_path_owner check (
    split_part(object_path, '/', 1) = driver_id::text
    and split_part(object_path, '/', 2) = vehicle_id::text
  )
);

create index if not exists vehicle_verification_documents_vehicle_idx
  on public.vehicle_verification_documents(vehicle_id, document_type, review_status);
create index if not exists vehicles_driver_status_idx
  on public.vehicles(driver_id, verification_status);

alter table public.vehicle_verification_documents enable row level security;

drop policy if exists "Drivers view own vehicle documents" on public.vehicle_verification_documents;
create policy "Drivers view own vehicle documents"
on public.vehicle_verification_documents for select to authenticated
using (driver_id = (select auth.uid()));

drop policy if exists "Admins view all vehicle documents" on public.vehicle_verification_documents;
create policy "Admins view all vehicle documents"
on public.vehicle_verification_documents for select to authenticated
using (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())));

drop policy if exists "Drivers submit own vehicle documents" on public.vehicle_verification_documents;
create policy "Drivers submit own vehicle documents"
on public.vehicle_verification_documents for insert to authenticated
with check (
  driver_id = (select auth.uid())
  and review_status = 'pending'
  and reviewed_at is null
  and reviewed_by is null
  and review_note is null
  and exists (
    select 1 from public.vehicles v
    where v.id = vehicle_id and v.driver_id = (select auth.uid())
  )
);

drop policy if exists "Admins review vehicle documents" on public.vehicle_verification_documents;
create policy "Admins review vehicle documents"
on public.vehicle_verification_documents for update to authenticated
using (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())))
with check (
  exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  and reviewed_by = (select auth.uid())
  and reviewed_at is not null
  and review_status in ('approved','rejected')
);

-- Table privileges are still constrained by the row-level security policies above.
grant select, insert, update on public.vehicle_verification_documents to authenticated;

-- Private storage bucket. Paths must be: <driver_uuid>/<vehicle_uuid>/<filename>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('vehicle-documents','vehicle-documents',false,10485760,
  array['application/pdf','image/jpeg','image/png'])
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Drivers upload own vehicle documents" on storage.objects;
create policy "Drivers upload own vehicle documents"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'vehicle-documents'
  and split_part(name, '/', 1) = (select auth.uid())::text
  and exists (
    select 1 from public.vehicles v
    where v.id::text = split_part(name, '/', 2)
      and v.driver_id = (select auth.uid())
  )
);

drop policy if exists "Drivers view own vehicle documents storage" on storage.objects;
create policy "Drivers view own vehicle documents storage"
on storage.objects for select to authenticated
using (
  bucket_id = 'vehicle-documents'
  and (
    split_part(name, '/', 1) = (select auth.uid())::text
    or exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
  )
);

drop policy if exists "Drivers delete own pending vehicle documents" on storage.objects;
create policy "Drivers delete own pending vehicle documents"
on storage.objects for delete to authenticated
using (
  bucket_id = 'vehicle-documents'
  and split_part(name, '/', 1) = (select auth.uid())::text
  and exists (
    select 1 from public.vehicle_verification_documents d
    where d.object_path = name and d.driver_id = (select auth.uid())
      and d.review_status = 'pending'
  )
);

-- Drivers may edit vehicle details, but cannot approve themselves or change review metadata.
create or replace function public.guard_vehicle_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_is_admin boolean;
  v_identity_changed boolean;
begin
  if tg_op = 'INSERT' then
    new.verification_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    new.verified_at := null;
    return new;
  end if;

  if new.driver_id is distinct from old.driver_id then
    raise exception 'A vehicle cannot be transferred to another driver through this form';
  end if;

  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  ) into v_is_admin;

  if not v_is_admin and (
    new.verification_status is distinct from old.verification_status
    or new.review_note is distinct from old.review_note
    or new.reviewed_at is distinct from old.reviewed_at
    or new.reviewed_by is distinct from old.reviewed_by
    or new.verified_at is distinct from old.verified_at
  ) then
    raise exception 'Only TIMOVO administrators can change vehicle verification';
  end if;

  v_identity_changed :=
    new.vehicle_type is distinct from old.vehicle_type
    or new.make is distinct from old.make
    or new.model is distinct from old.model
    or new.color is distinct from old.color
    or new.plate_number is distinct from old.plate_number;

  if v_identity_changed then
    if exists (
      select 1 from public.bookings b
      where b.vehicle_id = old.id
        and b.status in ('accepted','arrived','in_progress')
    ) then
      raise exception 'Vehicle details cannot be changed during an active trip';
    end if;

    new.verification_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    new.verified_at := null;

    perform pg_catalog.set_config('timovo.driver_availability','on',true);
    update public.drivers
    set is_available = false
    where id = old.driver_id
      and verification_status = 'approved'
      and is_available is true;
  end if;

  return new;
end;
$function$;

drop trigger if exists guard_vehicle_review_fields_trigger on public.vehicles;
create trigger guard_vehicle_review_fields_trigger
before insert or update on public.vehicles
for each row execute function public.guard_vehicle_review_fields();


-- Protect document review fields from driver-side updates.
create or replace function public.guard_vehicle_document_review_fields()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_is_admin boolean;
begin
  if tg_op = 'INSERT' then
    if new.driver_id is distinct from auth.uid()
      or not exists (
        select 1 from public.vehicles v
        where v.id = new.vehicle_id and v.driver_id = new.driver_id
      ) then
      raise exception 'You can only submit documents for your own registered vehicle';
    end if;
    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  select exists (
    select 1 from public.admin_users a where a.user_id = auth.uid()
  ) into v_is_admin;

  if not v_is_admin and (
    new.review_status is distinct from old.review_status
    or new.review_note is distinct from old.review_note
    or new.reviewed_at is distinct from old.reviewed_at
    or new.reviewed_by is distinct from old.reviewed_by
    or new.vehicle_id is distinct from old.vehicle_id
    or new.driver_id is distinct from old.driver_id
    or new.object_path is distinct from old.object_path
    or new.document_type is distinct from old.document_type
  ) then
    raise exception 'Only TIMOVO administrators can change vehicle document review fields';
  end if;
  return new;
end;
$function$;

drop trigger if exists guard_vehicle_document_review_fields_trigger on public.vehicle_verification_documents;
create trigger guard_vehicle_document_review_fields_trigger
before insert or update on public.vehicle_verification_documents
for each row execute function public.guard_vehicle_document_review_fields();

create or replace function public.admin_review_vehicle_document(
  p_document_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.vehicle_verification_documents%rowtype;
begin
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Review status must be approved or rejected';
  end if;

  select * into v_document
  from public.vehicle_verification_documents
  where id = p_document_id
  for update;

  if not found then raise exception 'Vehicle document not found'; end if;

  -- A rejected mandatory document invalidates the vehicle. Do not disrupt an active trip.
  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance')
    and exists (
      select 1 from public.vehicles v
      join public.bookings b on b.vehicle_id = v.id
      where v.id = v_document.vehicle_id
        and v.verification_status = 'approved'
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'This vehicle is assigned to an active trip. Finish the trip before rejecting its required document.';
  end if;

  update public.vehicle_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance') then
    -- Keep the lock order consistent with offer acceptance: driver, then vehicle.
    perform 1 from public.drivers where id = v_document.driver_id for update;

    update public.vehicles
    set verification_status = 'pending',
        review_note = 'A required vehicle document was rejected. Please submit a valid replacement.',
        reviewed_at = now(),
        reviewed_by = v_admin,
        verified_at = null
    where id = v_document.vehicle_id
      and verification_status = 'approved';

    update public.drivers
    set is_available = false
    where id = v_document.driver_id
      and verification_status = 'approved';
  end if;

  return jsonb_build_object(
    'document_id',v_document.id,
    'vehicle_id',v_document.vehicle_id,
    'review_status',v_document.review_status
  );
end;
$function$;

create or replace function public.admin_review_vehicle(
  p_vehicle_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_vehicle public.vehicles%rowtype;
  v_driver_id uuid;
begin
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('approved','rejected') then
    raise exception 'Vehicle status must be approved or rejected';
  end if;

  -- Match offer acceptance lock order: driver first, then the vehicle.
  select driver_id into v_driver_id
  from public.vehicles
  where id = p_vehicle_id;
  if not found then raise exception 'Vehicle not found'; end if;

  perform 1 from public.drivers where id = v_driver_id for update;

  select * into v_vehicle
  from public.vehicles
  where id = p_vehicle_id
  for update;

  if not found or v_vehicle.driver_id is distinct from v_driver_id then
    raise exception 'Vehicle ownership changed; retry the review';
  end if;

  if p_status <> 'approved' and exists (
    select 1 from public.bookings b
    where b.vehicle_id = p_vehicle_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A vehicle assigned to an active trip cannot be rejected until the trip is finished';
  end if;

  if p_status = 'approved' and (
    nullif(btrim(v_vehicle.color),'') is null
    or nullif(btrim(v_vehicle.make),'') is null
    or nullif(btrim(v_vehicle.model),'') is null
    or nullif(btrim(v_vehicle.plate_number),'') is null
    or not exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id
        and d.document_type = 'vehicle_registration'
        and d.review_status = 'approved'
    )
    or not exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id
        and d.document_type = 'insurance'
        and d.review_status = 'approved'
    )
  ) then
    raise exception 'Approve the vehicle registration and insurance documents and complete the vehicle details first';
  end if;

  update public.vehicles
  set verification_status = p_status,
      review_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_admin,
      verified_at = case when p_status = 'approved' then now() else null end
  where id = p_vehicle_id
  returning * into v_vehicle;

  if p_status <> 'approved' then
    update public.drivers set is_available = false where id = v_vehicle.driver_id;
  end if;

  return jsonb_build_object(
    'vehicle_id',v_vehicle.id,
    'driver_id',v_vehicle.driver_id,
    'verification_status',v_vehicle.verification_status
  );
end;
$function$;

alter table public.driver_offers
  add column if not exists vehicle_id uuid references public.vehicles(id) on delete set null;

-- Older pending offers have no exact vehicle recorded; expire them safely so customers receive fresh, vehicle-bound offers.
update public.driver_offers
set status = 'rejected'
where status = 'pending' and vehicle_id is null;

create or replace function public.validate_driver_offer()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
begin
  if v_user is null or new.driver_id is distinct from v_user then
    raise exception 'You can only submit offers as yourself';
  end if;
  if new.offered_fare is null or new.offered_fare < 100 then
    raise exception 'Offer fare must be at least 100';
  end if;

  select * into v_booking
  from public.bookings
  where id = new.booking_id
  for update;
  if not found then raise exception 'Booking not found'; end if;

  select * into v_driver
  from public.drivers
  where id = v_user
  for update;
  if not found
    or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
    or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
  then
    raise exception 'You are not eligible to offer on this booking or are outside its active operating area';
  end if;

  if v_booking.status <> 'pending' or v_booking.customer_id = v_user then
    raise exception 'This booking is no longer available for offers';
  end if;

  if not exists (
    select 1 from public.service_cities s
    where lower(s.state) = lower(v_booking.state)
      and lower(s.city) = lower(v_booking.city)
      and s.country = 'Nigeria'
      and s.is_active = true
  ) then
    raise exception 'This booking location is not currently active';
  end if;

  new.status := 'pending';
  return new;
end;
$function$;

create or replace function public.validate_driver_offer_vehicle()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_booking public.bookings%rowtype;
begin
  select * into v_booking
  from public.bookings
  where id = new.booking_id;
  if not found or v_booking.status <> 'pending' then
    raise exception 'This booking is no longer available for a fare offer';
  end if;

  if new.vehicle_id is null or not exists (
    select 1 from public.vehicles v
    where v.id = new.vehicle_id
      and v.driver_id = new.driver_id
      and v.verification_status = 'approved'
      and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
        when 'motorcycle' then 'motorcycle'
        when 'van' then 'van'
        when 'truck' then 'truck'
        when 'car' then 'car'
        when 'economy car' then 'car'
        when 'comfort car' then 'car'
        when 'executive car' then 'car'
        else null
      end
  ) then
    raise exception 'Choose your own approved vehicle matching the passenger requested vehicle type';
  end if;
  return new;
end;
$function$;

drop trigger if exists validate_driver_offer_vehicle_trigger on public.driver_offers;
create trigger validate_driver_offer_vehicle_trigger
before insert on public.driver_offers
for each row execute function public.validate_driver_offer_vehicle();

create index if not exists driver_offers_vehicle_id_idx on public.driver_offers(vehicle_id);

alter table public.bookings
  add column if not exists vehicle_id uuid references public.vehicles(id) on delete set null;

create index if not exists bookings_vehicle_id_idx on public.bookings(vehicle_id);

drop policy if exists "Admins view all registered vehicles" on public.vehicles;
create policy "Admins view all registered vehicles"
on public.vehicles for select to authenticated
using (exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())));

-- A passenger can inspect only vehicles attached to pending offers on their own pending bookings.
drop policy if exists "Passengers view vehicles offered on own pending bookings" on public.vehicles;
create policy "Passengers view vehicles offered on own pending bookings"
on public.vehicles for select to authenticated
using (
  exists (
    select 1
    from public.driver_offers o
    join public.bookings b on b.id = o.booking_id
    where o.vehicle_id = vehicles.id
      and o.status = 'pending'
      and b.customer_id = (select auth.uid())
      and b.status = 'pending'
  )
);

-- A driver can go online only when at least one individually approved vehicle exists.
create or replace function public.driver_set_availability(p_available boolean)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user_id uuid := auth.uid();
  v_available boolean;
  v_driver public.drivers%rowtype;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;

  -- Serialize availability changes with offer acceptance, which also locks the driver row.
  select * into v_driver
  from public.drivers
  where id = v_user_id
  for update;

  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only approved drivers can change availability.';
  end if;

  if p_available and exists (
    select 1
    from public.bookings b
    where b.driver_id = v_user_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Complete or cancel your active trip before going online for new requests.';
  end if;

  if p_available and not exists (
    select 1
    from public.vehicles v
    join public.service_cities s
      on lower(s.state) = lower(v_driver.operating_state)
     and lower(s.city) = lower(v_driver.operating_city)
     and s.country = 'Nigeria'
     and s.is_active = true
    where v.driver_id = v_user_id
      and v.verification_status = 'approved'
      and v_driver.vehicle_arrangement in ('own_vehicle','partner_vehicle','rented_leased')
  ) then
    raise exception 'Your driver account, service area and at least one approved vehicle must be verified before going online.';
  end if;

  perform pg_catalog.set_config('timovo.driver_availability','on',true);
  update public.drivers
  set is_available = p_available
  where id = v_user_id
  returning is_available into v_available;

  return jsonb_build_object('is_available',v_available);
end;
$function$;

-- Accept an offer only when the driver has an approved vehicle; bind that exact vehicle to the booking.
create or replace function public.customer_accept_driver_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking_id uuid;
  v_driver_id uuid;
  v_vehicle_id uuid;
  v_offer public.driver_offers%rowtype;
  v_booking public.bookings%rowtype;
  v_driver public.drivers%rowtype;
  v_vehicle public.vehicles%rowtype;
begin
  if v_customer_id is null then
    raise exception 'You must be signed in to accept a driver offer';
  end if;

  select o.booking_id,o.driver_id into v_booking_id,v_driver_id
  from public.driver_offers o where o.id = p_offer_id;
  if not found then raise exception 'This driver offer no longer exists'; end if;

  select * into v_booking from public.bookings
  where id = v_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id
    or v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'You cannot accept an offer for this booking, or the booking is no longer available';
  end if;

  select * into v_driver from public.drivers where id = v_driver_id for update;
  if not found or v_driver.verification_status <> 'approved'
    or v_driver.is_available is distinct from true
    or lower(v_driver.operating_state) is distinct from lower(v_booking.state)
    or lower(v_driver.operating_city) is distinct from lower(v_booking.city)
    or not exists (
      select 1 from public.service_cities s
      where lower(s.state) = lower(v_booking.state)
        and lower(s.city) = lower(v_booking.city)
        and s.country = 'Nigeria' and s.is_active = true
    ) then
    raise exception 'This driver is no longer approved, available, or serving this location';
  end if;

  select * into v_offer from public.driver_offers
  where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id
  for update;
  if not found or v_offer.status <> 'pending' then
    raise exception 'This driver offer is no longer available';
  end if;

  v_vehicle_id := v_offer.vehicle_id;
  if v_vehicle_id is null then
    raise exception 'The offer has no assigned vehicle';
  end if;

  -- Lock the exact vehicle so an administrator cannot reject it concurrently with acceptance.
  select * into v_vehicle
  from public.vehicles v
  where v.id = v_vehicle_id
    and v.driver_id = v_driver_id
    and v.verification_status = 'approved'
    and v.vehicle_type = case lower(btrim(v_booking.vehicle_type))
      when 'motorcycle' then 'motorcycle'
      when 'van' then 'van'
      when 'truck' then 'truck'
      when 'car' then 'car'
      when 'economy car' then 'car'
      when 'comfort car' then 'car'
      when 'executive car' then 'car'
      else null
    end
  for share;

  if not found then
    raise exception 'The vehicle selected for this offer is no longer approved or does not match the booking';
  end if;

  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  perform pg_catalog.set_config('timovo.driver_availability','on',true);

  update public.bookings
  set driver_id = v_driver_id,
      vehicle_id = v_vehicle_id,
      status = 'accepted',
      agreed_fare = v_offer.offered_fare
  where id = v_booking_id;

  update public.driver_offers
  set status = case when id = p_offer_id then 'accepted' else 'rejected' end
  where booking_id = v_booking_id and status = 'pending';

  update public.driver_offers set status = 'rejected'
  where driver_id = v_driver_id and id <> p_offer_id and status = 'pending';

  update public.drivers set is_available = false where id = v_driver_id;

  return jsonb_build_object(
    'booking_id',v_booking_id,'customer_id',v_customer_id,
    'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
    'status','accepted','offer_id',p_offer_id,
    'agreed_fare',v_offer.offered_fare,'currency','NGN'
  );
end;
$function$;

-- Passenger details are read from the exact vehicle stored on this booking, never "latest vehicle".
create or replace function public.customer_get_assigned_driver_details(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_result jsonb;
begin
  if v_user is null then raise exception 'Sign in to view driver details.'; end if;

  select * into v_booking from public.bookings
  where id = p_booking_id and customer_id = v_user
  for share;

  if not found then raise exception 'Booking not found for this account.'; end if;
  if v_booking.driver_id is null
    or v_booking.status not in ('accepted','arrived','in_progress') then
    raise exception 'Driver details are available only for an assigned active trip.';
  end if;

  -- Preserve details for trips created before exact vehicle binding existed.
  -- These legacy records are explicitly marked unverified until the trip ends.
  if v_booking.vehicle_id is null then
    select jsonb_build_object(
      'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
      'driver_phone',p.phone,
      'vehicle_make',v.make,
      'vehicle_model',v.model,
      'vehicle_type',v.vehicle_type,
      'vehicle_color',v.color,
      'plate_number',v.plate_number,
      'verified',d.verification_status = 'approved',
      'vehicle_verified',false,
      'legacy_vehicle_record',true
    ) into v_result
    from public.drivers d
    left join public.profiles p on p.id = d.id
    left join lateral (
      select vehicle_type,make,model,color,plate_number
      from public.vehicles
      where driver_id = d.id
      order by created_at desc
      limit 1
    ) v on true
    where d.id = v_booking.driver_id
      and d.verification_status = 'approved';

    if v_result is null then
      raise exception 'Assigned driver verification could not be confirmed.';
    end if;
    return v_result;
  end if;

  -- New trips must resolve to the exact approved vehicle bound to the booking.
  select jsonb_build_object(
    'driver_name',coalesce(nullif(p.full_name,''),'TIMOVO driver'),
    'driver_phone',p.phone,
    'vehicle_make',v.make,
    'vehicle_model',v.model,
    'vehicle_type',v.vehicle_type,
    'vehicle_color',v.color,
    'plate_number',v.plate_number,
    'verified',d.verification_status = 'approved',
    'vehicle_verified',v.verification_status = 'approved',
    'legacy_vehicle_record',false
  ) into v_result
  from public.drivers d
  join public.vehicles v on v.id = v_booking.vehicle_id
    and v.driver_id = d.id
    and v.verification_status = 'approved'
  left join public.profiles p on p.id = d.id
  where d.id = v_booking.driver_id
    and d.verification_status = 'approved';

  if v_result is null then
    raise exception 'Assigned driver or vehicle verification could not be confirmed.';
  end if;
  return v_result;
end;
$function$;

revoke all on function public.admin_review_vehicle_document(uuid,text,text) from public;
revoke all on function public.admin_review_vehicle(uuid,text,text) from public;
grant execute on function public.admin_review_vehicle_document(uuid,text,text) to authenticated;
grant execute on function public.admin_review_vehicle(uuid,text,text) to authenticated;

commit;
