-- Correct PostgreSQL regex escaping without accepting non-Nigerian numbers.
begin;
alter table public.booking_parcel_recipient_contacts
  drop constraint if exists booking_parcel_recipient_phone_ng;
alter table public.booking_parcel_recipient_contacts
  add constraint booking_parcel_recipient_phone_ng
  check (recipient_phone ~ '^([+]234|0)[789][0-9]{9}$') not valid;
alter table public.booking_parcel_recipient_contacts
  validate constraint booking_parcel_recipient_phone_ng;
commit;
