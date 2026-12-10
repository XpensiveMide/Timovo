-- Let a signed-in user see only their own admin allow-list row.
drop policy if exists "Users can verify their own admin membership" on public.admin_users;
create policy "Users can verify their own admin membership"
on public.admin_users
for select
to authenticated
using (user_id = (select auth.uid()));

-- Keep profile edits limited to fields the app actually edits.
revoke update on public.profiles from authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

-- Prevent drivers from inserting offers with a forged accepted/rejected status or invalid fare.
create or replace function public.validate_driver_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is null or new.driver_id <> auth.uid() then
    raise exception 'You can only submit offers as yourself';
  end if;

  if new.offered_fare is null or new.offered_fare < 100 then
    raise exception 'Offer fare must be at least 100';
  end if;

  if not exists (
    select 1
    from public.drivers d
    where d.id = auth.uid()
      and d.verification_status = 'approved'
      and d.is_available = true
  ) then
    raise exception 'Only approved, available drivers can submit offers';
  end if;

  if not exists (
    select 1
    from public.bookings b
    where b.id = new.booking_id
      and b.status = 'pending'
      and b.customer_id <> auth.uid()
  ) then
    raise exception 'This booking is not available for offers';
  end if;

  new.status := 'pending';
  return new;
end;
$function$;

revoke execute on function public.validate_driver_offer() from public, anon, authenticated;

