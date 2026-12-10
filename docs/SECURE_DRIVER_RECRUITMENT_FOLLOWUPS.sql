-- REVIEW-ONLY proposal: secure TIMOVO driver recruitment follow-up tracking.
-- Do not apply to production until the owner approves this exact database change.

create table if not exists public.driver_recruitment_followups (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references public.drivers(id) on delete cascade,
  admin_user_id uuid not null references public.admin_users(user_id) on delete restrict,
  contact_method text not null check (contact_method in ('phone','whatsapp','sms','email','in_person','other')),
  outcome text not null check (outcome in ('no_answer','reached','interested','callback_requested','not_interested','invalid_contact','shortlisted')),
  notes text not null default '' check (char_length(notes) <= 1000),
  next_follow_up_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists driver_recruitment_followups_driver_created_idx
  on public.driver_recruitment_followups (driver_id, created_at desc);
create index if not exists driver_recruitment_followups_next_follow_up_idx
  on public.driver_recruitment_followups (next_follow_up_at)
  where next_follow_up_at is not null;

alter table public.driver_recruitment_followups enable row level security;

revoke all on public.driver_recruitment_followups from anon, authenticated;
grant select, insert, update on public.driver_recruitment_followups to authenticated;

drop policy if exists "Admins view recruitment followups" on public.driver_recruitment_followups;
create policy "Admins view recruitment followups"
  on public.driver_recruitment_followups for select to authenticated
  using (exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  ));

drop policy if exists "Admins add recruitment followups" on public.driver_recruitment_followups;
create policy "Admins add recruitment followups"
  on public.driver_recruitment_followups for insert to authenticated
  with check (
    admin_user_id = (select auth.uid())
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
  );

drop policy if exists "Admins update recruitment followups" on public.driver_recruitment_followups;
create policy "Admins update recruitment followups"
  on public.driver_recruitment_followups for update to authenticated
  using (exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  ));

create or replace function public.admin_get_driver_recruitment_contact(p_driver_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contact jsonb;
begin
  if (select auth.uid()) is null or not exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  ) then
    raise exception 'Administrator access only' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'full_name', p.full_name,
    'phone', p.phone
  )
  into v_contact
  from public.drivers d
  join public.profiles p on p.id = d.id
  where d.id = p_driver_id;

  if v_contact is null then
    raise exception 'Driver contact record not found';
  end if;

  return v_contact;
end;
$$;

revoke all on function public.admin_get_driver_recruitment_contact(uuid) from public, anon;
grant execute on function public.admin_get_driver_recruitment_contact(uuid) to authenticated;
