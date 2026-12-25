-- The original CHECK double-escaped the plus sign under standard_conforming_strings,
-- rejecting valid international-format Nigerian recipient numbers (+234...).
alter table public.booking_parcel_recipient_contacts
  drop constraint if exists booking_parcel_recipient_phone_ng;

alter table public.booking_parcel_recipient_contacts
  add constraint booking_parcel_recipient_phone_ng
  check (recipient_phone ~ '^(\+234|0)[789][0-9]{9}$');
