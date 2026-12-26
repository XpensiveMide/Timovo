create extension if not exists pgcrypto;
create role authenticated nologin;
create role anon nologin;
create schema auth;
create schema private;
create function auth.uid() returns uuid language sql stable as $$
 select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
create function auth.jwt() returns jsonb language sql stable as $$
 select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
create function private.timovo_session_is_active() returns boolean language sql stable as $$
 select coalesce(current_setting('test.active_session',true),'false')='true'
$$;
create table public.admin_users(user_id uuid primary key);
create table public.trip_payment_attempts(
 id uuid primary key default gen_random_uuid(),booking_id uuid,payer_id uuid,idempotency_key text,
 provider text not null,provider_reference text not null,
 status text not null,currency text not null default 'NGN',amount numeric(12,2) not null,amount_refunded numeric(12,2) not null default 0,
 created_at timestamptz default now()
);
create table public.trip_refund_requests(
 id uuid primary key default gen_random_uuid(),payment_attempt_id uuid not null references public.trip_payment_attempts(id),
 amount numeric(12,2) not null,passenger_reason text not null,status text not null,
 provider_refund_id text,provider_refund_reference text,provider_status text,updated_at timestamptz default now()
);
