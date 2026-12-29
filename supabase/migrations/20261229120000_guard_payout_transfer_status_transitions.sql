-- Enforce payout-transfer state progression at the database boundary.
-- This prevents delayed or replayed provider events from reopening terminal transfers.
create or replace function private.timovo_payout_transfer_status_transition_allowed(
  p_old text,
  p_new text
) returns boolean
language sql
immutable
set search_path = ''
as $function$
  select case
    when p_old = p_new then true
    when p_old = 'prepared' then p_new = 'initiating'
    when p_old = 'initiating' then p_new in ('pending','otp','success','failed','rejected')
    when p_old = 'pending' then p_new in ('otp','success','failed')
    when p_old = 'otp' then p_new in ('pending','success','failed')
    when p_old = 'success' then p_new = 'reversed'
    when p_old in ('failed','reversed','rejected') then false
    else false
  end;
$function$;

create or replace function private.timovo_guard_payout_transfer_status_transition()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if not private.timovo_payout_transfer_status_transition_allowed(old.status, new.status) then
    raise exception 'Invalid payout transfer status transition: % -> %', old.status, new.status
      using errcode = '23514';
  end if;
  return new;
end;
$function$;

drop trigger if exists timovo_guard_payout_transfer_status_transition
  on public.driver_payout_transfers;
create trigger timovo_guard_payout_transfer_status_transition
before update of status on public.driver_payout_transfers
for each row execute function private.timovo_guard_payout_transfer_status_transition();

revoke all on function private.timovo_payout_transfer_status_transition_allowed(text,text)
  from public, anon, authenticated, service_role;
revoke all on function private.timovo_guard_payout_transfer_status_transition()
  from public, anon, authenticated, service_role;
