-- Serialize external Paystack recipient creation per driver. A request that may have
-- reached Paystack is never automatically retried: it requires reconciliation.
create table if not exists public.timovo_payout_recipient_registrations (
 driver_id uuid primary key references public.drivers(id) on delete cascade,
 claim_token uuid not null,
 state text not null check (state in ('preparing','submitting','registered','manual_review')),
 claimed_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.timovo_payout_recipient_registrations enable row level security;
revoke all on public.timovo_payout_recipient_registrations from public,anon,authenticated;
grant all on public.timovo_payout_recipient_registrations to service_role;

create or replace function public.timovo_claim_payout_recipient_registration(p_driver_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_role text:=coalesce(auth.jwt()->>'role',''); v_row public.timovo_payout_recipient_registrations%rowtype; v_token uuid:=gen_random_uuid();
begin
 if v_role<>'service_role' then raise exception 'Trusted registration service required' using errcode='42501'; end if;
 if not exists(select 1 from public.drivers d where d.id=p_driver_id and d.verification_status='approved') then
  raise exception 'Approved driver required' using errcode='42501';
 end if;
 select * into v_row from public.timovo_payout_recipient_registrations where driver_id=p_driver_id for update;
 if found then
  if v_row.state in ('submitting','registered','manual_review') then
   return jsonb_build_object('claimed',false,'state',v_row.state);
  end if;
  if v_row.claimed_at>now()-interval '5 minutes' then
   return jsonb_build_object('claimed',false,'state','preparing');
  end if;
  update public.timovo_payout_recipient_registrations
   set claim_token=v_token,state='preparing',claimed_at=now(),updated_at=now()
   where driver_id=p_driver_id;
 else
  insert into public.timovo_payout_recipient_registrations(driver_id,claim_token,state)
   values(p_driver_id,v_token,'preparing');
 end if;
 return jsonb_build_object('claimed',true,'claim_token',v_token);
exception when unique_violation then
 return jsonb_build_object('claimed',false,'state','preparing');
end;
$$;

create or replace function public.timovo_mark_payout_recipient_submitting(p_driver_id uuid,p_claim_token uuid)
returns boolean language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.jwt()->>'role','')<>'service_role' then raise exception 'Trusted registration service required' using errcode='42501'; end if;
 update public.timovo_payout_recipient_registrations set state='submitting',updated_at=now()
 where driver_id=p_driver_id and claim_token=p_claim_token and state='preparing'
   and claimed_at>now()-interval '5 minutes';
 return found;
end;
$$;

create or replace function public.timovo_release_payout_recipient_claim(p_driver_id uuid,p_claim_token uuid)
returns boolean language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.jwt()->>'role','')<>'service_role' then raise exception 'Trusted registration service required' using errcode='42501'; end if;
 delete from public.timovo_payout_recipient_registrations
 where driver_id=p_driver_id and claim_token=p_claim_token and state='preparing';
 return found;
end;
$$;

create or replace function public.timovo_finalize_payout_recipient_registration(
 p_driver_id uuid,p_claim_token uuid,p_recipient_code text,p_bank_code text,
 p_bank_name text,p_account_name text,p_account_last4 text
) returns boolean language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.jwt()->>'role','')<>'service_role' then raise exception 'Trusted registration service required' using errcode='42501'; end if;
 if p_recipient_code is null or p_recipient_code='' or p_account_last4 !~ '^[0-9]{4}$' then raise exception 'Invalid verified recipient data'; end if;
 perform 1 from public.timovo_payout_recipient_registrations
 where driver_id=p_driver_id and claim_token=p_claim_token and state='submitting' for update;
 if not found then raise exception 'Recipient registration claim is missing or expired'; end if;
 insert into public.timovo_driver_payout_recipients
  (driver_id,recipient_code,bank_code,bank_name,account_name,account_last4,currency,verified_at)
 values(p_driver_id,p_recipient_code,p_bank_code,left(p_bank_name,120),left(p_account_name,160),p_account_last4,'NGN',now());
 update public.timovo_payout_recipient_registrations set state='registered',updated_at=now()
 where driver_id=p_driver_id and claim_token=p_claim_token;
 return true;
end;
$$;

do $$
declare f text;
begin
 foreach f in array array[
 'public.timovo_claim_payout_recipient_registration(uuid)',
 'public.timovo_mark_payout_recipient_submitting(uuid,uuid)',
 'public.timovo_release_payout_recipient_claim(uuid,uuid)',
 'public.timovo_finalize_payout_recipient_registration(uuid,uuid,text,text,text,text,text)'
 ] loop
  execute format('revoke all on function %s from public,anon,authenticated',f);
  execute format('grant execute on function %s to service_role',f);
 end loop;
end $$;
