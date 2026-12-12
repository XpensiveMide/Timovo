-- Disposable empty schema used only to validate the settlement migration DDL.
-- No user, driver, vehicle, booking, payment or payout rows are inserted.
create extension if not exists pgcrypto;

create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;

create schema auth;
create table auth.users (id uuid primary key);

create table public.drivers (
  id uuid primary key,
  verification_status text not null default 'pending'
);

create table public.vehicles (
  id uuid primary key,
  driver_id uuid not null references public.drivers(id),
  verification_status text not null default 'pending'
);

create table public.bookings (
  id uuid primary key,
  customer_id uuid not null references auth.users(id),
  driver_id uuid references public.drivers(id),
  vehicle_id uuid references public.vehicles(id),
  agreed_fare numeric(12,2),
  currency text not null default 'NGN',
  status text not null default 'pending'
);

create table public.trip_payment_attempts (
  id uuid primary key,
  booking_id uuid not null references public.bookings(id),
  amount numeric(12,2) not null,
  amount_refunded numeric(12,2) not null default 0,
  currency text not null default 'NGN',
  status text not null default 'pending',
  paid_at timestamptz
);
