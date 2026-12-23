\set ON_ERROR_STOP on
create role anon nologin;
create role authenticated nologin;
create schema auth;
grant usage on schema auth to authenticated;
create function auth.uid()
returns uuid
language sql
stable
as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant execute on function auth.uid() to authenticated;
create table auth.users(id uuid primary key);
create table public.profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null
);
insert into auth.users(id) values
  ('11111111-1111-4111-8111-111111111111'),
  ('22222222-2222-4222-8222-222222222222');
insert into public.profiles(id,role) values
  ('11111111-1111-4111-8111-111111111111','customer'),
  ('22222222-2222-4222-8222-222222222222','driver');
