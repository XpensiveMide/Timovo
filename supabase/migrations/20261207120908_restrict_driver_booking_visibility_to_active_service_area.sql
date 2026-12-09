drop policy if exists "Booking participants and available drivers view bookings" on public.bookings;
create policy "Booking participants and local eligible drivers view bookings"
on public.bookings
for select
to authenticated
using (
 customer_id=(select auth.uid())
 or driver_id=(select auth.uid())
 or (
  status='pending'
  and exists (
   select 1
   from public.drivers d
   join public.service_cities s
    on lower(s.state)=lower(d.operating_state)
   and lower(s.city)=lower(d.operating_city)
   and s.country='Nigeria'
   and s.is_active=true
   where d.id=(select auth.uid())
    and d.verification_status='approved'
    and d.is_available=true
    and lower(d.operating_state)=lower(bookings.state)
    and lower(d.operating_city)=lower(bookings.city)
  )
 )
);

