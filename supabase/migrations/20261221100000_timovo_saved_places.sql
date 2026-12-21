-- TIMOVO saved places: additive, owner-scoped address book.
create table if not exists public.timovo_saved_places (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 label text not null check (char_length(trim(label)) between 1 and 40),
 address text not null check (char_length(trim(address)) between 3 and 240),
 place_type text not null default 'other' check (place_type in ('home','work','other')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists timovo_saved_places_user_created_idx
 on public.timovo_saved_places(user_id, created_at desc);
alter table public.timovo_saved_places enable row level security;
drop policy if exists "Users manage their own saved places" on public.timovo_saved_places;
create policy "Users manage their own saved places"
 on public.timovo_saved_places for all to authenticated
 using (user_id = (select auth.uid()))
 with check (user_id = (select auth.uid()));
revoke all on public.timovo_saved_places from anon, authenticated;
grant select, insert, update, delete on public.timovo_saved_places to authenticated;
comment on table public.timovo_saved_places is
 'Private saved destinations owned by a TIMOVO account; never publicly readable.';