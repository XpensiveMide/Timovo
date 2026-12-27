-- Run only on disposable PostgreSQL. Never run this fixture on production.
begin;
create temp table parcel_gate_probe (service_type text);
create trigger parcel_gate_probe before insert or update of service_type on parcel_gate_probe
for each row execute function private.timovo_guard_parcel_launch_closed();
insert into parcel_gate_probe values ('ride');
do $$
begin
  begin
    insert into parcel_gate_probe values (' EXPRESS ');
    raise exception 'Express insert was not blocked';
  exception when insufficient_privilege then null;
  end;
  begin
    update parcel_gate_probe set service_type='express' where service_type='ride';
    raise exception 'Express conversion was not blocked';
  exception when insufficient_privilege then null;
  end;
  if not exists(select 1 from parcel_gate_probe where service_type='ride') then
    raise exception 'Ride control was changed';
  end if;
end $$;
rollback;
