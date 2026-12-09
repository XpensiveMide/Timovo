-- Wrap auth.uid() so PostgreSQL evaluates it once per statement.
drop policy if exists "Customers create their own pending bookings" on public.bookings;
create policy "Customers create their own pending bookings"
on public.bookings for insert to authenticated
with check (
  customer_id = (select auth.uid())
  and status = 'pending'
  and driver_id is null
);

drop policy if exists "Available approved drivers view pending bookings" on public.bookings;
drop policy if exists "Customers view own bookings" on public.bookings;
create policy "Booking participants and available drivers view bookings"
on public.bookings for select to authenticated
using (
  customer_id = (select auth.uid())
  or driver_id = (select auth.uid())
  or (
    status = 'pending'
    and exists (
      select 1 from public.drivers d
      where d.id = (select auth.uid())
        and d.verification_status = 'approved'
        and d.is_available = true
    )
  )
);

drop policy if exists "Drivers create offers" on public.driver_offers;
create policy "Drivers create offers"
on public.driver_offers for insert to authenticated
with check (driver_id = (select auth.uid()));

drop policy if exists "Booking participants view offers" on public.driver_offers;
create policy "Booking participants view offers"
on public.driver_offers for select to authenticated
using (
  driver_id = (select auth.uid())
  or exists (
    select 1 from public.bookings b
    where b.id = driver_offers.booking_id
      and b.customer_id = (select auth.uid())
  )
);

drop policy if exists "Users can request driver registration" on public.drivers;
create policy "Users can request driver registration"
on public.drivers for insert to authenticated
with check (
  id = (select auth.uid())
  and verification_status = 'pending'
  and is_available = false
);

drop policy if exists "Admins view all driver applications" on public.drivers;
drop policy if exists "Drivers view own record" on public.drivers;
create policy "Admins and drivers view permitted driver records"
on public.drivers for select to authenticated
using (
  id = (select auth.uid())
  or exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
);

drop policy if exists "Admins update driver records" on public.drivers;
drop policy if exists "Drivers update own arrangement" on public.drivers;
create policy "Admins and drivers update permitted driver records"
on public.drivers for update to authenticated
using (
  id = (select auth.uid())
  or exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
)
with check (
  id = (select auth.uid())
  or exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
);

drop policy if exists "Users view own profile" on public.profiles;
create policy "Users view own profile"
on public.profiles for select to authenticated
using (id = (select auth.uid()));

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile"
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

drop policy if exists "Booking participants view updates" on public.trip_updates;
create policy "Booking participants view updates"
on public.trip_updates for select to authenticated
using (
  exists (
    select 1 from public.bookings b
    where b.id = trip_updates.booking_id
      and (
        b.customer_id = (select auth.uid())
        or b.driver_id = (select auth.uid())
      )
  )
);

drop policy if exists "Drivers add own vehicles" on public.vehicles;
create policy "Drivers add own vehicles"
on public.vehicles for insert to authenticated
with check (driver_id = (select auth.uid()));

drop policy if exists "Drivers view own vehicles" on public.vehicles;
create policy "Drivers view own vehicles"
on public.vehicles for select to authenticated
using (driver_id = (select auth.uid()));

drop policy if exists "Drivers update own vehicles" on public.vehicles;
create policy "Drivers update own vehicles"
on public.vehicles for update to authenticated
using (driver_id = (select auth.uid()))
with check (driver_id = (select auth.uid()));

