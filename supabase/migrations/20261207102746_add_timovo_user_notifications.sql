create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  booking_id uuid references public.bookings(id) on delete cascade,
  notification_type text not null,
  title text not null,
  body text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_created_idx
  on public.notifications(user_id, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "Users read own notifications" on public.notifications;
create policy "Users read own notifications" on public.notifications
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users mark own notifications read" on public.notifications;
create policy "Users mark own notifications read" on public.notifications
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create or replace function public.notify_booking_status_change()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare
 v_title text;
 v_body text;
begin
 if new.status is not distinct from old.status then return new; end if;
 if new.status='accepted' then
   v_title:='Driver assigned';
   v_body:='A driver has been assigned to your TIMOVO booking.';
 elsif new.status='arrived' then
   v_title:='Driver arrived';
   v_body:='Your driver has marked arrival at the pickup point.';
 elsif new.status='in_progress' then
   v_title:='Trip started';
   v_body:='Your TIMOVO journey is now in progress.';
 elsif new.status='completed' then
   v_title:='Trip completed';
   v_body:='Your TIMOVO journey has been marked as completed.';
 elsif new.status='cancelled' then
   v_title:='Booking cancelled';
   v_body:='Your TIMOVO booking has been cancelled.';
 else
   return new;
 end if;
 insert into public.notifications(user_id,booking_id,notification_type,title,body)
 values(new.customer_id,new.id,'booking_'||new.status,v_title,v_body);
 if new.driver_id is not null then
   insert into public.notifications(user_id,booking_id,notification_type,title,body)
   values(new.driver_id,new.id,'trip_'||new.status,
     case when new.status='cancelled' then 'Booking cancelled' else 'Trip status updated' end,
     case when new.status='cancelled' then 'This booking has been cancelled.' else 'The trip status is now '||replace(new.status,'_',' ')||'.' end);
 end if;
 return new;
end;
$function$;
drop trigger if exists trg_notify_booking_status_change on public.bookings;
create trigger trg_notify_booking_status_change
after update of status on public.bookings
for each row execute function public.notify_booking_status_change();

create or replace function public.notify_new_driver_offer()
returns trigger language plpgsql security definer set search_path=''
as $function$
declare v_customer uuid;
begin
 select customer_id into v_customer from public.bookings where id=new.booking_id;
 if v_customer is not null then
   insert into public.notifications(user_id,booking_id,notification_type,title,body)
   values(v_customer,new.booking_id,'driver_offer',
     'New driver fare received',
     'A driver has sent a fare of ₦'||pg_catalog.to_char(new.offered_fare,'FM999,999,999,990')||'. Review it in your bookings.');
 end if;
 return new;
end;
$function$;
drop trigger if exists trg_notify_new_driver_offer on public.driver_offers;
create trigger trg_notify_new_driver_offer
after insert on public.driver_offers
for each row execute function public.notify_new_driver_offer();

revoke all on function public.notify_booking_status_change() from public,anon,authenticated;
revoke all on function public.notify_new_driver_offer() from public,anon,authenticated;

do $$
begin
 if not exists (
   select 1 from pg_publication_tables
   where pubname='supabase_realtime' and schemaname='public' and tablename='notifications'
 ) then
   alter publication supabase_realtime add table public.notifications;
 end if;
end $$;

