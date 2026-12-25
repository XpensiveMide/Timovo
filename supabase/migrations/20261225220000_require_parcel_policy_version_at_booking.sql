-- Require the exact policy version shown to the customer. Revoke the older
-- unversioned RPC so stale clients cannot create an Express booking without
-- acknowledging the currently displayed acceptance policy.
create or replace function public.customer_create_motorcycle_parcel_booking(
  p_pickup text,p_destination text,p_city text,p_state text,
  p_pickup_latitude double precision,p_pickup_longitude double precision,
  p_destination_latitude double precision,p_destination_longitude double precision,
  p_scheduled_at timestamptz,p_category text,p_description text,p_weight_kg numeric,
  p_length_cm numeric,p_width_cm numeric,p_height_cm numeric,p_declared_value_ngn numeric,
  p_is_fragile boolean,p_handling_instructions text,p_restricted_items_acknowledged boolean,
  p_recipient_name text,p_recipient_phone text,p_policy_version text
) returns uuid
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid:=auth.uid();
  v_booking_id uuid;
begin
  if not private.timovo_session_is_active() or v_user is null then
    raise exception 'Active passenger session required' using errcode='42501';
  end if;
  if p_policy_version is distinct from 'TIMOVO-EXPRESS-PARCEL-2026-12-25-v1' then
    raise exception 'Parcel acceptance policy has changed. Review the latest policy before submitting.' using errcode='22023';
  end if;
  if coalesce(p_restricted_items_acknowledged,false) is not true then
    raise exception 'Confirm the restricted-items policy before submitting this parcel.' using errcode='22023';
  end if;

  v_booking_id:=public.customer_create_motorcycle_parcel_booking(
    p_pickup,p_destination,p_city,p_state,
    p_pickup_latitude,p_pickup_longitude,p_destination_latitude,p_destination_longitude,
    p_scheduled_at,p_category,p_description,p_weight_kg,p_length_cm,p_width_cm,p_height_cm,
    p_declared_value_ngn,p_is_fragile,p_handling_instructions,p_restricted_items_acknowledged,
    p_recipient_name,p_recipient_phone
  );

  update public.booking_parcel_specs
  set restricted_items_policy_version=p_policy_version,
      restricted_items_acknowledged_at=now()
  where booking_id=v_booking_id and customer_id=v_user;
  if not found then
    raise exception 'Parcel acceptance acknowledgement could not be recorded';
  end if;
  return v_booking_id;
end;
$$;

revoke all on function public.customer_create_motorcycle_parcel_booking(
  text,text,text,text,double precision,double precision,double precision,double precision,
  timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text
) from public,anon,authenticated;
revoke all on function public.customer_create_motorcycle_parcel_booking(
  text,text,text,text,double precision,double precision,double precision,double precision,
  timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text,text
) from public,anon;
grant execute on function public.customer_create_motorcycle_parcel_booking(
  text,text,text,text,double precision,double precision,double precision,double precision,
  timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,boolean,text,boolean,text,text,text
) to authenticated;
